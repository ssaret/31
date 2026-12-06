package com.example.geminiwatch.ui

import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.ui.tooling.preview.WearPreviewDevices
import androidx.wear.compose.ui.tooling.preview.WearPreviewFontScales

@WearPreviewDevices
@WearPreviewFontScales
@Composable
private fun DrawingPreview() {
    MaterialTheme { DrawingScreen(onDone = {}, onCancel = {}) }
}

@WearPreviewDevices
@WearPreviewFontScales
@Composable
private fun BubblesPreview() {
    MaterialTheme {
        Column {
            Bubble(true, "Тело массой 2 кг на плоскости 30°, найти ускорение", null, null, null)
            Bubble(false, "a = g * sin30 ≈ 4,9 м/с²", null, null, null)
        }
    }
}
