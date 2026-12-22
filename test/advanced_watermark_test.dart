import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zerocam_app/models/app_template.dart';
import 'package:zerocam_app/services/app_controller.dart';
import 'package:zerocam_app/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('高级水印内容只作用于本次拍摄并可恢复真实数据', () async {
    final prefs = await SharedPreferences.getInstance();
    final controller = AppController(StorageService(prefs));
    addTearDown(controller.dispose);

    await controller.setAdvancedEnabled(true);
    final fixedTime = DateTime(2030, 1, 2, 3, 4, 5);
    controller.updateShotOverrides((o) {
      o.time = fixedTime;
      o.templateName = '本次自定义模板';
      o.project = '本次自定义现场';
      o.address = '本次自定义地址';
      o.latitude = 12.345678;
      o.longitude = 123.456789;
      o.altitude = 100;
      o.accuracy = 5;
      o.weather = '晴';
      o.remark = '本次自定义备注';
    });

    final live = controller.buildWatermarkData(applyOverrides: true);
    expect(live.time, fixedTime);
    expect(live.templateName, '本次自定义模板');
    expect(live.project, '本次自定义现场');
    expect(live.address, '本次自定义地址');
    expect(live.latitude, 12.345678);
    expect(live.longitude, 123.456789);
    expect(live.altitude, 100);
    expect(live.accuracy, 5);
    expect(live.weather, '晴');
    expect(live.remark, '本次自定义备注');

    final snapshot = controller.buildCaptureSnapshot(imagePath: 'x');
    expect(snapshot.watermark.remark, '本次自定义备注');
    expect(snapshot.watermark.time, fixedTime);

    controller.clearShotOverrides();
    final afterReset = controller.buildWatermarkData(applyOverrides: true);
    expect(afterReset.remark, isNot('本次自定义备注'));
    expect(afterReset.time, isNot(fixedTime));

    await controller.setAdvancedEnabled(false);
    controller.updateShotOverrides((o) => o.remark = '不应生效');
    expect(
      controller.buildWatermarkData(applyOverrides: true).remark,
      isNot('不应生效'),
    );
  });

  test('模板项目、天气和备注可以编辑并持久化', () async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService(prefs);
    final first = AppController(storage);
    addTearDown(first.dispose);

    final fields = fieldsOf('engineering');
    await first.applyTemplate(
      templateId: 'engineering',
      name: '工程巡检',
      fields: fields,
      content: const TemplateContent(
        project: '东区管网检查',
        remark: '阀门已复核',
        weather: '小雨 12°C',
      ),
    );

    final data = first.buildWatermarkData(
      templateId: 'engineering',
      name: '工程巡检',
      fields: fields,
    );
    expect(data.project, '东区管网检查');
    expect(data.remark, '阀门已复核');
    expect(data.weather, '小雨 12°C');
    expect(first.contentFor('engineering').remark, '阀门已复核');

    final restored = AppController(storage);
    addTearDown(restored.dispose);
    expect(restored.contentFor('engineering').project, '东区管网检查');
    expect(restored.contentFor('engineering').remark, '阀门已复核');
    expect(restored.contentFor('engineering').weather, '小雨 12°C');
  });
}
