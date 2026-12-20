package com.parallax.layer

import android.view.ViewGroup
import android.view.ViewTreeObserver

object LayerPresenter {

    fun attachToRenderSibling(renderSurfaceContainer: ViewGroup) {
        val context = renderSurfaceContainer.context
        if (renderSurfaceContainer.findViewWithTag<LayerOverlayView>("parallax_layer_view") != null) {
            return
        }

        val overlayView = LayerOverlayView(context).apply {
            tag = "parallax_layer_view"
            isClickable = false
            isFocusable = false
            setWillNotDraw(false)
        }

        val params = ViewGroup.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            ViewGroup.LayoutParams.MATCH_PARENT
        )
        renderSurfaceContainer.addView(overlayView, params)

        renderSurfaceContainer.viewTreeObserver.addOnGlobalLayoutListener(
            object : ViewTreeObserver.OnGlobalLayoutListener {
                override fun onGlobalLayout() {
                    val w = renderSurfaceContainer.width
                    val h = renderSurfaceContainer.height
                    if (w > 0 && h > 0) {
                        overlayView.layoutParams.width = w
                        overlayView.layoutParams.height = h
                        overlayView.requestLayout()
                    }
                }
            }
        )
    }
}
