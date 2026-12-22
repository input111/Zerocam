import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zerocam_app/models/app_template.dart';
import 'package:zerocam_app/models/watermark_data.dart';
import 'package:zerocam_app/theme/app_theme.dart';
import 'package:zerocam_app/widgets/watermark_overlay.dart';

WatermarkData _data({
  required String templateId,
  required String templateName,
  required Map<FieldKey, bool> fields,
  String project = '',
  String address = '',
}) {
  return WatermarkData(
    templateId: templateId,
    templateName: templateName,
    fields: fields,
    project: project,
    remark: '',
    weather: '',
    time: DateTime(2026, 12, 22, 9, 41, 7),
    address: address,
    latitude: 30.276142,
    longitude: 120.128331,
    accuracy: 3,
    altitude: 18,
  );
}

Widget _host(WatermarkData data) {
  return MaterialApp(
    theme: buildAppTheme(),
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 390,
          height: 360,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Colors.black),
              WatermarkOverlay(data: data),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('⚪道经纬度模板显示坐标、地址与时间', (tester) async {
    final data = _data(
      templateId: 'yuandao',
      templateName: '⚪道经纬度',
      project: '现场拍照',
      address: '浙江省杭州市西湖区文三路 478 号',
      fields: fieldsOf('yuandao'),
    );

    await tester.pumpWidget(_host(data));

    expect(find.text('现场拍照'), findsOneWidget);
    expect(find.textContaining('经度：120.128331'), findsOneWidget);
    expect(find.textContaining('纬度：30.276142'), findsOneWidget);
    expect(find.textContaining('地址：浙江省杭州市西湖区文三路 478 号'), findsOneWidget);
    expect(find.textContaining('时间：2026-12-22 09:41:07'), findsOneWidget);
  });

  testWidgets('通用模板显示实时时间、项目、地址与经纬度', (tester) async {
    final data = _data(
      templateId: 'engineering',
      templateName: '工程巡检',
      project: '文三路数字产业园改造项目',
      address: '浙江省杭州市西湖区文三路 478 号',
      fields: {
        ...fieldsOf('engineering'),
        FieldKey.altitude: true,
        FieldKey.accuracy: true,
      },
    );

    await tester.pumpWidget(_host(data));

    expect(find.text('09:41'), findsOneWidget);
    expect(find.text('文三路数字产业园改造项目'), findsOneWidget);
    expect(find.text('浙江省杭州市西湖区文三路 478 号'), findsOneWidget);
    expect(find.textContaining('N 30.276142°'), findsOneWidget);
    expect(find.textContaining('E 120.128331°'), findsOneWidget);
    expect(find.textContaining('海拔 18 m'), findsOneWidget);
  });
}
