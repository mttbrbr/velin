package app.velin.nativebridge

import android.graphics.Bitmap
import java.nio.ByteBuffer

internal object NativeEngine {
    init { System.loadLibrary("velin_jni") }
    external fun detectBitmap(bitmap: Bitmap): DoubleArray?
    external fun detectLuma(buffer: ByteBuffer, width: Int, height: Int,
        stride: Int, left: Int, top: Int, cropWidth: Int, cropHeight: Int,
        rotation: Int): DoubleArray?
    external fun createJob(id: String)
    external fun cancelJob(id: String)
    external fun releaseJob(id: String)
    external fun render(bitmap: Bitmap, corners: DoubleArray, rotation: Int,
        preset: Int, shadow: Double, scale: Double, maxPixels: Long, job: String): Bitmap
}
