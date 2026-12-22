import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:zerocam_app/utils/address_formatter.dart';

void main() {
  test('Android 风格：完整的 street 行不会重复省市信息', () {
    final address = formatPlacemarkAddress(
      const Placemark(
        name: '黄龙万科中心',
        street: '中国浙江省杭州市西湖区西湖北线黄龙万科中心 邮政编码：310058',
        country: '中国',
        postalCode: '310058',
        administrativeArea: '浙江省',
        locality: '杭州市',
        subLocality: '西湖区',
        thoroughfare: '西湖北线',
      ),
    );

    expect(address, '浙江省杭州市西湖区西湖北线黄龙万科中心');
  });

  test('iOS 风格：街道与门牌分段拼接', () {
    final address = formatPlacemarkAddress(
      const Placemark(
        name: '黄龙万科中心',
        street: '文三路478号',
        country: '中国',
        administrativeArea: '浙江省',
        subAdministrativeArea: '杭州市',
        locality: '西湖区',
        thoroughfare: '文三路',
        subThoroughfare: '478号',
      ),
    );

    expect(address, '浙江省杭州市西湖区文三路478号黄龙万科中心');
  });

  test('英文地址自动补空格', () {
    final address = formatPlacemarkAddress(
      const Placemark(
        name: 'Googleplex',
        street: '1600 Amphitheatre Pkwy',
        administrativeArea: 'California',
        locality: 'Mountain View',
      ),
    );

    expect(address, 'California Mountain View 1600 Amphitheatre Pkwy Googleplex');
  });

  test('没有地址字段时返回空串', () {
    expect(formatPlacemarkAddress(const Placemark()), '');
  });
}
