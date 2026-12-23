import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'models/video_capture.dart';
import 'models/watermark_data.dart';
import 'navigation/route_observer.dart';
import 'screens/advanced_screen.dart';
import 'screens/boot_screen.dart';
import 'screens/camera_screen.dart';
import 'screens/editor_screen.dart';
import 'screens/media_watermark_screen.dart';
import 'screens/mine_screen.dart';
import 'screens/precision_screen.dart';
import 'screens/result_screen.dart';
import 'screens/templates_screen.dart';
import 'screens/video_result_screen.dart';
import 'screens/watermark_edit_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/app_toast.dart';

class ZeroCamApp extends StatelessWidget {
  const ZeroCamApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '零点相机',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      scaffoldMessengerKey: appMessengerKey,
      navigatorObservers: [appRouteObserver],
      initialRoute: '/',
      routes: {
        '/': (_) => const BootScreen(),
        '/camera': (_) => const CameraScreen(),
        '/templates': (_) => const TemplatesScreen(),
        '/mine': (_) => const MineScreen(),
        '/precision': (_) => const PrecisionScreen(),
        '/advanced': (_) => const AdvancedScreen(),
        '/watermark-edit': (_) => const WatermarkEditScreen(),
        '/image-watermark': (_) =>
            const MediaWatermarkScreen(kind: MediaWatermarkKind.image),
        '/video-watermark': (_) =>
            const MediaWatermarkScreen(kind: MediaWatermarkKind.video),
      },
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/editor':
            final argument = settings.arguments;
            final templateId = argument is String ? argument : 'engineering';
            return MaterialPageRoute<void>(
              builder: (_) => EditorScreen(templateId: templateId),
              settings: settings,
            );
          case '/result':
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (routeContext) {
                final argument = settings.arguments;
                if (argument is CaptureSnapshot) {
                  return ResultScreen(snapshot: argument);
                }
                final last = AppScope.read(routeContext).lastCapture;
                if (last != null) {
                  return ResultScreen(snapshot: last);
                }
                return const CameraScreen();
              },
            );
          case '/video-result':
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) {
                final argument = settings.arguments;
                if (argument is VideoCaptureRequest) {
                  return VideoResultScreen(request: argument);
                }
                return const CameraScreen();
              },
            );
        }
        return null;
      },
      onUnknownRoute: (settings) {
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const CameraScreen(),
        );
      },
    );
  }
}
