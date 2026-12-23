import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zerocam_app/services/sntp_client.dart';

void main() {
  test('设备比服务器快 5 秒时偏差为正 5 秒', () {
    final sentAt = DateTime.utc(2026, 1, 1);
    final receivedAt = sentAt.add(const Duration(milliseconds: 100));
    final response = Uint8List(48);
    response[0] = 0x24; // VN=4, Mode=4(server)
    SntpClient.writeTimestamp(
      response,
      32,
      sentAt
          .subtract(const Duration(seconds: 5))
          .add(const Duration(milliseconds: 10)),
    );
    SntpClient.writeTimestamp(
      response,
      40,
      sentAt
          .subtract(const Duration(seconds: 5))
          .add(const Duration(milliseconds: 90)),
    );

    final result = SntpClient.computeDeviceAhead(
      response: response,
      sentAt: sentAt,
      receivedAt: receivedAt,
    );

    expect(result, isNotNull);
    expect(result!.inMilliseconds, 5000);
  });

  test('NTP 请求包含客户端模式和可回读的发送时间', () {
    final request = SntpClient.buildRequest(DateTime.utc(2026, 1, 1));

    expect(request.length, 48);
    expect(request[0] & 0x07, 3);
    expect(SntpClient.readTimestamp(request, 40), DateTime.utc(2026, 1, 1));
  });

  test('长度不足或模式不对的响应被拒绝', () {
    final sentAt = DateTime.utc(2026, 1, 1);
    final receivedAt = sentAt.add(const Duration(milliseconds: 100));

    expect(
      SntpClient.computeDeviceAhead(
        response: Uint8List(10),
        sentAt: sentAt,
        receivedAt: receivedAt,
      ),
      isNull,
    );

    final wrongMode = Uint8List(48);
    wrongMode[0] = 0x23;
    expect(
      SntpClient.computeDeviceAhead(
        response: wrongMode,
        sentAt: sentAt,
        receivedAt: receivedAt,
      ),
      isNull,
    );
  });
}
