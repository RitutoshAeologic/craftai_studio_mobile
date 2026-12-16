package com.aeologic.craftaistudio

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "craft_ai/share")
            .setMethodCallHandler { call, result ->
                if (call.method != "share") return@setMethodCallHandler result.notImplemented()
                try {
                    val path = call.argument<String>("path") ?: return@setMethodCallHandler result.error("share", "Missing path", null)
                    val mime = call.argument<String>("mime") ?: "image/png"
                    val target = call.argument<String>("target")
                    result.success(ShareHelper.share(this, path, mime, target))
                } catch (e: Exception) {
                    result.error("share", e.message, null)
                }
            }
    }
}
