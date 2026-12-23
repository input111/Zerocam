import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// 一次免费 SNTP 对时的结果。
class SntpResult {
  const SntpResult({required this.deviceAhead, required this.server});

  /// 设备时间比服务器时间快多少；与项目里“系统时间偏差”的正负约定一致。
  final Duration deviceAhead;

  final String server;
}

/// 轻量 SNTP 客户端：只发一个 UDP 包，不依赖任何 API Key 或商业地图 API。
class SntpClient {
  static const List<String> defaultServers = [
    'ntp.aliyun.com',
    'cn.pool.ntp.org',
    'time.google.com',
  ];

  static const int _ntpPort = 123;
  static const int _ntpEpochOffsetSeconds = 2208988800;

  /// 依次尝试公共 NTP 服务器；每个服务器的等待时间由 [timeout] 控制。
  static Future<SntpResult?> query({
    List<String>? servers,
    Duration timeout = const Duration(milliseconds: 1400),
  }) async {
    for (final server in servers ?? defaultServers) {
      try {
        final result = await _queryServer(server, timeout);
        if (result != null) return result;
      } catch (_) {
        // 尝试下一个免费时间源。
      }
    }
    return null;
  }

  static Future<SntpResult?> _queryServer(
    String server,
    Duration timeout,
  ) async {
    final addresses = await InternetAddress.lookup(server);
    InternetAddress? address;
    for (final item in addresses) {
      if (item.type == InternetAddressType.IPv4) {
        address = item;
        break;
      }
    }
    if (address == null) return null;

    final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    try {
      final sentAt = DateTime.now().toUtc();
      final request = buildRequest(sentAt);
      final completer = Completer<Uint8List?>();

      final subscription = socket.listen(
        (event) {
          if (event != RawSocketEvent.read) return;
          final datagram = socket.receive();
          if (datagram == null) return;
          if (datagram.port != _ntpPort) return;
          final response = datagram.data;
          if (!_matchesOriginate(response, request)) return;
          if (!completer.isCompleted) completer.complete(response);
        },
        onError: (Object error, StackTrace stack) {
          if (!completer.isCompleted) completer.completeError(error, stack);
        },
      );
      final timer = Timer(timeout, () {
        if (!completer.isCompleted) completer.complete(null);
      });

      socket.send(request, address, _ntpPort);
      final response = await completer.future;
      final receivedAt = DateTime.now().toUtc();
      timer.cancel();
      await subscription.cancel();
      if (response == null) return null;
      final deviceAhead = computeDeviceAhead(
        response: response,
        sentAt: sentAt,
        receivedAt: receivedAt,
      );
      if (deviceAhead == null) return null;
      if (deviceAhead.abs() > const Duration(days: 365)) return null;
      return SntpResult(deviceAhead: deviceAhead, server: server);
    } finally {
      socket.close();
    }
  }

  /// 生成 48 字节 NTP client 请求；transmit timestamp 放在 40..47。
  static Uint8List buildRequest(DateTime sentAt) {
    final packet = Uint8List(48);
    packet[0] = 0x1B; // LI=0, VN=3, Mode=3(client)
    writeTimestamp(packet, 40, sentAt);
    return packet;
  }

  /// 把响应中的接收/发送时间换算为“设备快了多少”。
  ///
  /// 公式：offset(server - device) = ((t1 - t0) + (t2 - t3)) / 2；
  /// 本项目显示“设备快了多少”，所以取反。
  static Duration? computeDeviceAhead({
    required Uint8List response,
    required DateTime sentAt,
    required DateTime receivedAt,
  }) {
    if (response.length < 48) return null;
    if ((response[0] & 0x07) != 4) return null;
    final serverReceive = readTimestamp(response, 32);
    final serverTransmit = readTimestamp(response, 40);
    if (serverReceive == null || serverTransmit == null) return null;
    final t0 = sentAt.toUtc().microsecondsSinceEpoch;
    final t3 = receivedAt.toUtc().microsecondsSinceEpoch;
    final serverMinusDevice =
        ((serverReceive.microsecondsSinceEpoch - t0) +
            (serverTransmit.microsecondsSinceEpoch - t3)) ~/
        2;
    return Duration(microseconds: -serverMinusDevice);
  }

  static bool _matchesOriginate(Uint8List response, Uint8List request) {
    if (response.length < 48) return false;
    // 服务器必须原样回显我们发出的 transmit timestamp，避免收到旧包/伪造包。
    for (var index = 0; index < 8; index++) {
      if (response[24 + index] != request[40 + index]) return false;
    }
    return true;
  }

  /// 写入一个 NTP 64 位时间戳（高位秒、低位小数秒）。
  static void writeTimestamp(Uint8List buffer, int offset, DateTime time) {
    final utc = time.toUtc();
    final microseconds = utc.microsecondsSinceEpoch;
    final seconds = (microseconds ~/ 1000000) + _ntpEpochOffsetSeconds;
    final remainder = microseconds % 1000000;
    final fraction = (remainder * 4294967296) ~/ 1000000;
    _writeUint32(buffer, offset, seconds);
    _writeUint32(buffer, offset + 4, fraction);
  }

  static DateTime? readTimestamp(Uint8List buffer, int offset) {
    if (buffer.length < offset + 8) return null;
    final seconds = _readUint32(buffer, offset);
    final fraction = _readUint32(buffer, offset + 4);
    final unixSeconds = seconds - _ntpEpochOffsetSeconds;
    final microseconds =
        unixSeconds * 1000000 + (fraction * 1000000 ~/ 4294967296);
    if (microseconds <= 0) return null;
    return DateTime.fromMicrosecondsSinceEpoch(microseconds, isUtc: true);
  }

  static void _writeUint32(Uint8List buffer, int offset, int value) {
    buffer[offset] = (value >> 24) & 0xFF;
    buffer[offset + 1] = (value >> 16) & 0xFF;
    buffer[offset + 2] = (value >> 8) & 0xFF;
    buffer[offset + 3] = value & 0xFF;
  }

  static int _readUint32(Uint8List buffer, int offset) {
    return (buffer[offset] << 24) |
        (buffer[offset + 1] << 16) |
        (buffer[offset + 2] << 8) |
        buffer[offset + 3];
  }
}
