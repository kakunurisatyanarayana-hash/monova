package com.monova.monova_app

import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.hardware.biometrics.BiometricManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "monova/device_settings")
            .setMethodCallHandler { call, result ->
                if (call.method != "biometricEnrollment") {
                    result.notImplemented()
                } else {
                    try {
                        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            Intent(Settings.ACTION_BIOMETRIC_ENROLL).putExtra(
                                Settings.EXTRA_BIOMETRIC_AUTHENTICATORS_ALLOWED,
                                BiometricManager.Authenticators.BIOMETRIC_WEAK
                            )
                        } else Intent(Settings.ACTION_SECURITY_SETTINGS)
                        if (intent.resolveActivity(packageManager) != null) startActivity(intent)
                        else startActivity(Intent(Settings.ACTION_SECURITY_SETTINGS))
                        result.success(true)
                    } catch (_: Exception) { result.success(false) }
                }
            }
    }
}
