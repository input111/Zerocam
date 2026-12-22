import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zerocam_app/app_scope.dart';
import 'package:zerocam_app/screens/boot_screen.dart';
import 'package:zerocam_app/services/app_controller.dart';
import 'package:zerocam_app/services/storage_service.dart';
import 'package:zerocam_app/theme/app_theme.dart';

class _BootFakeController extends AppController {
  _BootFakeController(super.storage);

  bool _fast = false;

  @override
  Future<void> initialize() async {}

  @override
  bool get initializing => false;

  @override
  bool get locationReady => false;

  @override
  bool get highAccuracy => !_fast;

  @override
  Future<void> setHighAccuracy(bool value) async {
    _fast = !value;
    notifyListeners();
  }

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
  double? get accuracy => null;

  @override
  double? get timeOffsetSeconds => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('启动页在定位等待时提供快速定位入口', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = _BootFakeController(StorageService(preferences));
    addTearDown(controller.dispose);

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      AppScope(
        controller: controller,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const BootScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('高精度搜星'), findsOneWidget);
    final fastButton = find.widgetWithText(TextButton, '快速定位');
    expect(fastButton, findsOneWidget);

    await tester.tap(fastButton);
    await tester.pump();

    expect(find.textContaining('已切换快速定位'), findsOneWidget);
    expect(find.textContaining('高精度搜星'), findsNothing);
    expect(find.widgetWithText(TextButton, '快速定位'), findsNothing);
    expect(find.text('快速定位'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
