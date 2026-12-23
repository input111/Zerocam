import 'package:flutter_test/flutter_test.dart';
import 'package:zerocam_app/models/location_fix.dart';

void main() {
  test('拒绝 0,0 与越界坐标', () {
    final zero = LocationFix(
      latitude: 0,
      longitude: 0,
      timestamp: DateTime.now().toUtc(),
      provider: 'gps',
    );
    final outOfRange = LocationFix(
      latitude: 95,
      longitude: 200,
      timestamp: DateTime.now().toUtc(),
      provider: 'gps',
    );

    expect(zero.isValidCoordinate, isFalse);
    expect(outOfRange.isValidCoordinate, isFalse);
  });

  test('模拟器返回的 0 精度与 1970 时间不会被当成有效精度/时间', () {
    final fix = LocationFix.fromNative({
      'latitude': 34.155,
      'longitude': 113.488,
      'accuracy': 0.0,
      'timestamp': 0,
      'ageMs': 19,
      'provider': 'gps',
    });

    expect(fix.accuracy, isNull);
    expect(fix.hasReliableTimestamp, isFalse);
  });

  test('正常定位的时间戳与正精度被保留', () {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final fix = LocationFix.fromNative({
      'latitude': 34.155,
      'longitude': 113.488,
      'accuracy': 12.5,
      'timestamp': now,
      'ageMs': 100,
      'provider': 'network',
    });

    expect(fix.accuracy, 12.5);
    expect(fix.hasReliableTimestamp, isTrue);
    expect(fix.isValidCoordinate, isTrue);
  });
}
