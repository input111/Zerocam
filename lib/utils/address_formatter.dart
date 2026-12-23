import 'package:geocoding/geocoding.dart';

bool containsChinese(String value) =>
    RegExp(r'[\u4e00-\u9fff]').hasMatch(value);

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
    final needsSpace =
        RegExp(r'[A-Za-z0-9]$').hasMatch(composed) &&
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

  return stripPlusCode(composed.replaceAll(RegExp(r'\s+'), ' ').trim());
}

/// 某些系统的反向地理编码会返回 Open Location Code（例如 5F4Q+25H）。
/// 它不是可读地址，放在水印里会显得莫名其妙；仅移除地址末尾的 plus code。
String stripPlusCode(String value) {
  return value
      .replaceAll(
        RegExp(
          r'\s*[23456789CFGHJMPQRVWX]{4,8}\+[23456789CFGHJMPQRVWX]{2,3}\s*$',
        ),
        '',
      )
      .trim();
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

/// OSM Nominatim 的备用地址整理。
///
/// 只需要在系统 Geocoder 超时或失败时使用；字段来自 Nominatim 返回的
/// address 对象。优先保留省/市/区/道路/门牌，缺少字段时退回 display_name。
String formatNominatimAddress(
  Map<String, dynamic> address,
  String displayName,
) {
  String pick(List<String> keys) {
    for (final key in keys) {
      final value = (address[key] ?? '').toString().trim();
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  var composed = '';
  String normalize(String value) => value.replaceAll(RegExp(r'[\s,，、]+'), '');

  void add(String raw) {
    final value = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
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
    final needsSpace =
        RegExp(r'[A-Za-z0-9]$').hasMatch(composed) &&
        RegExp(r'^[A-Za-z0-9]').hasMatch(value);
    composed = needsSpace ? '$composed $value' : '$composed$value';
  }

  add(pick(['state', 'province', 'region']));
  add(pick(['city', 'municipality', 'town', 'village']));
  add(pick(['county', 'city_district', 'district']));
  add(pick(['suburb', 'neighbourhood', 'quarter', 'hamlet']));
  add(pick(['road', 'pedestrian', 'street']));
  add(pick(['house_number', 'building']));
  add(pick(['name']));

  final direct = composed;
  if (direct.isEmpty) {
    // display_name 通常以逗号分隔，去掉国家和邮编后保留更容易读的中文段。
    final parts = displayName
        .split(RegExp(r'[,，]'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
    final filtered = parts.where((part) {
      final lower = part.toLowerCase();
      return !lower.contains('中国') &&
          !lower.contains('china') &&
          !RegExp(r'^\d{5,6}$').hasMatch(part);
    }).toList();
    composed = filtered.join('');
  }
  return stripPlusCode(composed.replaceAll(RegExp(r'\s+'), ' ').trim());
}

/// Photon（OSM 数据，免费公共实例）的备用地址整理。
String formatPhotonAddress(
  Map<String, dynamic> properties, {
  String? fallbackName,
}) {
  String pick(List<String> keys) {
    for (final key in keys) {
      final value = (properties[key] ?? '').toString().trim();
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  var composed = '';
  String normalize(String value) => value.replaceAll(RegExp(r'[\s,，、]+'), '');

  void add(String raw) {
    final value = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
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
    final needsSpace =
        RegExp(r'[A-Za-z0-9]$').hasMatch(composed) &&
        RegExp(r'^[A-Za-z0-9]').hasMatch(value);
    composed = needsSpace ? '$composed $value' : '$composed$value';
  }

  final street = pick(['street', 'road', 'pedestrian']);
  final house = pick(['housenumber', 'house_number', 'building']);
  add(pick(['state', 'province', 'region']));
  add(pick(['city', 'municipality', 'town', 'village']));
  add(pick(['county', 'city_district']));
  add(pick(['district', 'locality', 'suburb', 'neighbourhood', 'quarter']));
  if (street.isNotEmpty || house.isNotEmpty) {
    add('$street$house');
  }
  add(pick(['name']));
  if (composed.isEmpty) add(fallbackName ?? '');
  return stripPlusCode(composed.replaceAll(RegExp(r'\s+'), ' ').trim());
}
