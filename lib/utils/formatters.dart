import '../theme/app_theme.dart';

String twoDigits(int value) => value.toString().padLeft(2, '0');

String formatClock(DateTime time) =>
    '${twoDigits(time.hour)}:${twoDigits(time.minute)}';

String formatClockSeconds(DateTime time) =>
    '${twoDigits(time.hour)}:${twoDigits(time.minute)}:${twoDigits(time.second)}';

String formatDateDots(DateTime time) =>
    '${time.year}.${twoDigits(time.month)}.${twoDigits(time.day)}';

String formatDateDashes(DateTime time) =>
    '${time.year}-${twoDigits(time.month)}-${twoDigits(time.day)}';

String formatDateTimeDashes(DateTime time) =>
    '${formatDateDashes(time)} ${formatClockSeconds(time)}';

String weekdayZh(DateTime time) => kChineseWeekdays[time.weekday - 1];

String formatTimeOffset(double? seconds) {
  if (seconds == null) return '--';
  final sign = seconds >= 0 ? '+' : '-';
  return '$sign${seconds.abs().toStringAsFixed(2)} s';
}

String formatAccuracy(double? accuracy) {
  if (accuracy == null) return '±-- m';
  // 模拟器或高精度 GNSS 可能给出亚米级结果；显示时最小为 ±1 m，避免出现“±0 m”。
  return '±${accuracy.round() < 1 ? 1 : accuracy.round()} m';
}

String formatLatitude(double? latitude) {
  if (latitude == null) return '--';
  final hemisphere = latitude >= 0 ? 'N' : 'S';
  return '$hemisphere ${latitude.abs().toStringAsFixed(6)}°';
}

String formatLongitude(double? longitude) {
  if (longitude == null) return '--';
  final hemisphere = longitude >= 0 ? 'E' : 'W';
  return '$hemisphere ${longitude.abs().toStringAsFixed(6)}°';
}

String formatCoordinatesInline(double? latitude, double? longitude) {
  return '${formatLatitude(latitude)}  ${formatLongitude(longitude)}';
}

String formatLongitudeValue(double? longitude) {
  if (longitude == null) return '--';
  return longitude.toStringAsFixed(6);
}

String formatLatitudeValue(double? latitude) {
  if (latitude == null) return '--';
  return latitude.toStringAsFixed(6);
}

String formatAltitude(double? altitude) {
  if (altitude == null) return '-- m';
  return '${altitude.toStringAsFixed(0)} m';
}

String shortAddress(String address, {int max = 24}) {
  if (address.length <= max) return address;
  return '${address.substring(0, max)}…';
}
