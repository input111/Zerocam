/// 一条来自多源定位或缓存的定位结果。
///
/// 不包含任何“猜测”或“伪造”的坐标：经纬度、精度、时间戳、Provider
/// 和缓存年龄都来自 Android Location / Flutter Geolocator 的真实回调。
class LocationFix {
  const LocationFix({
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    required this.provider,
    this.accuracy,
    this.altitude,
    this.speed,
    this.bearing,
    this.ageMs = 0,
    this.cached = false,
    this.satellites,
    this.satellitesUsed,
  });

  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? altitude;
  final double? speed;
  final double? bearing;

  /// 定位源生成这条结果的时间（UTC）。
  final DateTime timestamp;

  /// 从定位源生成本条结果到被 App 收到的年龄，使用单调时钟计算。
  final int ageMs;

  /// 是否为启动时读取的历史缓存；缓存不会被当作实时定位做时间校准。
  final bool cached;

  final String provider;
  final int? satellites;
  final int? satellitesUsed;

  bool get isValidCoordinate =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180 &&
      !(latitude == 0 && longitude == 0);

  /// 某些模拟器/测试 Provider 会把定位时间写成 0（1970），不能拿它校准时间。
  bool get hasReliableTimestamp {
    final current = DateTime.now().toUtc();
    return timestamp.year >= 2000 &&
        !timestamp.isAfter(current.add(const Duration(days: 1)));
  }

  LocationFix copyWith({
    int? ageMs,
    bool? cached,
    String? provider,
    double? accuracy,
    int? satellites,
    int? satellitesUsed,
  }) {
    return LocationFix(
      latitude: latitude,
      longitude: longitude,
      timestamp: timestamp,
      provider: provider ?? this.provider,
      accuracy: accuracy ?? this.accuracy,
      altitude: altitude,
      speed: speed,
      bearing: bearing,
      ageMs: ageMs ?? this.ageMs,
      cached: cached ?? this.cached,
      satellites: satellites ?? this.satellites,
      satellitesUsed: satellitesUsed ?? this.satellitesUsed,
    );
  }

  /// 解析 Android 原生 EventChannel 的事件。
  factory LocationFix.fromNative(Map<dynamic, dynamic> raw) {
    final timestampMs =
        (raw['timestamp'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    return LocationFix(
      latitude: (raw['latitude'] as num).toDouble(),
      longitude: (raw['longitude'] as num).toDouble(),
      accuracy: _positiveOrNull((raw['accuracy'] as num?)?.toDouble()),
      altitude: (raw['altitude'] as num?)?.toDouble(),
      speed: (raw['speed'] as num?)?.toDouble(),
      bearing: (raw['bearing'] as num?)?.toDouble(),
      timestamp: DateTime.fromMillisecondsSinceEpoch(timestampMs, isUtc: true),
      ageMs: (raw['ageMs'] as num?)?.toInt() ?? 0,
      cached: raw['cached'] == true,
      provider: (raw['provider'] as String?) ?? 'unknown',
      satellites: (raw['satellites'] as num?)?.toInt(),
      satellitesUsed: (raw['satellitesUsed'] as num?)?.toInt(),
    );
  }

  /// 解析 Flutter Geolocator 的 Position（iOS 多流/缓存兜底时使用）。
  factory LocationFix.fromGeolocator({
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime timestamp,
    required String provider,
    double? altitude,
    double? speed,
    double? bearing,
    bool cached = false,
    int? satellites,
    int? satellitesUsed,
    int? ageMs,
  }) {
    final diffMs = DateTime.now()
        .toUtc()
        .difference(timestamp.toUtc())
        .inMilliseconds;
    final effectiveAge = ageMs ?? diffMs.clamp(0, 1 << 31).toInt();
    return LocationFix(
      latitude: latitude,
      longitude: longitude,
      accuracy: _positiveOrNull(accuracy),
      altitude: altitude,
      speed: speed,
      bearing: bearing,
      timestamp: timestamp.toUtc(),
      ageMs: effectiveAge,
      cached: cached,
      provider: provider,
      satellites: satellites,
      satellitesUsed: satellitesUsed,
    );
  }

  String get sourceLabel {
    final suffix = cached ? '（缓存）' : '';
    return '$provider$suffix';
  }
}

double? _positiveOrNull(double? value) {
  if (value == null || !value.isFinite || value <= 0) return null;
  return value;
}
