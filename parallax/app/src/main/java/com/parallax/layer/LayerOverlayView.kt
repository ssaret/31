package com.parallax.layer

import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.os.SystemClock
import android.view.View
import java.util.Locale

class LayerOverlayView(context: Context) : View(context) {

    private val density = resources.displayMetrics.density

    private val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = 1.5f * density
        color = Color.WHITE
    }

    private val textOutlinePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = 2.5f * density
        color = Color.BLACK
        textSize = 11f * density
    }

    private val textFillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.FILL
        color = Color.WHITE
        textSize = 11f * density
    }

    private val maxItems = 128
    private val idBuf = IntArray(maxItems)
    private val rectBuf = FloatArray(maxItems * 4)
    private val distBuf = FloatArray(maxItems)

    private val tracked = LinkedHashMap<Int, ProjectedBounds>()
    private val cornerRadiusPx = 4f * density
    private val labelPadPx = 3f * density
    private val rectF = RectF()

    private var lastFrameMs = SystemClock.elapsedRealtime()

    override fun onSizeChanged(w: Int, h: Int, oldw: Int, oldh: Int) {
        super.onSizeChanged(w, h, oldw, oldh)
        LayerBridge.nativeSetViewport(w, h, density)
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)

        val nowMs = SystemClock.elapsedRealtime()
        val dtSec = ((nowMs - lastFrameMs).coerceIn(1L, 100L)) / 1000f
        lastFrameMs = nowMs

        val w = width
        val h = height
        if (w <= 0 || h <= 0 || !LayerBridge.nativeIsReady()) {
            postInvalidateOnAnimation()
            return
        }

        LayerBridge.nativeSetViewport(w, h, density)
        val count = LayerBridge.nativeCopyBounds(idBuf, rectBuf, distBuf, maxItems)

        val seenIds = HashSet<Int>(count * 2)
        val interpAlpha = (dtSec / 0.20f).coerceIn(0f, 1f)
        val fadeStep = dtSec / 0.15f
        val baseAlpha = 0.75f

        for (i in 0 until count) {
            val dist = distBuf[i]
            if (dist > 35f) {
                continue
            }
            val id = idBuf[i]
            val left = rectBuf[i * 4 + 0]
            val top = rectBuf[i * 4 + 1]
            val right = rectBuf[i * 4 + 2]
            val bottom = rectBuf[i * 4 + 3]

            if (right < 0f || left > w || bottom < 0f || top > h) {
                continue
            }

            seenIds.add(id)
            val current = tracked[id]
            if (current == null) {
                tracked[id] = ProjectedBounds(
                    id = id,
                    left = left,
                    top = top,
                    right = right,
                    bottom = bottom,
                    distanceMeters = dist,
                    alpha = baseAlpha,
                    missingSec = 0f
                )
            } else {
                current.left += (left - current.left) * interpAlpha
                current.top += (top - current.top) * interpAlpha
                current.right += (right - current.right) * interpAlpha
                current.bottom += (bottom - current.bottom) * interpAlpha
                current.distanceMeters = dist
                current.missingSec = 0f
                current.alpha += (baseAlpha - current.alpha) * interpAlpha
            }
        }

        val iterator = tracked.entries.iterator()
        while (iterator.hasNext()) {
            val entry = iterator.next()
            val item = entry.value
            if (!seenIds.contains(entry.key)) {
                item.missingSec += dtSec
                item.alpha = (baseAlpha * (1f - item.missingSec / 0.15f)).coerceAtLeast(0f)
                if (item.alpha <= 0.01f) {
                    iterator.remove()
                    continue
                }
            }

            if (item.right < 0f || item.left > w || item.bottom < 0f || item.top > h) {
                continue
            }

            val alphaInt = (item.alpha * 255f).toInt().coerceIn(0, 255)
            strokePaint.alpha = alphaInt
            textFillPaint.alpha = alphaInt
            textOutlinePaint.alpha = alphaInt

            rectF.set(item.left, item.top, item.right, item.bottom)
            canvas.drawRoundRect(rectF, cornerRadiusPx, cornerRadiusPx, strokePaint)

            val label = String.format(Locale.US, "%.1f m", item.distanceMeters)
            val labelX = item.left.coerceIn(labelPadPx, (w - textFillPaint.measureText(label) - labelPadPx).coerceAtLeast(labelPadPx))
            val labelY = (item.top - 2f * density).coerceAtLeast(textFillPaint.textSize + labelPadPx)

            canvas.drawText(label, labelX, labelY, textOutlinePaint)
            canvas.drawText(label, labelX, labelY, textFillPaint)
        }

        postInvalidateOnAnimation()
    }
}
