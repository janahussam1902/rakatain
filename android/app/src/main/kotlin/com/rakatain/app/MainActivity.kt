package com.rakatain.app

import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rakatain/widget").setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    val data = call.arguments as? String
                    if (data == null || data.length > 16_000) {
                        result.error("invalid", null, null)
                    } else {
                        PrayerWidgetProvider.save(this, data)
                        result.success(true)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
