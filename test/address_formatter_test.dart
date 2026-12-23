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

    expect(
      address,
      'California Mountain View 1600 Amphitheatre Pkwy Googleplex',
    );
  });

  test('没有地址字段时返回空串', () {
    expect(formatPlacemarkAddress(const Placemark()), '');
  });

  test('OSM 备用地址按省市区道路门牌整理', () {
    final address = formatNominatimAddress({
      'state': '河南省',
      'city': '许昌市',
      'county': '禹州市',
      'suburb': '钧台街道',
      'road': '钧州大道',
      'house_number': '1号',
    }, '钧州大道1号, 禹州市, 许昌市, 河南省, 中国');

    expect(address, '河南省许昌市禹州市钧台街道钧州大道1号');
  });

  test('OSM 没有结构化地址时退回 display_name 并去除国家和邮编', () {
    final address = formatNominatimAddress(
      {},
      '钧州大道1号, 禹州市, 许昌市, 河南省, 中国, 461670',
    );

    expect(address, '钧州大道1号禹州市许昌市河南省');
  });

  test('系统地址末尾的 Open Location Code 会被移除', () {
    final address = formatPlacemarkAddress(
      const Placemark(
        name: '5F4Q+25H',
        street: '河南省许昌市禹州市5F4Q+25H',
        country: '中国',
        administrativeArea: '河南省',
        locality: '许昌市',
        subLocality: '禹州市',
      ),
    );

    expect(address, '河南省许昌市禹州市');
  });

  test('Photon 备用地址按省市区街道门牌整理', () {
    final address = formatPhotonAddress({
      'state': '河南省',
      'city': '许昌市',
      'county': '禹州市',
      'district': '钧台街道',
      'street': '钧州大道',
      'housenumber': '1号',
      'name': '钧州大道1号',
    });

    expect(address, '河南省许昌市禹州市钧台街道钧州大道1号');
  });
}
