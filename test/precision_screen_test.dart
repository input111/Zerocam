import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zerocam_app/app_scope.dart';
import 'package:zerocam_app/screens/precision_screen.dart';
import 'package:zerocam_app/services/app_controller.dart';
import 'package:zerocam_app/services/storage_service.dart';
import 'package:zerocam_app/theme/app_theme.dart';

class _FakeController extends AppController {
  _FakeController(super.storage);

  @override
  bool get locationReady => true;

  @override
  double? get accuracy => 200;

  @override
  double? get altitude => null;

  @override
  double? get timeOffsetSeconds => 0.05;

  @override
  double? get updateHz => 0.2;

  @override
  bool get highAccuracy => true;

  @override
  bool get realtime => true;

  @override
  bool get addressReady => true;

  @override
  bool get addressLoading => false;

  @override
  String get addressStatusText => '已完成';

  @override
  String get displayAddress => '河南省许昌市禹州市钧台街道';
}

void main() {
  testWidgets('±200 m 时定位页不溢出并显示 200 m 刻度', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final controller = _FakeController(StorageService(preferences));

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      AppScope(
        controller: controller,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const PrecisionScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('200'), findsOneWidget);
    expect(find.text('200 m'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
