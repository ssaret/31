package com.example.geminiwatch.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.*
import com.example.geminiwatch.ChatViewModel
import com.example.geminiwatch.R
import com.example.geminiwatch.data.ROLE_USER
import com.example.geminiwatch.util.MarkdownCleaner

private val UserBg = Color(0xFF1F4E79)
private val ModelBg = Color(0xFF2A2A2A)

@Composable
fun ChatScreen(vm: ChatViewModel, onDraw: () -> Unit, onSettings: () -> Unit, onExit: () -> Unit) {
    val messages by vm.messages.collectAsState()
    val streaming by vm.streaming.collectAsState()
    val error by vm.error.collectAsState()
    val pending by vm.pendingDrawing.collectAsState()
    val reattach by vm.reattach.collectAsState()
    val settings by vm.settings.collectAsState()
    val listState = rememberScalingLazyListState()
    val round = LocalConfiguration.current.isScreenRound
    val openInput = rememberTextInput(stringResource(R.string.input_label_question)) { vm.send(it) }

    // Автопрокрутка вниз при новых сообщениях и пока идёт поток.
    LaunchedEffect(messages.size, streaming?.length, error, pending) {
        val last = listState.layoutInfo.totalItemsCount - 1
        if (last >= 0) listState.scrollToItem(last)
    }

    Scaffold(
        timeText = { TimeText() },
        positionIndicator = { PositionIndicator(scalingLazyListState = listState) }
    ) {
        ScalingLazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            autoCentering = null,
            contentPadding = PaddingValues(
                top = if (round) 36.dp else 28.dp,
                bottom = if (round) 40.dp else 24.dp,
                start = 8.dp, end = 8.dp
            ),
            verticalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            if (messages.isEmpty() && streaming == null) {
                item {
                    Text(
                        stringResource(R.string.chat_hint),
                        fontSize = 14.sp, textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth()
                    )
                }
            }
            items(count = messages.size, key = { messages[it].id }) { i ->
                val m = messages[i]
                val isUser = m.role == ROLE_USER
                Bubble(
                    isUser = isUser,
                    text = if (isUser) m.text else MarkdownCleaner.clean(m.text),
                    imagePath = m.imagePath,
                    reattachOn = if (m.imagePath != null) (m.id in reattach) else null,
                    onToggleReattach = { vm.toggleReattach(m.id) }
                )
            }
            streaming?.let { s ->
                item(key = "stream") {
                    Bubble(false, if (s.isEmpty()) "…" else MarkdownCleaner.clean(s), null, null, null)
                }
            }
            error?.let { e ->
                item(key = "error") {
                    Text(
                        errorText(e.kind, e.detail),
                        fontSize = 14.sp, color = Color(0xFFFF8A80),
                        textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth()
                    )
                }
                item(key = "retry") { ActionChip(stringResource(R.string.btn_retry), { vm.retry() }, highlighted = true) }
            }
            pending?.let { f ->
                item(key = "pending") {
                    Row(
                        Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        DrawingThumb(f.absolutePath, 64.dp)
                        Button(
                            onClick = { vm.removeDrawing() },
                            modifier = Modifier.size(ButtonDefaults.DefaultButtonSize),
                            colors = ButtonDefaults.secondaryButtonColors()
                        ) { Text(stringResource(R.string.btn_remove), fontSize = 11.sp) }
                    }
                }
                item(key = "send_drawing") {
                    ActionChip(stringResource(R.string.btn_send_drawing), { vm.sendDrawingOnly() }, highlighted = true)
                }
            }
            if (streaming != null) {
                item(key = "stop") { ActionChip(stringResource(R.string.btn_stop), { vm.stop() }) }
            } else {
                item(key = "write") { ActionChip(stringResource(R.string.btn_write), openInput, highlighted = true) }
                item(key = "draw") { ActionChip(stringResource(R.string.btn_draw), onDraw) }
            }
            item(key = "settings") { ActionChip(stringResource(R.string.btn_settings), onSettings) }
            // Если свайп заблокирован, нужен видимый способ выйти из приложения.
            if (settings.blockSwipe) {
                item(key = "exit") { ActionChip(stringResource(R.string.btn_exit), onExit) }
            }
        }
    }
}

@Composable
internal fun Bubble(
    isUser: Boolean,
    text: String,
    imagePath: String?,
    reattachOn: Boolean?,
    onToggleReattach: (() -> Unit)?
) {
    Box(Modifier.fillMaxWidth(), contentAlignment = if (isUser) Alignment.CenterEnd else Alignment.CenterStart) {
        Column(
            Modifier
                .fillMaxWidth(0.88f)
                .background(if (isUser) UserBg else ModelBg, RoundedCornerShape(16.dp))
                .padding(10.dp)
        ) {
            if (imagePath != null) {
                DrawingThumb(imagePath, 64.dp)
                Spacer(Modifier.height(4.dp))
            }
            Text(text, fontSize = 14.sp, color = Color.White)
            if (reattachOn != null && onToggleReattach != null) {
                Box(
                    Modifier.fillMaxWidth().heightIn(min = 48.dp).clickable { onToggleReattach() },
                    contentAlignment = Alignment.CenterStart
                ) {
                    Text(
                        stringResource(if (reattachOn) R.string.reattach_on else R.string.reattach_off),
                        fontSize = 12.sp, color = Color(0xFF90CAF9)
                    )
                }
            }
        }
    }
}
