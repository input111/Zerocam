import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 全 App 统一的按钮触感反馈。
///
/// Android 端走原生 VibrationEffect（优先 LRA 的 CLICK primitive），
/// 尽量发挥 X 轴线性马达的短促触感；iOS 使用系统 Taptic Engine。
class HapticService {
  HapticService._();

  /// 由 AppController 在启动时从本地设置恢复；默认开启。
  static bool enabled = true;

  static const MethodChannel _channel = MethodChannel('com.zerocam/haptic');

  static void tap() {
    if (!enabled) return;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        unawaited(_androidClick());
        break;
      case TargetPlatform.iOS:
        unawaited(_systemImpact());
        break;
      default:
        unawaited(_systemSelection());
        break;
    }
  }

  static Future<void> _androidClick() async {
    try {
      await _channel.invokeMethod<void>('click');
    } catch (_) {
      // 原生通道不可用（例如某些测试环境）时退回 Flutter 的系统触感。
      await _systemImpact();
    }
  }

  static Future<void> _systemImpact() async {
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {
      // 没有触感硬件/测试环境时静默。
    }
  }

  static Future<void> _systemSelection() async {
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {
      // 没有触感硬件/测试环境时静默。
    }
  }

  static VoidCallback? wrap(VoidCallback? callback) {
    if (callback == null) return null;
    return () {
      tap();
      callback();
    };
  }

  static ValueChanged<T>? wrapValue<T>(ValueChanged<T>? callback) {
    if (callback == null) return null;
    return (T value) {
      tap();
      callback(value);
    };
  }
}
