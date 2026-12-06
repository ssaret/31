package com.example.geminiwatch.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.ScalingLazyColumn
import com.example.geminiwatch.ChatViewModel
import com.example.geminiwatch.R

@Composable
fun SettingsScreen(vm: ChatViewModel, onKey: () -> Unit, onBack: () -> Unit) {
    val s by vm.settings.collectAsState()
    val round = LocalConfiguration.current.isScreenRound
    var confirmClear by remember { mutableStateOf(false) }
    val editModel = rememberTextInput(stringResource(R.string.input_label_model)) { vm.setModel(it) }
    val on = stringResource(R.string.on)
    val off = stringResource(R.string.off)

    ScalingLazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(
            top = if (round) 32.dp else 20.dp, bottom = 32.dp, start = 10.dp, end = 10.dp
        ),
        verticalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        item { ActionChip(stringResource(R.string.set_model), editModel, secondary = s.model) }
        item {
            ActionChip(
                stringResource(R.string.set_brief), { vm.setBrief(!s.brief) },
                secondary = if (s.brief) on else off, highlighted = s.brief
            )
        }
        item {
            ActionChip(
                stringResource(R.string.set_physics), { vm.setPhysics(!s.physics) },
                secondary = if (s.physics) on else off, highlighted = s.physics
            )
        }
        item {
            ActionChip(
                stringResource(R.string.set_block_swipe), { vm.setBlockSwipe(!s.blockSwipe) },
                secondary = if (s.blockSwipe) on else off, highlighted = s.blockSwipe
            )
        }
        item { ActionChip(stringResource(R.string.set_key), onKey) }
        item {
            ActionChip(
                stringResource(R.string.set_clear),
                { if (confirmClear) { vm.clearHistory(); confirmClear = false } else confirmClear = true },
                secondary = if (confirmClear) stringResource(R.string.set_clear_confirm) else null,
                highlighted = confirmClear
            )
        }
        item { ActionChip(stringResource(R.string.btn_back), onBack) }
    }
}
