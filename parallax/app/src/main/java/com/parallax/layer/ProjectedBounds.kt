package com.parallax.layer

data class ProjectedBounds(
    val id: Int,
    var left: Float,
    var top: Float,
    var right: Float,
    var bottom: Float,
    var distanceMeters: Float,
    var alpha: Float,
    var missingSec: Float
)
