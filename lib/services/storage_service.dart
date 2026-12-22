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
          result[key] = TemplateContent.fromJson(
            Map<String, dynamic>.from(value),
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

  Future<void> saveTemplateContents(
    Map<String, TemplateContent> contents,
  ) {
    return _prefs.setString(
      _templateContentKey,
      jsonEncode({
        for (final entry in contents.entries)
          entry.key: entry.value.toJson(),
      }),
    );
  }
}
