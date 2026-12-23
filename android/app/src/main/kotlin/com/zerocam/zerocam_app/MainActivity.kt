package com.zerocam.zerocam_app

import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import com.zerocam.zerocam_app.location.MultiSourceLocationEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  private var locationEngine: MultiSourceLocationEngine? = null
  private var hapticChannel: MethodChannel? = null

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    val engine = MultiSourceLocationEngine(applicationContext)
    engine.register(flutterEngine.dartExecutor.binaryMessenger)
    locationEngine = engine

    hapticChannel =
      MethodChannel(
        flutterEngine.dartExecutor.binaryMessenger,
        "com.zerocam/haptic",
      ).also { channel ->
        channel.setMethodCallHandler { call, result ->
          if (call.method == "click") {
            performHapticClick()
            result.success(null)
          } else {
            result.notImplemented()
          }
        }
      }
  }

  override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
    locationEngine?.dispose()
    locationEngine = null
    hapticChannel?.setMethodCallHandler(null)
    hapticChannel = null
    super.cleanUpFlutterEngine(flutterEngine)
  }

  /**
   * 按钮点击触感：优先使用 Android 的 LRA click primitive，
   * 在 X 轴线性马达上得到短促、干净的“咔哒”反馈。
   */
  @Suppress("DEPRECATION")
  private fun performHapticClick() {
    try {
      // 尊重系统的触感反馈总开关；App 自己的开关在 Dart 侧控制。
      val hapticsEnabled =
        Settings.System.getInt(
          contentResolver,
          "haptic_feedback_enabled",
          1,
        ) != 0
      if (!hapticsEnabled) return

      val vibrator: Vibrator? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
          (getSystemService(VIBRATOR_MANAGER_SERVICE) as? VibratorManager)
            ?.defaultVibrator
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
          getSystemService(Vibrator::class.java)
        } else {
          @Suppress("DEPRECATION")
          getSystemService(VIBRATOR_SERVICE) as? Vibrator
        }
      if (vibrator == null || !vibrator.hasVibrator()) return

      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        try {
          val composition =
            VibrationEffect.startComposition()
              .addPrimitive(VibrationEffect.Composition.PRIMITIVE_CLICK, 1.0f)
              .compose()
          vibrator.vibrate(composition)
          return
        } catch (_: Throwable) {
          // 某些 ROM 不支持 composition，退到系统预置点击效果。
        }
      }
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
        vibrator.vibrate(
          VibrationEffect.createPredefined(VibrationEffect.EFFECT_CLICK),
        )
      } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        vibrator.vibrate(
          VibrationEffect.createOneShot(
            18L,
            VibrationEffect.DEFAULT_AMPLITUDE,
          ),
        )
      } else {
        @Suppress("DEPRECATION")
        vibrator.vibrate(18L)
      }
    } catch (_: Throwable) {
      // 没有震动权限或设备不支持时静默，不影响按钮功能。
    }
  }
}
