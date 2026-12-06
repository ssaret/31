package com.example.geminiwatch

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.navigation.SwipeDismissableNavHost
import androidx.wear.compose.navigation.composable
import androidx.wear.compose.navigation.rememberSwipeDismissableNavController
import com.example.geminiwatch.ui.ChatScreen
import com.example.geminiwatch.ui.DrawingScreen
import com.example.geminiwatch.ui.KeyScreen
import com.example.geminiwatch.ui.SettingsScreen

private const val ROUTE_KEY = "key"
private const val ROUTE_CHAT = "chat"
private const val ROUTE_DRAW = "draw"
private const val ROUTE_SETTINGS = "settings"

class MainActivity : ComponentActivity() {
    private val vm: ChatViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { MaterialTheme { WearApp(vm) { finish() } } }
    }
}

@Composable
fun WearApp(vm: ChatViewModel, onExit: () -> Unit) {
    val status by vm.keyStatus.collectAsState()
    if (status == KeyStatus.LOADING) {
        Box(Modifier.fillMaxSize().background(Color.Black))
    } else {
        AppNav(vm, status, onExit)
    }
}

@Composable
private fun AppNav(vm: ChatViewModel, status: KeyStatus, onExit: () -> Unit) {
    val nav = rememberSwipeDismissableNavController()
    val settings by vm.settings.collectAsState()
    val entry by nav.currentBackStackEntryAsState()
    val route = entry?.destination?.route
    val start = remember { if (status == KeyStatus.PRESENT) ROUTE_CHAT else ROUTE_KEY }

    // На холсте свайп выключен всегда, на остальных экранах: по настройке.
    val swipeOk = route != ROUTE_DRAW && !settings.blockSwipe

    SwipeDismissableNavHost(
        navController = nav,
        startDestination = start,
        userSwipeEnabled = swipeOk
    ) {
        composable(ROUTE_KEY) {
            val canGoBack = nav.previousBackStackEntry != null
            KeyScreen(
                vm = vm,
                canGoBack = canGoBack,
                onBack = { nav.popBackStack() },
                onDone = {
                    if (canGoBack) nav.popBackStack()
                    else nav.navigate(ROUTE_CHAT) { popUpTo(ROUTE_KEY) { inclusive = true } }
                }
            )
        }
        composable(ROUTE_CHAT) {
            ChatScreen(
                vm = vm,
                onDraw = { nav.navigate(ROUTE_DRAW) },
                onSettings = { nav.navigate(ROUTE_SETTINGS) },
                onExit = onExit
            )
        }
        composable(ROUTE_DRAW) {
            DrawingScreen(
                onDone = { strokes -> vm.setDrawing(strokes); nav.popBackStack() },
                onCancel = { nav.popBackStack() }
            )
        }
        composable(ROUTE_SETTINGS) {
            SettingsScreen(vm = vm, onKey = { nav.navigate(ROUTE_KEY) }, onBack = { nav.popBackStack() })
        }
    }
}
