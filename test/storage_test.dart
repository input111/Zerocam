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

  test('首次启动使用零点相机官方默认模板', () async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService(prefs);
    final active = storage.loadActive();
    expect(active.templateId, 'official');
    expect(active.name, '零点相机官方');
    expect(active.fields[FieldKey.project], isTrue);
    expect(active.fields[FieldKey.remark], isTrue);
    expect(active.fields[FieldKey.accuracy], isTrue);
    expect(kTemplates.length, 10);
    expect(kTemplates.first.id, 'official');
  });

  test('旧的 ⚪道经纬度默认模板会迁移到官方模板', () async {
    SharedPreferences.setMockInitialValues({
      'zerocam.active.v2':
          '{"id":"yuandao","name":"⚪道经纬度","fields":{"time":true,"project":true,"address":true,"coords":true}}',
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService(prefs);
    final controller = AppController(storage);
    addTearDown(controller.dispose);

    expect(controller.active.templateId, 'yuandao');
    await controller.ensureOfficialDefaultTemplate();
    expect(controller.active.templateId, 'official');
    expect(controller.active.name, '零点相机官方');
    expect(storage.loadOfficialDefaultSeeded(), isTrue);
    expect(storage.loadActive().templateId, 'official');
  });

  test('模板名称和字段可以持久化并恢复', () async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService(prefs);
    final fields = fieldsOf('engineering')
      ..[FieldKey.weather] = true;

    await storage.saveActive(
      ActiveTemplate(
        templateId: 'engineering',
        name: '项目日检',
        fields: fields,
      ),
    );

    final restored = storage.loadActive();
    expect(restored.templateId, 'engineering');
    expect(restored.name, '项目日检');
    expect(restored.fields[FieldKey.weather], isTrue);
    expect(restored.fields[FieldKey.remark], isFalse);
  });
}
