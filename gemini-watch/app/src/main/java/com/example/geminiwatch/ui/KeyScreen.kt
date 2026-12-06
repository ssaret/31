package com.example.geminiwatch.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.ScalingLazyColumn
import androidx.wear.compose.material.Text
import com.example.geminiwatch.ChatViewModel
import com.example.geminiwatch.KeyUi
import com.example.geminiwatch.R

@Composable
fun KeyScreen(vm: ChatViewModel, canGoBack: Boolean, onBack: () -> Unit, onDone: () -> Unit) {
    val state by vm.keyUi.collectAsState()
    val round = LocalConfiguration.current.isScreenRound
    val openInput = rememberTextInput(stringResource(R.string.input_label_key)) { vm.submitKey(it) }

    LaunchedEffect(Unit) { vm.resetKeyUi() }
    LaunchedEffect(state) { if (state is KeyUi.Ok) { vm.resetKeyUi(); onDone() } }

    ScalingLazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(
            top = if (round) 32.dp else 20.dp, bottom = 32.dp, start = 10.dp, end = 10.dp
        ),
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        item {
            Text(
                stringResource(R.string.key_hint),
                fontSize = 14.sp,
                textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth()
            )
        }
        when (val s = state) {
            is KeyUi.Checking -> item { Text(stringResource(R.string.key_checking), fontSize = 14.sp) }
            is KeyUi.Failed -> item {
                Text(errorText(s.kind, s.detail), fontSize = 14.sp, color = Color(0xFFFF8A80), textAlign = TextAlign.Center)
            }
            else -> {}
        }
        item {
            ActionChip(
                stringResource(R.string.key_enter), openInput,
                highlighted = true, enabled = state !is KeyUi.Checking
            )
        }
        if (canGoBack) item { ActionChip(stringResource(R.string.btn_back), onBack) }
    }
}
