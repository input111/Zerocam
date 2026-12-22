import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zerocam_app/models/app_template.dart';
import 'package:zerocam_app/services/app_controller.dart';
import 'package:zerocam_app/services/storage_service.dart';
import 'package:zerocam_app/widgets/watermark_settings_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('水印设置不暴露高级编辑入口，备注开关打开后出现输入框', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    final controller = AppController(StorageService(prefs));
    addTearDown(controller.dispose);
    controller.advancedEnabled = true;

    final fields = fieldsOf('yuandao')..[FieldKey.remark] = true;
    controller.active = ActiveTemplate(
      templateId: 'yuandao',
      name: '⚪道经纬度',
      fields: fields,
    );
    await controller.updateActiveContent(remark: '测试备注');

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WatermarkSettingsSheet(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 水印编辑入口只在“我的 → 高级功能”，普通拍摄的水印设置里不出现。
    expect(find.text('水印编辑'), findsNothing);
    expect(find.text('水印编辑，经纬度、地址、时间等仅本次修改'), findsNothing);

    // 打开备注开关后，备注输入框直接出现在备注行下方。
    expect(find.byType(TextField), findsOneWidget);
    final input = tester.widget<TextField>(find.byType(TextField));
    expect(input.controller?.text, '测试备注');
    expect(find.text('填写备注（写入水印）'), findsOneWidget);

    // 关闭备注开关，输入框随之隐藏。
    await controller.updateActiveFields(fields..[FieldKey.remark] = false);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
  });
}
