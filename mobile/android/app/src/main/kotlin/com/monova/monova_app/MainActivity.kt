package com.monova.monova_app

import androidx.activity.result.contract.ActivityResultContracts
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.hardware.biometrics.BiometricManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var scanReply: MethodChannel.Result? = null
    private val billCamera = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { response ->
        val reply = scanReply ?: return@registerForActivityResult
        scanReply = null
        when (response.resultCode) {
            RESULT_OK -> reply.success(response.data?.getStringExtra("lines"))
            RESULT_CANCELED -> reply.success(null)
            else -> reply.error("camera", "Preview unavailable", null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "monova/bill_camera")
            .setMethodCallHandler { call, result ->
                if (call.method != "scan") {
                    result.notImplemented()
                } else if (scanReply != null) {
                    result.error("busy", "Camera in use", null)
                } else {
                    scanReply = result
                    try {
                        billCamera.launch(Intent(this, BillCameraActivity::class.java)
                            .putExtra("scan", call.argument<String>("scan"))
                            .putExtra("cancel", call.argument<String>("cancel"))
                            .putExtra("retry", call.argument<String>("retry")))
                    } catch (_: Exception) {
                        scanReply = null
                        result.error("camera", "Preview unavailable", null)
                    }
                }
            }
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
