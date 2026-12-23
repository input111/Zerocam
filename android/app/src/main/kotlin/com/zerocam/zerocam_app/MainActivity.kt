package com.zerocam.zerocam_app

import com.zerocam.zerocam_app.location.MultiSourceLocationEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
  private var locationEngine: MultiSourceLocationEngine? = null

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    val engine = MultiSourceLocationEngine(applicationContext)
    engine.register(flutterEngine.dartExecutor.binaryMessenger)
    locationEngine = engine
  }

  override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
    locationEngine?.dispose()
    locationEngine = null
    super.cleanUpFlutterEngine(flutterEngine)
  }
}
