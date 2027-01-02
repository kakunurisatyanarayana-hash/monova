package com.monova.monova_app

import android.Manifest
import android.graphics.Bitmap
import android.graphics.Matrix
import android.util.Size
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import java.util.concurrent.Executors
import java.io.ByteArrayOutputStream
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

/** Read the visible frame on demand. Only card scans return a photo, entirely in memory. */
class BillCameraActivity : ComponentActivity() {
    private lateinit var preview: PreviewView
    private val decoder = Executors.newSingleThreadExecutor()
    private val capture = ImageAnalysis.Builder()
        .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
        .setResolutionSelector(ResolutionSelector.Builder()
            .setResolutionStrategy(ResolutionStrategy(Size(1600, 1200),
                ResolutionStrategy.FALLBACK_RULE_CLOSEST_LOWER_THEN_HIGHER))
            .build())
        .build()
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
                    provider.bindToLifecycle(this, selector, stream, capture)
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
        processing = true
        scan.isEnabled = false
        message.text = ""
        // Use camera pixels, independent of the size of the on-screen preview.
        capture.targetRotation = preview.display.rotation
        val requested = java.util.concurrent.atomic.AtomicBoolean(true)
        val timeout = Runnable {
            if (requested.getAndSet(false) && !isFinishing && !isDestroyed) {
                capture.clearAnalyzer()
                retryCapture()
            }
        }
        preview.postDelayed(timeout, 8000)
        // Analyze one YUV frame on demand. Some cameras never deliver a still JPEG.
        capture.setAnalyzer(decoder) { image ->
            if (!requested.getAndSet(false)) {
                image.close()
                return@setAnalyzer
            }
            val frame = try {
                val degrees = image.imageInfo.rotationDegrees
                val raw = image.toBitmap()
                if (degrees == 0) raw else {
                    val rotation = Matrix().apply { postRotate(degrees.toFloat()) }
                    Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, rotation, true)
                        .also { if (it !== raw) raw.recycle() }
                }
            } catch (_: RuntimeException) {
                null
            } finally {
                image.close()
            }
            runOnUiThread {
                preview.removeCallbacks(timeout)
                capture.clearAnalyzer()
                if (isFinishing || isDestroyed) frame?.recycle()
                else if (frame == null) retryCapture()
                else readFrame(frame)
            }
        }
    }

    private fun retryCapture() {
        processing = false
        message.text = intent.getStringExtra("retry")
        scan.isEnabled = preview.previewStreamState.value == PreviewView.StreamState.STREAMING
    }

    private fun readFrame(frame: Bitmap) {
        reader.process(InputImage.fromBitmap(frame, 0)).addOnCompleteListener { task ->
            if (isFinishing || isDestroyed) {
                frame.recycle()
                return@addOnCompleteListener
            }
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
                frame.recycle()
                message.text = intent.getStringExtra("retry")
                scan.isEnabled = true
            } else {
                val json = rows.toString()
                if (json.length > 100000) {
                    frame.recycle()
                    return@addOnCompleteListener unavailable()
                }
                val result = Intent().putExtra("lines", json)
                if (!intent.getBooleanExtra("card", false)) {
                    frame.recycle()
                    setResult(RESULT_OK, result)
                    finish()
                } else {
                    processing = true
                    // Bound the activity result size and keep card photos off disk.
                    Thread {
                        val jpeg = try { cardPhoto(frame) } finally { frame.recycle() }
                        runOnUiThread {
                            if (!isFinishing && !isDestroyed) {
                                if (jpeg == null) unavailable() else {
                                    setResult(RESULT_OK, result.putExtra("photo", jpeg))
                                    finish()
                                }
                            }
                        }
                    }.start()
                }
            }
        }
    }

    private fun cardPhoto(frame: Bitmap): ByteArray? {
        val ratio = minOf(1.0, 1280.0 / maxOf(frame.width, frame.height))
        val scaled = Bitmap.createScaledBitmap(frame, (frame.width * ratio).toInt(),
            (frame.height * ratio).toInt(), true)
        try {
            val bytes = ByteArrayOutputStream()
            for (quality in listOf(85, 65, 40)) {
                bytes.reset()
                if (scaled.compress(Bitmap.CompressFormat.JPEG, quality, bytes) &&
                    bytes.size() <= 320000) return bytes.toByteArray()
            }
            return null
        } finally {
            if (scaled !== frame) scaled.recycle()
        }
    }

    override fun onDestroy() {
        capture.clearAnalyzer()
        decoder.shutdown()
        reader.close()
        super.onDestroy()
    }
}
