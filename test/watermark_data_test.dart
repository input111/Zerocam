import 'package:flutter_test/flutter_test.dart';
import 'package:zerocam_app/models/app_template.dart';
import 'package:zerocam_app/models/watermark_data.dart';

void main() {
  test('水印标题显示开关可以序列化与恢复', () {
    final data = WatermarkData(
      templateId: 'official',
      templateName: '零点相机',
      fields: const {FieldKey.time: true},
      project: '',
      remark: '',
      weather: '',
      time: DateTime(2026, 12, 23, 22, 10),
      address: '',
      showTitle: false,
    );

    final restored = WatermarkData.fromJson(data.toJson());

    expect(restored, isNotNull);
    expect(restored!.showTitle, isFalse);
    expect(restored.templateName, '零点相机');
  });
}
