import 'dart:convert';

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

  test('首次启动使用零点相机默认模板', () async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService(prefs);
    final active = storage.loadActive();
    expect(active.templateId, 'official');
    expect(active.name, '零点相机');
    expect(active.fields[FieldKey.project], isTrue);
    expect(active.fields[FieldKey.remark], isTrue);
    expect(active.fields[FieldKey.accuracy], isTrue);
    expect(kTemplates.length, 16);
    expect(kTemplates.first.id, 'official');
  });

  test('模板默认内容不再包含写死的文三路/城市/项目样例', () {
    const banned = ['文三路', '云栖', '湖滨', '城西', 'A 座', '多云 9°C'];
    for (final template in kTemplates) {
      final content = TemplateContent.fromDefinition(template);
      final combined =
          '${content.project}|${content.remark}|${content.weather}';
      for (final word in banned) {
        expect(
          combined,
          isNot(contains(word)),
          reason: '${template.id} 默认内容不应包含 $word',
        );
      }
    }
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
    expect(controller.active.name, '零点相机');
    expect(storage.loadOfficialDefaultSeeded(), isTrue);
    expect(storage.loadActive().templateId, 'official');
  });

  test('已保存的旧官方模板名称会迁移为“零点相机”', () async {
    SharedPreferences.setMockInitialValues({
      'zerocam.active.v2': jsonEncode({
        'id': 'official',
        'name': '零点相机官方',
        'fields': {
          'time': true,
          'project': true,
          'address': true,
          'coords': true,
          'accuracy': true,
          'remark': true,
        },
      }),
      'zerocam.officialDefaultSeeded.v1': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService(prefs);
    final controller = AppController(storage);
    addTearDown(controller.dispose);

    await controller.ensureOfficialDefaultTemplate();

    expect(controller.active.templateId, 'official');
    expect(controller.active.name, '零点相机');
    expect(storage.loadActive().name, '零点相机');
  });

  test('触感震动默认开启并可以关闭', () async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService(prefs);

    expect(storage.loadHapticEnabled(), isTrue);
    await storage.saveHapticEnabled(false);
    expect(storage.loadHapticEnabled(), isFalse);
  });

  test('模板名称和字段可以持久化并恢复', () async {
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService(prefs);
    final fields = fieldsOf('engineering')..[FieldKey.weather] = true;

    await storage.saveActive(
      ActiveTemplate(templateId: 'engineering', name: '项目日检', fields: fields),
    );

    final restored = storage.loadActive();
    expect(restored.templateId, 'engineering');
    expect(restored.name, '项目日检');
    expect(restored.fields[FieldKey.weather], isTrue);
    expect(restored.fields[FieldKey.remark], isFalse);
  });

  test('旧模板里的示例地点和项目会自动清理，用户自定义内容保持不变', () async {
    SharedPreferences.setMockInitialValues({
      'zerocam.templateContent.v1': jsonEncode({
        'engineering': {
          'project': '文三路数字产业园改造项目',
          'remark': 'A 座 3F 消防管道复查',
          'weather': '多云 9°C',
        },
        'store': {'project': '我的自定义项目', 'remark': '现场复核完成', 'weather': '小雨'},
      }),
    });
    final prefs = await SharedPreferences.getInstance();
    final contents = StorageService(prefs).loadTemplateContents();

    expect(contents['engineering']!.project, '工程巡检');
    expect(contents['engineering']!.remark, '');
    expect(contents['engineering']!.weather, '');
    expect(contents['store']!.project, '我的自定义项目');
    expect(contents['store']!.remark, '现场复核完成');
    expect(contents['store']!.weather, '小雨');
  });
}
