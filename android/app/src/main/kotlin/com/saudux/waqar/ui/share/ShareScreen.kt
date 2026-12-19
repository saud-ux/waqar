package com.saudux.waqar.ui.share

import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import com.saudux.waqar.core.ShareItem
import com.saudux.waqar.core.ShareKind

@Composable
fun ShareScreen(kind: ShareKind, pinned: ShareItem?) = Text("بطاقات للمشاركة")
