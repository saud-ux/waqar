package com.saudux.waqar

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.Book
import androidx.compose.material.icons.outlined.Explore
import androidx.compose.material.icons.outlined.GridView
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import com.saudux.waqar.ui.WaqarTheme

/** The five tabs, in the iPhone order (D23). */
enum class WaqarTab(val title: String, val icon: ImageVector) {
    HOME("الرئيسية", Icons.Outlined.Home),
    QURAN("القرآن", Icons.Outlined.Book),
    ADHKAR("الأذكار", Icons.Outlined.AutoAwesome),
    QIBLA("القبلة", Icons.Outlined.Explore),
    MORE("المزيد", Icons.Outlined.GridView),
}

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent { WaqarTheme { WaqarRoot() } }
    }
}

@Composable
fun WaqarRoot() {
    var tab by rememberSaveable { mutableStateOf(WaqarTab.HOME) }
    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        bottomBar = {
            NavigationBar {
                WaqarTab.entries.forEach { item ->
                    NavigationBarItem(
                        selected = item == tab,
                        onClick = { tab = item },
                        icon = { Icon(item.icon, contentDescription = null) },
                        label = { Text(item.title) },
                    )
                }
            }
        },
    ) { inner ->
        // «تلاشي هادئ»: 300 ms (D205).
        Crossfade(tab, Modifier.padding(inner), tween(300, easing = LinearOutSlowInEasing), label = "tab") { shown ->
            Box(Modifier.fillMaxSize(), Alignment.Center) {
                Text(shown.title, style = MaterialTheme.typography.headlineMedium)
            }
        }
    }
}
