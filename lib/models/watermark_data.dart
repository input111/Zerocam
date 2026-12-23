import 'app_template.dart';

class WatermarkData {
  const WatermarkData({
    required this.templateId,
    required this.templateName,
    required this.fields,
    required this.project,
    required this.remark,
    required this.weather,
    required this.time,
    required this.address,
    this.latitude,
    this.longitude,
    this.accuracy,
    this.altitude,
    this.showTitle = true,
  });

  final String templateId;
  final String templateName;
  final Map<FieldKey, bool> fields;
  final String project;
  final String remark;
  final String weather;
  final DateTime time;
  final String address;
  final double? latitude;
  final double? longitude;
  final double? accuracy;
  final double? altitude;

  /// 是否显示水印顶部的标题/品牌行；相机默认显示，图片/视频生成时可关闭。
  final bool showTitle;

  bool get isYuanDao => templateId == 'yuandao';

  Map<String, dynamic> toJson() => {
    'templateId': templateId,
    'templateName': templateName,
    'fields': {
      for (final key in FieldKey.values) key.name: fields[key] ?? false,
    },
    'project': project,
    'remark': remark,
    'weather': weather,
    'time': time.toIso8601String(),
    'address': address,
    'latitude': latitude,
    'longitude': longitude,
    'accuracy': accuracy,
    'altitude': altitude,
    'showTitle': showTitle,
  };

  static WatermarkData? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final templateId = raw['templateId'];
    if (templateId is! String) return null;
    final templateName = raw['templateName'];
    final time = DateTime.tryParse('${raw['time'] ?? ''}');
    if (time == null) return null;
    final fields = <FieldKey, bool>{};
    final rawFields = raw['fields'];
    final definition = templateByIdOrNull(templateId);
    for (final key in FieldKey.values) {
      final rawValue = rawFields is Map ? rawFields[key.name] : null;
      fields[key] = rawValue is bool
          ? rawValue
          : (definition?.defaultFields[key] ?? false);
    }
    return WatermarkData(
      templateId: templateId,
      templateName: templateName is String && templateName.isNotEmpty
          ? templateName
          : (definition?.name ?? ''),
      fields: fields,
      project: raw['project'] is String ? raw['project'] as String : '',
      remark: raw['remark'] is String ? raw['remark'] as String : '',
      weather: raw['weather'] is String ? raw['weather'] as String : '',
      time: time,
      address: raw['address'] is String ? raw['address'] as String : '',
      latitude: (raw['latitude'] as num?)?.toDouble(),
      longitude: (raw['longitude'] as num?)?.toDouble(),
      accuracy: (raw['accuracy'] as num?)?.toDouble(),
      altitude: (raw['altitude'] as num?)?.toDouble(),
      showTitle: raw['showTitle'] is bool ? raw['showTitle'] as bool : true,
    );
  }
}

class CaptureSnapshot {
  const CaptureSnapshot({
    required this.watermark,
    required this.timeOffsetSeconds,
    required this.imagePath,
    this.positionTimestamp,
  });

  final WatermarkData watermark;
  final double? timeOffsetSeconds;
  final String imagePath;
  final DateTime? positionTimestamp;

  Map<String, dynamic> toJson() => {
    'watermark': watermark.toJson(),
    'timeOffsetSeconds': timeOffsetSeconds,
    'imagePath': imagePath,
    'positionTimestamp': positionTimestamp?.toIso8601String(),
  };

  static CaptureSnapshot? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final watermark = WatermarkData.fromJson(raw['watermark']);
    if (watermark == null) return null;
    final imagePath = raw['imagePath'];
    return CaptureSnapshot(
      watermark: watermark,
      timeOffsetSeconds: (raw['timeOffsetSeconds'] as num?)?.toDouble(),
      imagePath: imagePath is String ? imagePath : '',
      positionTimestamp: raw['positionTimestamp'] is String
          ? DateTime.tryParse(raw['positionTimestamp'] as String)
          : null,
    );
  }
}
