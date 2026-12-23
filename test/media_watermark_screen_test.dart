import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zerocam_app/app_scope.dart';
import 'package:zerocam_app/screens/media_watermark_screen.dart';
import 'package:zerocam_app/services/app_controller.dart';
import 'package:zerocam_app/services/storage_service.dart';
import 'package:zerocam_app/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('图片水印页有素材、模板、内容字段与生成入口', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = AppController(StorageService(preferences));
    addTearDown(controller.dispose);

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      AppScope(
        controller: controller,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const MediaWatermarkScreen(kind: MediaWatermarkKind.image),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('图片水印'), findsOneWidget);
    expect(find.text('选择图片'), findsOneWidget);
    expect(find.text('水印模板'), findsOneWidget);
    expect(find.text('获取当前位置信息'), findsOneWidget);
    expect(find.text('水印选项'), findsOneWidget);
    expect(find.text('显示水印标题'), findsOneWidget);
    expect(find.text('显示海拔'), findsOneWidget);
    expect(find.text('水印标题'), findsOneWidget);
    expect(find.text('详细地址'), findsOneWidget);
    expect(find.text('纬度'), findsOneWidget);
    expect(find.text('经度'), findsOneWidget);
    expect(find.text('生成水印图片'), findsOneWidget);
    expect(find.textContaining('3:4（1080×1440）'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
