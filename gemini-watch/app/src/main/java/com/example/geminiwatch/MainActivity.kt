package com.example.geminiwatch

import android.content.Intent
import android.content.pm.ApplicationInfo
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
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
        applyKeyFromIntent(intent)
        setContent { MaterialTheme { WearApp(vm) { finish() } } }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        applyKeyFromIntent(intent)
    }

    // Только для debug-сборки: adb shell am start -n ... --es api_key "КЛЮЧ"
    private fun applyKeyFromIntent(i: Intent?) {
        val debuggable = (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (!debuggable) return
        i?.getStringExtra("api_key")?.takeIf { it.isNotBlank() }?.let { vm.submitKey(it) }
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

    // Если ключ появился другим путём (например, через adb), уходим с экрана ключа в чат.
    LaunchedEffect(status, route) {
        if (status == KeyStatus.PRESENT && route == ROUTE_KEY && nav.previousBackStackEntry == null) {
            nav.navigate(ROUTE_CHAT) { popUpTo(ROUTE_KEY) { inclusive = true } }
        }
    }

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
