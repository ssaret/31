package com.example.geminiwatch.util

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.util.Base64
import androidx.compose.ui.geometry.Offset
import com.example.geminiwatch.Config
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.io.File

/** Штрих: точки в долях 0..1, толщина в долях стороны холста. */
class InkStroke(val points: List<Offset>, val width: Float, val eraser: Boolean)

object ImageEncoder {
    const val SIDE = 512
    val WIDTHS = floatArrayOf(0.012f, 0.024f, 0.04f)

    private fun dir(c: Context) = File(c.filesDir, "drawings").apply { mkdirs() }

    suspend fun save(context: Context, strokes: List<InkStroke>): File = withContext(Dispatchers.Default) {
        val bmp = Bitmap.createBitmap(SIDE, SIDE, Bitmap.Config.ARGB_8888)
        val bytes: ByteArray
        val ext: String
        try {
            val canvas = Canvas(bmp)
            canvas.drawColor(Color.WHITE)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                strokeCap = Paint.Cap.ROUND
                strokeJoin = Paint.Join.ROUND
            }
            for (s in strokes) {
                paint.color = if (s.eraser) Color.WHITE else Color.BLACK
                val w = s.width * SIDE
                if (s.points.size == 1) {
                    paint.style = Paint.Style.FILL
                    canvas.drawCircle(s.points[0].x * SIDE, s.points[0].y * SIDE, w / 2, paint)
                } else {
                    paint.style = Paint.Style.STROKE
                    paint.strokeWidth = w
                    val path = Path()
                    s.points.forEachIndexed { i, p ->
                        if (i == 0) path.moveTo(p.x * SIDE, p.y * SIDE) else path.lineTo(p.x * SIDE, p.y * SIDE)
                    }
                    canvas.drawPath(path, paint)
                }
            }
            var out = ByteArrayOutputStream()
            bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
            var e = "png"
            if (out.size() > Config.MAX_IMAGE_BYTES) {
                out = ByteArrayOutputStream(); bmp.compress(Bitmap.CompressFormat.JPEG, 85, out); e = "jpg"
            }
            if (out.size() > Config.MAX_IMAGE_BYTES) {
                out = ByteArrayOutputStream(); bmp.compress(Bitmap.CompressFormat.JPEG, 70, out); e = "jpg"
            }
            bytes = out.toByteArray(); ext = e
        } finally {
            bmp.recycle()
        }
        File(dir(context), "draw_${System.currentTimeMillis()}.$ext").also { it.writeBytes(bytes) }
    }

    fun mime(f: File) = if (f.extension == "png") "image/png" else "image/jpeg"
    fun base64(f: File): String = Base64.encodeToString(f.readBytes(), Base64.NO_WRAP)

    fun decodeThumb(path: String, targetPx: Int): Bitmap? {
        val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, o)
        var sample = 1
        while (o.outWidth / (sample * 2) >= targetPx) sample *= 2
        return BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
    }

    fun deleteAll(context: Context) { File(context.filesDir, "drawings").deleteRecursively() }
}
