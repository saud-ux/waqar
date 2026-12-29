package com.saudux.waqar.ui.adhkar

import androidx.compose.ui.unit.sp
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.layout.widthIn
import androidx.compose.animation.AnimatedVisibility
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
import androidx.compose.foundation.shape.CircleShape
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
import com.saudux.waqar.core.AdhkarPanel
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.DhikrPresentation
import com.saudux.waqar.core.DhikrMessage
import com.saudux.waqar.core.PanelNumbers
import com.saudux.waqar.core.ShareContent
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.adaptive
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
    LaunchedEffect(router.adhkarDhikr) { router.adhkarDhikr?.let { router.adhkarDhikr = null; state.openDhikr(it) } }

    val section = state.section
    val afterPrayer = section == AdhkarSection.AFTER_PRAYER
    val prayer = state.prayer.takeIf { afterPrayer }
    // D243: a change of the panel's adhkar builds the list again, at the same dhikr (its place is kept by id).
    key(section, prayer, state.day, AdhkarPanel.now()) {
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
        // D230: a link moves the open list to its dhikr.
        LaunchedEffect(state.jump) {
            val at = items.indexOfFirst { it.id == state.received }
            if (state.jump > 0 && at >= 0 && at != pager.currentPage) pager.scrollToPage(at)
        }
        // «شارك الذكر» (D230): the words as this page shows them, and the same card as «شارك هذا الذكر» had.
        val toShare = remember(shown, stage, state.prayer) {
            shown?.let { item ->
                val count = when {
                    stage != null -> DhikrPresentation.istighfarStep(state.count(item)).target
                    state.usesOneWhenTired(item) -> item.repeatCount
                    else -> state.target(item)
                }
                DhikrMessage.words(item, section, app.library.quran, stage)?.let { words ->
                    DhikrToShare(item.id, words, count, section.title, DhikrMessage.sourceLine(item), share)
                }
            }
        }
        if (router.showsDhikrShare) {
            if (toShare == null) LaunchedEffect(Unit) { router.showsDhikrShare = false }
            else DhikrShareSheet(toShare, onDismiss = { router.showsDhikrShare = false }) { card ->
                router.showsDhikrShare = false
                // On this tab, so back comes home to the same dhikr.
                router.push(Screen.Share(ShareKind.DHIKR, card))
            }
        }

        val meanings = rememberDhikrMeanings()
        Column(Modifier.fillMaxSize().background(Horizon.page).statusBarsPadding()) {
            Column(Modifier.padding(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 10.dp), Arrangement.spacedBy(12.dp)) {
                Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
                    // A long word for it leaves room for the section beside it.
                    Text(tr("الأذكار"), Modifier.widthIn(max = 132.dp).semantics { heading() }, style = Type.largeTitle.bold(), color = Horizon.ink, maxLines = 1,
                        autoSize = TextAutoSize.StepBased(18.sp, 34.sp, 1.sp))
                    Box(Modifier.weight(1f), Alignment.CenterEnd) { SectionPicker(section, state::select) }
                    TasbihButton()
                }
                if (afterPrayer) { AfterPrayerStatus(state); AfterPrayerPicker(prayer, state::choosePrayer) }
                if (items.isNotEmpty()) ProgressRow(state, items, pager.targetPage)
                if (meanings != null && items.isNotEmpty()) MeaningSwitch()
                AnimatedVisibility(shown != null && state.received == shown.id, Modifier.align(Alignment.CenterHorizontally)) { ReceivedPill() }
            }
            when {
                afterPrayer && prayer == null -> AfterPrayerPrompt()
                items.isEmpty() -> GateCard(section)
                else -> Pages(state, items, pager, meanings.takeIf { app.prefs.adhkarMeaning.value }, Modifier.weight(1f))
            }
        }
    }
}

@Composable
private fun Pages(state: AdhkarState, items: List<AdhkarItem>, pager: PagerState, meanings: DhikrMeanings?, modifier: Modifier) {
    val scope = rememberCoroutineScope()
    // Adhkar too long for the space above the full counter; their counter is one bar (D180).
    val longItems = remember { mutableStateMapOf<String, Boolean>() }
    fun go(page: Int) { scope.launch { pager.animateScrollToPage(page, animationSpec = tween(300)) } }
    Box(modifier.fillMaxWidth()) {
        VerticalPager(pager, Modifier.fillMaxSize(), key = { items.getOrNull(it)?.id ?: AdhkarState.END }) { index ->
            val item = items.getOrNull(index)
            if (item == null) ClosingPage(state, items)
            else DhikrPage(state, item, index, remember(meanings, item.id, state.section) { meanings?.of(item.id, state.section) }) { long -> if (longItems[item.id] != long) longItems[item.id] = long }
        }
        val index = pager.targetPage
        val item = items.getOrNull(index) ?: return@Box
        CounterDock(
            state, item, bar = longItems[item.id] == true, modifier = Modifier.align(Alignment.BottomCenter),
            onPrevious = if (index > 0) ({ go(index - 1) }) else null, onNext = { go(index + 1) },
            // A short beat for the gold ring, then the next dhikr, unless the user already moved.
            onCompleted = { scope.launch { delay((PanelNumbers.of(PanelNumbers.Number.ADHKAR_NEXT_SECONDS) * 1000).toLong()); if (pager.targetPage == index) go(index + 1) } },
        )
    }
}

@Composable
private fun AfterPrayerPrompt() = Column(Modifier.verticalScroll(rememberScrollState())) {
    Column(Modifier.padding(16.dp).fillMaxWidth().horizonCard().padding(24.dp), Arrangement.spacedBy(12.dp), Alignment.CenterHorizontally) {
        Icon(Icons.Rounded.AutoAwesome, null, Modifier.size(38.dp), tint = Horizon.accent)
        Text(tr("بعد أي صلاة؟"), style = Type.title3.bold(), color = Horizon.ink)
        Text(tr("لم تتوفر مواقيت صلاة موثوقة لهذا الموقع. اختر الصلاة من الأعلى لعرض أذكارها، أو حدّد مدينتك من إعدادات المواقيت."),
            style = Type.subheadline, color = Horizon.muted, textAlign = TextAlign.Center)
    }
}

/** D230: on the dhikr a shared link opened (design 51, «عنده وقار»). */
@Composable
private fun ReceivedPill() = Text(
    tr("وصلك هذا الذكر"), Modifier.background(adaptive(0xE3ECDD, 0x22382A), CircleShape).padding(horizontal = 16.dp, vertical = 5.dp),
    style = Type.subheadline.bold(), color = Horizon.accent,
)

/** Shown only when a section has nothing that passes the gate, e.g. the Quran text is missing. */
@Composable
private fun GateCard(section: AdhkarSection) =
    Column(Modifier.padding(16.dp).fillMaxWidth().horizonCard().padding(16.dp).semantics(mergeDescendants = true) {}, Arrangement.spacedBy(12.dp)) {
        Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
            Icon(section.symbol, null, Modifier.size(22.dp), tint = Horizon.ink)
            Text(section.title, Modifier.weight(1f), style = Type.title3.bold(), color = Horizon.ink)
            StatusBadge(tr("غير متاحة"))
        }
        Text(tr("تعذّر عرض أذكار هذا القسم الآن. الأذكار التي فيها آيات تُعرض من نص المصحف الرسمي، فإن لم يكن متاحًا لا تُعرض."),
            style = Type.subheadline, color = Horizon.muted)
    }
