package com.example.geminiwatch.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.PointerInputScope
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.*
import com.example.geminiwatch.R
import com.example.geminiwatch.util.ImageEncoder
import com.example.geminiwatch.util.InkStroke

private fun PointerInputScope.norm(o: Offset) =
    Offset((o.x / size.width).coerceIn(0f, 1f), (o.y / size.height).coerceIn(0f, 1f))

@Composable
fun DrawingScreen(onDone: (List<InkStroke>) -> Unit, onCancel: () -> Unit) {
    val strokes = remember { mutableStateListOf<InkStroke>() }
    val current = remember { mutableStateListOf<Offset>() }
    var eraser by remember { mutableStateOf(false) }
    var widthIdx by remember { mutableIntStateOf(1) }
    var menu by remember { mutableStateOf(false) }
    val widths = ImageEncoder.WIDTHS

    // Экран не гаснет, пока рисуем.
    val view = LocalView.current
    DisposableEffect(Unit) {
        view.keepScreenOn = true
        onDispose { view.keepScreenOn = false }
    }

    // Аппаратная "Назад": закрыть меню; без штрихов выйти; со штрихами открыть меню (чтобы не потерять рисунок).
    BackHandler {
        when {
            menu -> menu = false
            strokes.isEmpty() -> onCancel()
            else -> menu = true
        }
    }

    fun commit() {
        if (current.isNotEmpty()) {
            strokes.add(InkStroke(current.toList(), widths[widthIdx], eraser))
            current.clear()
        }
    }

    BoxWithConstraints(Modifier.fillMaxSize().background(Color.Black)) {
        val round = LocalConfiguration.current.isScreenRound
        val minSide = minOf(maxWidth, maxHeight)
        val btn = 48.dp
        // Круг: квадрат, вписанный в круг с запасом под кнопку. Квадрат/прямоугольник: почти весь экран.
        val side: Dp = if (round) minSide * 0.62f else minOf(maxWidth - 16.dp, maxHeight - btn - 14.dp)
        val top: Dp = if (round) minSide * 0.12f else 6.dp

        Box(
            Modifier.align(Alignment.TopCenter).padding(top = top).size(side)
                .clip(RoundedCornerShape(4.dp)).background(Color.White)
        ) {
            Canvas(
                Modifier.fillMaxSize()
                    .pointerInput(widthIdx, eraser) {
                        detectDragGestures(
                            onDragStart = { o -> current.clear(); current.add(norm(o)) },
                            onDrag = { change, _ -> change.consume(); current.add(norm(change.position)) },
                            onDragEnd = { commit() },
                            onDragCancel = { commit() }
                        )
                    }
                    .pointerInput(widthIdx, eraser) {
                        detectTapGestures { o -> strokes.add(InkStroke(listOf(norm(o)), widths[widthIdx], eraser)) }
                    }
            ) {
                drawRect(Color.White)
                fun ink(points: List<Offset>, w: Float, erase: Boolean) {
                    val color = if (erase) Color.White else Color.Black
                    val wp = w * size.width
                    if (points.size == 1) {
                        drawCircle(color, wp / 2, Offset(points[0].x * size.width, points[0].y * size.height))
                    } else {
                        val path = Path()
                        points.forEachIndexed { i, p ->
                            val x = p.x * size.width
                            val y = p.y * size.height
                            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
                        }
                        drawPath(path, color, style = Stroke(width = wp, cap = StrokeCap.Round, join = StrokeJoin.Round))
                    }
                }
                strokes.forEach { ink(it.points, it.width, it.eraser) }
                if (current.isNotEmpty()) ink(current.toList(), widths[widthIdx], eraser)
            }
        }

        Button(
            onClick = { menu = true },
            modifier = Modifier.align(Alignment.BottomCenter).padding(bottom = 3.dp).size(btn),
            colors = ButtonDefaults.secondaryButtonColors()
        ) { Text(stringResource(R.string.draw_menu), fontSize = 11.sp) }

        if (menu) {
            val names = listOf(R.string.draw_width_thin, R.string.draw_width_medium, R.string.draw_width_thick)
            ScalingLazyColumn(
                modifier = Modifier.fillMaxSize().background(Color.Black),
                contentPadding = PaddingValues(top = 28.dp, bottom = 28.dp, start = 10.dp, end = 10.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                item { ActionChip(stringResource(R.string.draw_continue), { menu = false }, highlighted = true) }
                item { ActionChip(stringResource(R.string.draw_undo), { strokes.removeLastOrNull() }) }
                item { ActionChip(stringResource(R.string.draw_clear), { strokes.clear(); current.clear() }) }
                item {
                    ActionChip(
                        stringResource(R.string.draw_eraser), { eraser = !eraser },
                        secondary = stringResource(if (eraser) R.string.on else R.string.off),
                        highlighted = eraser
                    )
                }
                item {
                    ActionChip(
                        stringResource(R.string.draw_width), { widthIdx = (widthIdx + 1) % widths.size },
                        secondary = stringResource(names[widthIdx])
                    )
                }
                item { ActionChip(stringResource(R.string.draw_done), { onDone(strokes.toList()) }, highlighted = true) }
                item { ActionChip(stringResource(R.string.draw_cancel), onCancel) }
            }
        }
    }
}
