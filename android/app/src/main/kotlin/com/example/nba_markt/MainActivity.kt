package com.loqta.nba_markt

import android.content.Context
import android.content.Intent
import io.flutter.plugin.common.MethodChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		// Initialize Facebook SDK before GeneratedPluginRegistrant runs.
		// This prevents flutter_facebook_auth registration from failing on Android.
		try {
			val sdkClass = Class.forName("com.facebook.FacebookSdk")
			val initMethod = sdkClass.getMethod("sdkInitialize", Context::class.java)
			initMethod.invoke(null, applicationContext)
		} catch (_: Throwable) {
			// Keep app startup resilient; plugin may still initialize itself.
		}

		super.configureFlutterEngine(flutterEngine)

		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.loqta.nba_markt/listing_share")
			.setMethodCallHandler { call, result ->
				if (call.method != "share") {
					result.notImplemented()
					return@setMethodCallHandler
				}
				val text = call.argument<String>("text")
				if (text.isNullOrBlank()) {
					result.error("invalid_text", "Nothing to share", null)
					return@setMethodCallHandler
				}
				try {
					val send = Intent(Intent.ACTION_SEND).apply {
						type = "text/plain"
						putExtra(Intent.EXTRA_TEXT, text)
					}
					startActivity(Intent.createChooser(send, null))
					result.success(null)
				} catch (_: Exception) {
					result.error("unavailable", "Share sheet unavailable", null)
				}
			}
	}
}
