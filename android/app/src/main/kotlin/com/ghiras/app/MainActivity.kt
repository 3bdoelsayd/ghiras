package com.ghiras.app

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ZekrWidgetProvider.CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> {
                        ZekrWidgetProvider.saveAndRefresh(
                            context = this,
                            enabled = call.argument<Boolean>("enabled") ?: false,
                            items = call.argument<List<String>>("items") ?: emptyList(),
                            startMinutes = call.argument<Int>("startMinutes") ?: 8 * 60,
                            endMinutes = call.argument<Int>("endMinutes") ?: 22 * 60,
                            times = call.argument<List<Int>>("times") ?: emptyList(),
                        )
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
