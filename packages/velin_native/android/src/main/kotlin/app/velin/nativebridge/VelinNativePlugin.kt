package app.velin.nativebridge

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.ColorSpace
import android.graphics.ImageDecoder
import android.os.SystemClock
import android.util.Size
import android.view.Surface
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.Preview
import androidx.camera.core.DisplayOrientedMeteringPointFactory
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.AspectRatio
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.PluginRegistry
import io.flutter.view.TextureRegistry
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeout
import kotlinx.coroutines.TimeoutCancellationException
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.floor
import kotlin.math.min
import kotlin.math.sqrt

/** Camera, codecs and buffer ownership stay native. No bitmap crosses Pigeon. */
class VelinNativePlugin : FlutterPlugin, ActivityAware, NativeApi,
    PluginRegistry.RequestPermissionsResultListener, PluginRegistry.ActivityResultListener {
    private lateinit var context: Context
    private lateinit var registry: TextureRegistry
    private var activityBinding: ActivityPluginBinding? = null
    private val activity: Activity? get() = activityBinding?.activity
    private val workerExecutor = Executors.newSingleThreadExecutor()
    private val worker = workerExecutor.asCoroutineDispatcher()
    private val analysisExecutor = Executors.newSingleThreadExecutor()
    private val workBusy = AtomicBoolean(false)
    private var provider: ProcessCameraProvider? = null
    private var camera: Camera? = null
    private var imageCapture: ImageCapture? = null
    private var producer: TextureRegistry.SurfaceProducer? = null
    private var sessionOwner: SessionOwner? = null
    private var session: NativeCamera? = null
    private var opening: CompletableDeferred<NativeCamera>? = null
    private var permission: CompletableDeferred<Boolean>? = null
    private var saving: CompletableDeferred<Uri?>? = null
    private var capturing = false
    @Volatile private var detection: NativeDetection? = null
    @Volatile private var analysisFailed = false
    @Volatile private var analysisSession: String? = null
    private var lastAnalysis = 0L

    private class SessionOwner : LifecycleOwner {
        val state = LifecycleRegistry(this)
        override val lifecycle: Lifecycle get() = state
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        registry = binding.textureRegistry
        NativeApi.setUp(binding.binaryMessenger, this)
    }
    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        NativeApi.setUp(binding.binaryMessenger, null)
        stopCamera()
        permission?.complete(false)
        saving?.complete(null)
        opening?.completeExceptionally(FlutterError("interrupted"))
        workerExecutor.shutdown()
        analysisExecutor.shutdown()
    }
    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addRequestPermissionsResultListener(this)
        binding.addActivityResultListener(this)
    }
    override fun onDetachedFromActivityForConfigChanges() = detachActivity()
    override fun onDetachedFromActivity() = detachActivity()
    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) = onAttachedToActivity(binding)
    private fun detachActivity() {
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding?.removeActivityResultListener(this)
        activityBinding = null
        stopCamera()
        permission?.complete(false)
        saving?.complete(null)
        opening?.completeExceptionally(FlutterError("interrupted"))
    }
    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray): Boolean {
        if (code != 4192) return false
        permission?.complete(results.isNotEmpty() && results[0] == PackageManager.PERMISSION_GRANTED)
        permission = null
        return true
    }

    override fun onActivityResult(code: Int, result: Int, data: Intent?): Boolean {
        if (code != 4193) return false
        saving?.complete(if (result == Activity.RESULT_OK) data?.data else null)
        saving = null
        return true
    }

    override fun engineVersion() = "velin-core/1;opencv/4.14.0"

    override suspend fun openCamera(): NativeCamera = withContext(Dispatchers.Main.immediate) {
        session?.let { return@withContext it }
        if (opening != null) throw FlutterError("resourceLimit", "Camera is opening")
        val host = activity ?: throw FlutterError("interrupted")
        if (context.checkSelfPermission(Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
            if (permission != null) throw FlutterError("resourceLimit")
            val decision = CompletableDeferred<Boolean>()
            permission = decision
            host.requestPermissions(arrayOf(Manifest.permission.CAMERA), 4192)
            if (!decision.await()) throw FlutterError("permissionDenied")
        }
        val result = CompletableDeferred<NativeCamera>()
        opening = result
        val cameraProvider = ProcessCameraProvider.getInstance(context)
        cameraProvider.addListener({
            if (opening !== result || activity == null) return@addListener
            try {
                provider = cameraProvider.get()
                val owner = SessionOwner()
                sessionOwner = owner
                owner.state.currentState = Lifecycle.State.RESUMED
                val texture = registry.createSurfaceProducer()
                producer = texture
                val selector = ResolutionSelector.Builder()
                    .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                    .setResolutionStrategy(ResolutionStrategy(Size(1280,960),
                        ResolutionStrategy.FALLBACK_RULE_CLOSEST_LOWER_THEN_HIGHER)).build()
                val preview = Preview.Builder().setResolutionSelector(selector)
                    .setTargetRotation(Surface.ROTATION_0).build()
                val sessionId = UUID.randomUUID().toString()
                analysisSession = sessionId
                preview.setSurfaceProvider { request ->
                    texture.setSize(request.resolution.width,request.resolution.height)
                    request.setTransformationInfoListener(context.mainExecutor) { info ->
                        val rotated = info.rotationDegrees % 180 != 0
                        val data = NativeCamera(texture.id(),
                            (if(rotated) request.resolution.height else request.resolution.width).toLong(),
                            (if(rotated) request.resolution.width else request.resolution.height).toLong(),
                            (if(texture.handlesCropAndRotation()) 0 else info.rotationDegrees).toLong(), sessionId)
                        session = data
                        if (!result.isCompleted) result.complete(data)
                    }
                    request.provideSurface(texture.surface, context.mainExecutor) {}
                }
                val photoSelector = ResolutionSelector.Builder()
                    .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                    .setResolutionStrategy(ResolutionStrategy(Size(4032,3024),
                        ResolutionStrategy.FALLBACK_RULE_CLOSEST_LOWER_THEN_HIGHER))
                    .setResolutionFilter { sizes, _ -> sizes.filter { it.width.toLong()*it.height <= 16000000 } }
                    .build()
                imageCapture = ImageCapture.Builder().setResolutionSelector(photoSelector)
                    .setCaptureMode(ImageCapture.CAPTURE_MODE_MAXIMIZE_QUALITY)
                    .setJpegQuality(95).setTargetRotation(Surface.ROTATION_0).build()
                val analyzer = ImageAnalysis.Builder().setResolutionSelector(selector)
                    .setTargetRotation(Surface.ROTATION_0)
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST).build()
                analyzer.setAnalyzer(analysisExecutor) { frame ->
                    try {
                        val now = SystemClock.elapsedRealtime()
                        if (now-lastAnalysis >= 125 && !workBusy.get()) {
                            lastAnalysis = now
                            val crop = frame.cropRect
                            val plane = frame.planes[0]
                            val found = if(plane.pixelStride == 1) decodeDetection(NativeEngine.detectLuma(
                                plane.buffer, frame.width, frame.height, plane.rowStride,
                                crop.left,crop.top,crop.width(),crop.height(),frame.imageInfo.rotationDegrees)) else null
                            if(analysisSession == sessionId) {
                                detection = found
                                analysisFailed = plane.pixelStride != 1
                            }
                        }
                    } catch (_: Exception) {
                        if(analysisSession == sessionId) { detection = null; analysisFailed = true }
                    }
                    finally { frame.close() }
                }
                camera = provider!!.bindToLifecycle(owner,CameraSelector.DEFAULT_BACK_CAMERA,
                    preview,imageCapture,analyzer)
            } catch (error: Exception) {
                stopCamera()
                if(!result.isCompleted) result.completeExceptionally(FlutterError("cameraUnavailable"))
            }
        },context.mainExecutor)
        try { withTimeout(10000) { result.await() } }
        catch (_: TimeoutCancellationException) {
            stopCamera()
            throw FlutterError("cameraUnavailable")
        } finally { if(opening === result) opening = null }
    }

    private fun stopCamera() {
        analysisSession = null
        sessionOwner?.state?.currentState = Lifecycle.State.DESTROYED
        provider?.unbindAll()
        producer?.release()
        producer = null; camera = null; imageCapture = null
        sessionOwner = null; session = null; detection = null; analysisFailed = false
    }
    override suspend fun closeCamera() = withContext(Dispatchers.Main.immediate) {
        opening?.completeExceptionally(FlutterError("interrupted"))
        opening = null
        stopCamera()
    }
    override fun latestDetection(): NativeDetection? {
        if(analysisFailed) throw FlutterError("processing")
        return detection
    }
    override suspend fun focus(x: Double,y: Double) = withContext(Dispatchers.Main.immediate) {
        if(!x.isFinite() || !y.isFinite() || x !in 0.0..1.0 || y !in 0.0..1.0) throw FlutterError("invalidGeometry")
        val active = camera ?: throw FlutterError("cameraUnavailable")
        val display = activity?.display ?: throw FlutterError("cameraUnavailable")
        val point = DisplayOrientedMeteringPointFactory(display,active.cameraInfo,1f,1f)
            .createPoint(x.toFloat(),y.toFloat())
        active.cameraControl.startFocusAndMetering(FocusMeteringAction.Builder(point).build())
        Unit
    }
    override suspend fun setTorch(enabled: Boolean) = withContext(Dispatchers.Main.immediate) {
        val active = camera ?: throw FlutterError("cameraUnavailable")
        if(enabled && !active.cameraInfo.hasFlashUnit()) throw FlutterError("unsupported")
        active.cameraControl.enableTorch(enabled)
        Unit
    }

    override suspend fun capture(destination: String): NativeImage = withContext(Dispatchers.Main.immediate) {
        if(capturing) throw FlutterError("resourceLimit")
        val active = imageCapture ?: throw FlutterError("cameraUnavailable")
        capturing = true
        try {
            val target = ownedFile(destination)
            if(target.exists()) throw FlutterError("storage", "Destination exists")
            val temporary = File(target.path+".part")
            val result = CompletableDeferred<NativeImage>()
            active.takePicture(ImageCapture.OutputFileOptions.Builder(temporary).build(),workerExecutor,
                object : ImageCapture.OnImageSavedCallback {
                    override fun onImageSaved(output: ImageCapture.OutputFileResults) {
                        try {
                            FileOutputStream(temporary,true).use { it.fd.sync() }
                            Files.move(temporary.toPath(),target.toPath(),StandardCopyOption.ATOMIC_MOVE)
                            result.complete(imageInfo(target))
                        } catch(error: Exception) {
                            temporary.delete()
                            result.completeExceptionally(FlutterError("storage"))
                        }
                    }
                    override fun onError(error: ImageCaptureException) {
                        temporary.delete()
                        result.completeExceptionally(FlutterError(
                            if(error.imageCaptureError == ImageCapture.ERROR_FILE_IO) "storage" else "cameraUnavailable"))
                    }
                })
            result.await()
        } finally { capturing = false }
    }

    private fun ownedFile(path: String): File {
        val file = File(path).canonicalFile
        if(listOf(context.filesDir,context.cacheDir).none {
            file.toPath().startsWith(it.canonicalFile.toPath()) && file != it.canonicalFile })
            throw FlutterError("storage", "Path is outside app storage")
        return file
    }
    private fun imageInfo(file: File): NativeImage {
        if(!file.isFile || file.length() > 100L*1024*1024) throw FlutterError("invalidImage")
        var width = 0; var height = 0
        // Header callback runs before allocation; abort intentionally after reading metadata.
        try {
            ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { _, info, _ ->
                width = info.size.width; height = info.size.height
                throw HeaderRead()
            }
        } catch (_: HeaderRead) { }
        if(width < 2 || height < 2 || width.toLong()*height > 100000000) throw FlutterError("invalidImage")
        return NativeImage(file.path,width.toLong(),height.toLong())
    }
    private class HeaderRead : RuntimeException()
    private fun decode(file: File,pixels: Long,edge: Int = 32768): Bitmap {
        val info = imageInfo(file)
        val factor = min(1.0,min(sqrt(pixels/(info.width.toDouble()*info.height)),
            edge.toDouble()/maxOf(info.width,info.height)))
        return ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { decoder, _, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.isMutableRequired = true
            decoder.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB))
            decoder.setTargetSize(maxOf(2,floor(info.width*factor).toInt()),
                maxOf(2,floor(info.height*factor).toInt()))
            decoder.setOnPartialImageListener { false }
        }
    }
    private suspend fun <T> imageWork(block: () -> T): T {
        if(!workBusy.compareAndSet(false,true)) throw FlutterError("resourceLimit")
        try {
            return withContext(worker) {
                try { block() }
                catch(error: FlutterError) { throw error }
                catch(error: OutOfMemoryError) { throw FlutterError("resourceLimit") }
                catch(error: Exception) {
                    throw FlutterError(if(error.message == "cancelled") "cancelled" else "processing")
                }
            }
        } finally { workBusy.set(false) }
    }
    override suspend fun inspect(path: String): NativeImage = imageWork { imageInfo(ownedFile(path)) }
    override suspend fun detect(path: String): NativeDetection? = imageWork {
        val bitmap = decode(ownedFile(path),960L*960,960)
        try { decodeDetection(NativeEngine.detectBitmap(bitmap)) } finally { bitmap.recycle() }
    }
    private fun decodeDetection(values: DoubleArray?): NativeDetection? =
        values?.let { NativeDetection(it.take(8),it[8]) }

    override suspend fun render(request: NativeRenderRequest): NativeImage {
        if(request.quality !in 70..100 || request.maxPixels !in 4..24000000 ||
            request.corners.size != 8 || request.revision < 0) throw FlutterError("invalidImage")
        NativeEngine.createJob(request.jobId)
        try { return imageWork {
            val target = ownedFile(request.destination)
            if(target.exists()) throw FlutterError("storage", "Destination exists")
            val source = decode(ownedFile(request.source),24000000)
            val temporary = File(target.path+".part")
            try {
                val result = NativeEngine.render(source,request.corners.toDoubleArray(),
                    request.quarterTurns.toInt(),request.preset.toInt(),request.shadowStrength,
                    request.scale,request.maxPixels,request.jobId)
                try {
                    FileOutputStream(temporary).use { stream ->
                        if(!result.compress(Bitmap.CompressFormat.JPEG,request.quality.toInt(),stream))
                            throw FlutterError("processing")
                        stream.fd.sync()
                    }
                    Files.move(temporary.toPath(),target.toPath(),StandardCopyOption.ATOMIC_MOVE)
                    NativeImage(target.path,result.width.toLong(),result.height.toLong())
                } finally { result.recycle() }
            } finally { source.recycle(); temporary.delete() }
        } } finally { NativeEngine.releaseJob(request.jobId) }
    }
    override fun cancel(jobId: String) { NativeEngine.cancelJob(jobId) }
    override suspend fun excludeFromBackup(directory: String) {
        // Entire private files domain is excluded by the application extraction rules.
        imageWork { ownedFile(directory); Unit }
    }

    override suspend fun saveDocument(path: String): Boolean {
        val file = ownedFile(path)
        if (!file.isFile) throw FlutterError("storage")
        val destination = withContext(Dispatchers.Main.immediate) {
            if (saving != null) throw FlutterError("resourceLimit")
            val host = activity ?: throw FlutterError("interrupted")
            val decision = CompletableDeferred<Uri?>()
            saving = decision
            try {
                host.startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("application/pdf")
                    .putExtra(Intent.EXTRA_TITLE, file.name), 4193)
            } catch (_: Exception) {
                saving = null
                throw FlutterError("unsupported")
            }
            decision
        }.await() ?: return false
        withContext(Dispatchers.IO) {
            val resolver = context.contentResolver
            try {
                val output = resolver.openOutputStream(destination, "wt") ?: throw FlutterError("storage")
                output.use { stream -> FileInputStream(file).use { it.copyTo(stream) } }
            } catch (error: Exception) {
                // Do not leave an empty or truncated document at the user's chosen location.
                try { DocumentsContract.deleteDocument(resolver, destination) } catch (_: Exception) { }
                throw if (error is FlutterError) error else FlutterError("storage")
            }
        }
        return true
    }
}
