package com.loqta.nba_markt

import android.content.Context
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
	}
}
