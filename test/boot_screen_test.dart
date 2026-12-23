import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zerocam_app/app_scope.dart';
import 'package:zerocam_app/screens/boot_screen.dart';
import 'package:zerocam_app/services/app_controller.dart';
import 'package:zerocam_app/services/storage_service.dart';
import 'package:zerocam_app/theme/app_theme.dart';

class _BootFakeController extends AppController {
  _BootFakeController(super.storage, {this.cachedOnly = false});

  final bool cachedOnly;

  @override
  Future<void> initialize() async {}

  @override
  bool get initializing => false;

  @override
  bool get locationReady => cachedOnly;

  @override
  bool get locationUsingCache => cachedOnly;

  @override
  bool get timeCalibrated => false;

  @override
  bool get allReady => false;

  @override
  bool get cameraReady => true;

  @override
  bool get cameraInitializing => false;

  @override
  String? get cameraError => null;

  @override
  bool get addressReady => false;

  @override
  bool get addressLoading => false;

  @override
  String? get addressError => null;

  @override
  double? get accuracy => cachedOnly ? 25 : null;

  @override
  double? get timeOffsetSeconds => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<_BootFakeController> pumpBoot(
    WidgetTester tester, {
    bool cachedOnly = false,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = _BootFakeController(
      StorageService(preferences),
      cachedOnly: cachedOnly,
    );
    addTearDown(controller.dispose);

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      AppScope(
        controller: controller,
        child: MaterialApp(theme: buildAppTheme(), home: const BootScreen()),
      ),
    );
    await tester.pump();
    return controller;
  }

  testWidgets('启动页自动显示多源定位，不要求手动点击快速定位', (tester) async {
    await pumpBoot(tester);

    expect(find.text('多源定位'), findsOneWidget);
    expect(find.textContaining('已自动并行'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '快速定位'), findsNothing);
    expect(find.textContaining('快速定位'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('缓存定位只显示坐标，不冒充实时，也不完成时间校准', (tester) async {
    await pumpBoot(tester, cachedOnly: true);

    expect(find.textContaining('缓存 · ±25 m'), findsOneWidget);
    expect(find.text('等待实时定位'), findsOneWidget);
    expect(find.textContaining('偏差'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
