package com.pcoscompanion.pcos_companion

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val widgetChannel = "com.pcoscompanion.pcos_companion/widgets"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, widgetChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "updateWidgets") {
                    @Suppress("UNCHECKED_CAST")
                    val args = call.arguments as? Map<String, Any?> ?: emptyMap()
                    WidgetPrefs.save(applicationContext, args)
                    WidgetPrefs.refreshAll(applicationContext)
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }
    }
}
