import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zerocam_app/app_scope.dart';
import 'package:zerocam_app/screens/advanced_screen.dart';
import 'package:zerocam_app/services/app_controller.dart';
import 'package:zerocam_app/services/storage_service.dart';
import 'package:zerocam_app/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('高级功能只保留三个工具入口，不再有启用开关', (tester) async {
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
          home: const AdvancedScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('水印编辑'), findsOneWidget);
    expect(find.text('图片水印添加'), findsOneWidget);
    expect(find.text('视频水印添加'), findsOneWidget);
    expect(find.text('启用水印编辑'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
