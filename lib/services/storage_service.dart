import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_template.dart';
import '../models/watermark_data.dart';

class StorageService {
  StorageService(this._prefs);

  final SharedPreferences _prefs;

  static const String _activeKey = 'zerocam.active.v2';
  static const String _addressExtraKey = 'zerocam.addressExtra.v1';
  static const String _lastCaptureKey = 'zerocam.lastCapture.v1';
  static const String _advancedEnabledKey = 'zerocam.advancedEnabled.v1';
  static const String _templateContentKey = 'zerocam.templateContent.v1';
  static const String _officialDefaultSeededKey =
      'zerocam.officialDefaultSeeded.v1';
  static const String _hapticEnabledKey = 'zerocam.hapticEnabled.v1';

  ActiveTemplate loadActive() {
    final raw = _prefs.getString(_activeKey);
    if (raw == null || raw.isEmpty) return defaultActiveTemplate();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ActiveTemplate.fromJson(decoded);
      }
      if (decoded is Map) {
        return ActiveTemplate.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // 存储内容损坏时回落到默认模板。
    }
    return defaultActiveTemplate();
  }

  Future<void> saveActive(ActiveTemplate active) {
    return _prefs.setString(_activeKey, jsonEncode(active.toJson()));
  }

  String loadAddressExtra() {
    return (_prefs.getString(_addressExtraKey) ?? '').trim();
  }

  Future<void> saveAddressExtra(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return _prefs.remove(_addressExtraKey);
    return _prefs.setString(_addressExtraKey, trimmed);
  }

  CaptureSnapshot? loadLastCapture() {
    final raw = _prefs.getString(_lastCaptureKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return CaptureSnapshot.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLastCapture(CaptureSnapshot snapshot) {
    return _prefs.setString(_lastCaptureKey, jsonEncode(snapshot.toJson()));
  }

  bool loadAdvancedEnabled() {
    return _prefs.getBool(_advancedEnabledKey) ?? false;
  }

  Future<void> saveAdvancedEnabled(bool value) {
    return _prefs.setBool(_advancedEnabledKey, value);
  }

  static const Set<String> _legacySampleProjects = {
    '文三路数字产业园改造项目',
    '杭州 · 文三路办公点',
    '城西仓储中心 · 3 号库',
    '客户 / 云栖科技',
    '湖滨店 · 秋季陈列',
    '云栖公寓 · 2 单元 602',
  };

  static const Set<String> _legacySampleRemarks = {
    'A 座 3F 消防管道复查',
    '消防通道正常',
    '第 3 次拜访',
    '陈列检查完成',
    '水电与门窗验收通过',
    '占道情况记录',
  };

  static const Set<String> _legacySampleWeather = {'多云 9°C', '晴'};

  Map<String, TemplateContent> loadTemplateContents() {
    final raw = _prefs.getString(_templateContentKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final result = <String, TemplateContent>{};
      for (final entry in decoded.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is String && value is Map) {
          final stored = TemplateContent.fromJson(
            Map<String, dynamic>.from(value),
          );
          final defaults = TemplateContent.fromDefinition(templateById(key));
          // 旧模板曾把示例地点/项目写进默认内容。升级时只替换已知的旧样例值，
          // 用户自己输入的其他文字原样保留。
          result[key] = TemplateContent(
            project: _legacySampleProjects.contains(stored.project)
                ? defaults.project
                : stored.project,
            remark: _legacySampleRemarks.contains(stored.remark)
                ? defaults.remark
                : stored.remark,
            weather: _legacySampleWeather.contains(stored.weather)
                ? defaults.weather
                : stored.weather,
          );
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  bool loadOfficialDefaultSeeded() {
    return _prefs.getBool(_officialDefaultSeededKey) ?? false;
  }

  Future<void> saveOfficialDefaultSeeded(bool value) {
    return _prefs.setBool(_officialDefaultSeededKey, value);
  }

  bool loadHapticEnabled() {
    return _prefs.getBool(_hapticEnabledKey) ?? true;
  }

  Future<void> saveHapticEnabled(bool value) {
    return _prefs.setBool(_hapticEnabledKey, value);
  }

  Future<void> saveTemplateContents(Map<String, TemplateContent> contents) {
    return _prefs.setString(
      _templateContentKey,
      jsonEncode({
        for (final entry in contents.entries) entry.key: entry.value.toJson(),
      }),
    );
  }
}
