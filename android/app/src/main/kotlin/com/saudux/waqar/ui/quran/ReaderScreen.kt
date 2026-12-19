package com.saudux.waqar.ui.quran

import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import com.saudux.waqar.core.VerseKey

@Composable
fun ReaderScreen(page: Int, focus: VerseKey?, isTabHome: Boolean) = Text("المصحف")
