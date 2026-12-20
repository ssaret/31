package com.parallax.layer

object LayerBridge {
    external fun nativeSetViewport(width: Int, height: Int, density: Float)
    external fun nativeIsReady(): Boolean
    external fun nativeCopyBounds(
        outIds: IntArray,
        outRects: FloatArray,
        outDistances: FloatArray,
        maxItems: Int
    ): Int
}
