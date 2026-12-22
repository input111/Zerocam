import 'package:geocoding/geocoding.dart';

bool containsChinese(String value) => RegExp(r'[\u4e00-\u9fff]').hasMatch(value);

/// 把系统 Geocoder 返回的 Placemark 整理成一条尽量完整、不重复的中文地址。
///
/// Android 的 street 通常是完整地址行（可能带国家名和邮编），iOS 的 street
/// 往往只是街道；这里按字段逐段拼接，并自动跳过已被包含的片段。
String formatPlacemarkAddress(Placemark placemark) {
  final country = placemark.country?.trim() ?? '';
  final postalCode = placemark.postalCode?.trim() ?? '';
  final street = _cleanStreet(
    placemark.street,
    country: country,
    postalCode: postalCode,
  );

  var composed = '';
  String normalize(String value) => value.replaceAll(RegExp(r'[\s,，、]+'), '');

  void add(String? raw) {
    final value = raw?.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '';
    if (value.isEmpty) return;
    final valueKey = normalize(value);
    final composedKey = normalize(composed);
    if (valueKey.isEmpty) return;
    if (composedKey.isEmpty) {
      composed = value;
      return;
    }
    if (composedKey.contains(valueKey)) return;
    if (valueKey.contains(composedKey)) {
      composed = value;
      return;
    }
    final needsSpace = RegExp(r'[A-Za-z0-9]$').hasMatch(composed) &&
        RegExp(r'^[A-Za-z0-9]').hasMatch(value);
    composed = needsSpace ? '$composed $value' : '$composed$value';
  }

  add(placemark.administrativeArea);
  add(placemark.subAdministrativeArea);
  add(placemark.locality);
  add(placemark.subLocality);
  add(street);
  add(placemark.thoroughfare);
  add(placemark.subThoroughfare);
  add(placemark.name);

  if (composed.isEmpty) {
    add(country);
    add(placemark.postalCode);
  }

  return composed.replaceAll(RegExp(r'\s+'), ' ').trim();
}

String _cleanStreet(
  String? raw, {
  required String country,
  required String postalCode,
}) {
  var value = raw?.trim().replaceAll(RegExp(r'\s+'), ' ') ?? '';
  if (value.isEmpty) return '';
  if (country.isNotEmpty && value.startsWith(country)) {
    value = value.substring(country.length).trim();
  }
  value = value
      .replaceAll(RegExp(r'\s*(邮政编码|邮编)\s*[:：]?\s*\d{6}\s*$'), '')
      .trim();
  if (postalCode.isNotEmpty) {
    value = value
        .replaceAll(RegExp(r'[,\s]+' + RegExp.escape(postalCode) + r'\s*$'), '')
        .trim();
  }
  value = value.replaceAll(RegExp(r'[，,、\s]+$'), '').trim();
  return value;
}
