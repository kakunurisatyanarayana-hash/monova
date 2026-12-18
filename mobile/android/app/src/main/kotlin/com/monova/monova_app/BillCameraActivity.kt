package com.monova.monova_app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import androidx.activity.ComponentActivity
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.Preview
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import org.json.JSONArray

/** Read the visible frame on demand. No photo is saved or passed through the gallery. */
class BillCameraActivity : ComponentActivity() {
    private lateinit var preview: PreviewView
    private lateinit var scan: Button
    private lateinit var message: TextView
    private val reader by lazy { TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS) }
    private var processing = false
    private val permission = registerForActivityResult(ActivityResultContracts.RequestPermission()) {
        if (it) openCamera() else unavailable()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        preview = PreviewView(this).apply {
            implementationMode = PreviewView.ImplementationMode.COMPATIBLE
            scaleType = PreviewView.ScaleType.FIT_CENTER
        }
        message = TextView(this).apply { setPadding(24, 8, 24, 8) }
        scan = Button(this).apply {
            text = intent.getStringExtra("scan")
            isEnabled = false
            setOnClickListener { recognize() }
        }
        val cancel = Button(this).apply {
            text = intent.getStringExtra("cancel")
            setOnClickListener { finish() }
        }
        val controls = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            addView(cancel, LinearLayout.LayoutParams(0, -2, 1f))
            addView(scan, LinearLayout.LayoutParams(0, -2, 2f))
        }
        setContentView(LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            fitsSystemWindows = true
            addView(preview, LinearLayout.LayoutParams(-1, 0, 1f))
            addView(message)
            addView(controls)
        })
        preview.previewStreamState.observe(this) {
            scan.isEnabled = !processing && it == PreviewView.StreamState.STREAMING
        }
        if (checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
            openCamera()
        } else {
            permission.launch(Manifest.permission.CAMERA)
        }
    }

    private fun openCamera() {
        val future = ProcessCameraProvider.getInstance(this)
        future.addListener({
            if (!isFinishing && !isDestroyed) {
                try {
                    val provider = future.get()
                    val selector = if (provider.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA))
                        CameraSelector.DEFAULT_BACK_CAMERA else CameraSelector.DEFAULT_FRONT_CAMERA
                    val stream = Preview.Builder().build()
                    stream.setSurfaceProvider(preview.surfaceProvider)
                    provider.bindToLifecycle(this, selector, stream)
                    preview.postDelayed({
                        if (!isFinishing && !isDestroyed && !processing &&
                            preview.previewStreamState.value != PreviewView.StreamState.STREAMING) unavailable()
                    }, 15000)
                } catch (_: Exception) {
                    unavailable()
                }
            }
        }, ContextCompat.getMainExecutor(this))
    }

    private fun unavailable() {
        setResult(RESULT_FIRST_USER)
        finish()
    }

    private fun recognize() {
        if (processing) return
        val frame = preview.bitmap ?: return unavailable()
        processing = true
        scan.isEnabled = false
        message.text = ""
        reader.process(InputImage.fromBitmap(frame, 0)).addOnCompleteListener { task ->
            frame.recycle()
            if (isFinishing || isDestroyed) return@addOnCompleteListener
            processing = false
            val rows = JSONArray()
            if (task.isSuccessful) {
                for (block in task.result.textBlocks) for (line in block.lines) {
                    val box = line.boundingBox ?: continue
                    if (line.text.isNotBlank()) rows.put(JSONArray()
                        .put(line.text).put(box.left).put(box.top).put(box.height()))
                }
            }
            if (rows.length() == 0) {
                message.text = intent.getStringExtra("retry")
                scan.isEnabled = true
            } else {
                val json = rows.toString()
                if (json.length > 100000) return@addOnCompleteListener unavailable()
                setResult(RESULT_OK, Intent().putExtra("lines", json))
                finish()
            }
        }
    }

    override fun onDestroy() {
        reader.close()
        super.onDestroy()
    }
}
