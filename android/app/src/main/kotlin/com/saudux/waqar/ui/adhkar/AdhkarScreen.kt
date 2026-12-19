package com.saudux.waqar.ui.adhkar

import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.VerticalPager
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.AdhkarItem
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.DhikrPresentation
import com.saudux.waqar.core.ShareContent
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.StatusBadge
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.horizonCard
import com.saudux.waqar.waqar
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * «وضع التركيز» (D22) with the large counter (D54): the section is picked from a menu, the progress is a
 * segmented bar, one dhikr fills the page, and the counting circle sits at the bottom, under the thumb.
 * With the phone's animations off, Compose jumps to the end of each one by itself.
 */
@Composable
fun AdhkarScreen() {
    val app = LocalContext.current.waqar
    val router = LocalRouter.current
    val state = rememberSaveable(saver = AdhkarState.saver(app)) { AdhkarState(app) }
    LaunchedEffect(Unit) { state.refresh(opened = true) }
    LaunchedEffect(app.session.clock) { state.refresh() }
    LaunchedEffect(router.adhkarSection) { router.adhkarSection?.let { router.adhkarSection = null; state.open(it) } }

    val section = state.section
    val afterPrayer = section == AdhkarSection.AFTER_PRAYER
    val prayer = state.prayer.takeIf { afterPrayer }
    key(section, prayer, state.day) {
        val items = remember { state.items() }
        // One page for each dhikr, then the closing page. The target page is the one the user is going to.
        val pager = remember { PagerState(state.startPage(items)) { items.size + 1 } }
        val shown = items.getOrNull(pager.targetPage)
        LaunchedEffect(Unit) { if (items.isNotEmpty()) snapshotFlow { pager.targetPage }.collect { state.reached(section, items.getOrNull(it)) } }

        // What «شارك هذا الذكر» shares (D112, D133); a staged dhikr shares only the words on screen (D134).
        val stage = if (shown?.id == AdhkarState.ISTIGHFAR) DhikrPresentation.istighfarStep(state.count(shown)).text else null
        val share = remember(shown, stage) {
            if (shown == null) null
            else if (stage != null) ShareContent.stepItem(shown.id, stage)
            else app.library.quran?.let { ShareContent.item(shown, section, it) }
        }
        LaunchedEffect(share) { router.adhkarShareItem = share }

        Column(Modifier.fillMaxSize().background(Horizon.page).statusBarsPadding()) {
            Column(Modifier.padding(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 10.dp), Arrangement.spacedBy(12.dp)) {
                Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
                    Text("الأذكار", Modifier.semantics { heading() }, style = Type.largeTitle.bold(), color = Horizon.ink, maxLines = 1)
                    Box(Modifier.weight(1f), Alignment.CenterEnd) { SectionPicker(section, state::select) }
                }
                if (afterPrayer) { AfterPrayerStatus(state); AfterPrayerPicker(prayer, state::choosePrayer) }
                if (items.isNotEmpty()) ProgressRow(state, items, pager.targetPage)
            }
            when {
                afterPrayer && prayer == null -> AfterPrayerPrompt()
                items.isEmpty() -> GateCard(section)
                else -> Pages(state, items, pager, Modifier.weight(1f))
            }
        }
    }
}

@Composable
private fun Pages(state: AdhkarState, items: List<AdhkarItem>, pager: PagerState, modifier: Modifier) {
    val scope = rememberCoroutineScope()
    // Adhkar too long for the space above the full counter; their counter is one bar (D180).
    val longItems = remember { mutableStateMapOf<String, Boolean>() }
    fun go(page: Int) { scope.launch { pager.animateScrollToPage(page, animationSpec = tween(300)) } }
    Box(modifier.fillMaxWidth()) {
        VerticalPager(pager, Modifier.fillMaxSize(), key = { items.getOrNull(it)?.id ?: AdhkarState.END }) { index ->
            val item = items.getOrNull(index)
            if (item == null) ClosingPage(state, items)
            else DhikrPage(state, item, index) { long -> if (longItems[item.id] != long) longItems[item.id] = long }
        }
        val index = pager.targetPage
        val item = items.getOrNull(index) ?: return@Box
        CounterDock(
            state, item, bar = longItems[item.id] == true, modifier = Modifier.align(Alignment.BottomCenter),
            onPrevious = if (index > 0) ({ go(index - 1) }) else null, onNext = { go(index + 1) },
            // A short beat for the gold ring, then the next dhikr, unless the user already moved.
            onCompleted = { scope.launch { delay(650); if (pager.targetPage == index) go(index + 1) } },
        )
    }
}

@Composable
private fun AfterPrayerPrompt() = Column(Modifier.verticalScroll(rememberScrollState())) {
    Column(Modifier.padding(16.dp).fillMaxWidth().horizonCard().padding(24.dp), Arrangement.spacedBy(12.dp), Alignment.CenterHorizontally) {
        Icon(Icons.Rounded.AutoAwesome, null, Modifier.size(38.dp), tint = Horizon.accent)
        Text("بعد أي صلاة؟", style = Type.title3.bold(), color = Horizon.ink)
        Text("لم تتوفر مواقيت صلاة موثوقة لهذا الموقع. اختر الصلاة من الأعلى لعرض أذكارها، أو حدّد مدينتك من إعدادات المواقيت.",
            style = Type.subheadline, color = Horizon.muted, textAlign = TextAlign.Center)
    }
}

/** Shown only when a section has nothing that passes the gate, e.g. the Quran text is missing. */
@Composable
private fun GateCard(section: AdhkarSection) =
    Column(Modifier.padding(16.dp).fillMaxWidth().horizonCard().padding(16.dp).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(12.dp)) {
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Icon(section.symbol, null, Modifier.size(22.dp), tint = Horizon.ink)
            Text(section.title, Modifier.weight(1f), style = Type.title3.bold(), color = Horizon.ink)
            StatusBadge("غير متاحة")
        }
        Text("تعذّر عرض أذكار هذا القسم الآن. الأذكار التي فيها آيات تُعرض من نص المصحف الرسمي، فإن لم يكن متاحًا لا تُعرض.",
            style = Type.subheadline, color = Horizon.muted)
    }
