package com.saudux.waqar.ui.umrah

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Undo
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Replay
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.HapticFeedbackConstantsCompat
import androidx.core.view.ViewCompat
import com.saudux.waqar.core.UmrahProgress
import com.saudux.waqar.core.UmrahStep
import com.saudux.waqar.ui.ConfirmDialog
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.ramadan.LightStatusBar
import com.saudux.waqar.ui.rememberAssetImage
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar

/** The night palette of this screen; it does not follow the appearance. */
private object Night {
    val page = hex(0x14201A)
    val surface = hex(0x1E2E25)
    val line = hex(0x2F4337)
    val text = hex(0xF7F5EC)
    val sub = hex(0xC9D6CB)
    val gold = hex(0xD9B56E)
    val onGold = hex(0x1A1407)
}

/**
 * «عمرتي» (D61): the five steps as a strip and one large button that counts the rounds of the tawaf and
 * the sa'i. Only the user's taps count, never location or motion. Every tap is saved, and the screen
 * stays on while this page is open.
 */
@Composable
fun UmrahScreen() {
    val saved = LocalContext.current.waqar.prefs.umrah
    val progress = UmrahProgress.parse(saved.value) ?: UmrahProgress()
    var confirmReset by remember { mutableStateOf(false) }
    val view = LocalView.current
    DisposableEffect(view) {
        view.keepScreenOn = true
        onDispose { view.keepScreenOn = false }
    }
    LightStatusBar()
    Column(Modifier.fillMaxSize().background(Night.page)) {
        WaqarTopBar("عمرتي", tint = Night.text) {
            IconButton({ confirmReset = true }) { Icon(Icons.Rounded.Replay, "بدء من جديد", tint = Night.gold) }
        }
        Column(Modifier.fillMaxSize().padding(start = 20.dp, end = 20.dp, top = 8.dp, bottom = 16.dp), Arrangement.spacedBy(16.dp)) {
            Text(stepLine(progress), style = Type.subheadline, color = Night.sub)
            StepStrip(progress) { saved.value = progress.jump(it).stored() }
            if (progress.step.isCounted && !progress.finished) RoundBar(progress.completedRounds ?: 0)
            BigButton(progress, Modifier.weight(1f)) {
                val next = progress.advance()
                val completed = !progress.isComplete && next.isComplete
                ViewCompat.performHapticFeedback(view, if (completed) HapticFeedbackConstantsCompat.CONFIRM else HapticFeedbackConstantsCompat.LONG_PRESS)
                saved.value = next.stored()
            }
            Footer(progress.canUndo) { saved.value = progress.undo().stored() }
        }
    }
    if (confirmReset) ConfirmDialog(
        "بدء عمرة جديدة؟", "ابدأ من جديد", "يُمسح عدّ الأشواط والخطوات الحالية.", destructive = true, onDismiss = { confirmReset = false },
    ) { saved.value = UmrahProgress().stored() }
}

private val UmrahStep.isCounted get() = this == UmrahStep.TAWAF || this == UmrahStep.SAI
private val UmrahProgress.isComplete get() = roundsComplete || finished

// Steps

@Composable
private fun StepStrip(progress: UmrahProgress, onTap: (UmrahStep) -> Unit) = Row(
    Modifier.fillMaxWidth().drawBehind {
        val inset = 36.dp.toPx()
        drawRect(Night.line, Offset(inset, 17.dp.toPx()), Size(size.width - 2 * inset, 2.dp.toPx()))
    },
) {
    for (step in UmrahStep.entries) {
        val done = progress.isDone(step)
        val current = !progress.finished && step == progress.step
        val state = if (done) "تمّت" else if (current) "الخطوة الحالية" else "لم تبدأ"
        Column(
            Modifier.weight(1f).clickable(role = Role.Button) { onTap(step) }.clearAndSetSemantics { contentDescription = "${step.fullName}، $state" }
                .heightIn(min = 64.dp),
            Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally,
        ) {
            Box(
                // The page-coloured ring keeps the line clear of the circle.
                Modifier.size(36.dp).drawBehind { drawCircle(Night.page, 22.dp.toPx()) }
                    .background(if (done) Night.gold else if (current) Night.text else Night.surface, CircleShape),
                Alignment.Center,
            ) {
                if (done) Icon(Icons.Rounded.Check, null, Modifier.size(20.dp), tint = Night.onGold)
                else Text("${step.ordinal + 1}", style = Type.callout.semibold(), color = if (current) Night.page else Night.sub)
            }
            Text(step.shortName, Modifier.fillMaxWidth(), style = if (current) Type.caption.bold() else Type.caption, color = if (done || current) Night.text else Night.sub,
                textAlign = TextAlign.Center, maxLines = 1, autoSize = TextAutoSize.StepBased(8.sp, 12.sp, 0.5.sp))
        }
    }
}

/** One segment a round: gold when confirmed, light for the round being walked. */
@Composable
private fun RoundBar(done: Int) = Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(6.dp)) {
    repeat(UmrahProgress.ROUNDS) { index ->
        Spacer(Modifier.weight(1f).height(8.dp).background(if (index < done) Night.gold else if (index == done) Night.text else Night.line, CircleShape))
    }
}

// The large button

@Composable
private fun BigButton(progress: UmrahProgress, modifier: Modifier, onTap: () -> Unit) {
    val shape = RoundedCornerShape(36.dp)
    Column(
        modifier.fillMaxWidth().clip(shape).background(Night.surface).border(2.dp, Night.line, shape)
            .clickable(onClickLabel = hint(progress), role = Role.Button, onClick = onTap)
            .clearAndSetSemantics { contentDescription = spokenButton(progress) }.padding(16.dp),
        Arrangement.spacedBy(6.dp, Alignment.CenterVertically), Alignment.CenterHorizontally,
    ) {
        val round = progress.currentRound
        if (round != null) {
            Text("أنت في الشوط", style = Type.title3, color = Night.sub)
            Text("$round", Modifier.weight(1f, fill = false), style = Type.time(200), color = Night.gold, maxLines = 1,
                autoSize = TextAutoSize.StepBased(60.sp, 200.sp, 4.sp))
            Text("من ${UmrahProgress.ROUNDS}", style = Type.title3, color = Night.sub)
            Text(headline(progress), Modifier.padding(top = 6.dp), style = Type.title2.bold(), color = Night.text)
        } else StepWords(progress)
        Text(hint(progress), Modifier.padding(top = 14.dp).background(Night.line, RoundedCornerShape(16.dp)).padding(horizontal = 22.dp, vertical = 12.dp),
            style = Type.body.semibold(), color = Night.text, textAlign = TextAlign.Center)
    }
}

@Composable
private fun ColumnScope.StepWords(progress: UmrahProgress) {
    // D152: the owner's picture of the Kaaba and Maqam Ibrahim, on the two-rak'ah step only.
    if (progress.step == UmrahStep.PRAYER && !progress.finished) Image(
        rememberAssetImage("UmrahMaqamIbrahim.imageset/umrah_maqam_ibrahim.jpg"), null,
        Modifier.weight(1f).fillMaxWidth().padding(bottom = 8.dp).clip(RoundedCornerShape(24.dp)), contentScale = ContentScale.Crop,
    )
    if (progress.isComplete) Icon(Icons.Rounded.Check, null, Modifier.size(110.dp), tint = Night.gold)
    else Text("الخطوة ${progress.step.ordinal + 1}", style = Type.title3, color = Night.sub)
    Text(headline(progress), style = Type.largeTitle.bold(), color = Night.text, textAlign = TextAlign.Center, maxLines = 2,
        autoSize = TextAutoSize.StepBased(20.sp, 34.sp, 1.sp))
    Text(detail(progress), style = Type.body, color = Night.sub, textAlign = TextAlign.Center)
}

@Composable
private fun Footer(canUndo: Boolean, onUndo: () -> Unit) = Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp), Alignment.CenterVertically) {
    Row(
        Modifier.alpha(if (canUndo) 1f else 0.5f).clip(RoundedCornerShape(16.dp)).background(Night.surface)
            .clickable(canUndo, role = Role.Button, onClick = onUndo).heightIn(min = 52.dp).padding(horizontal = 18.dp),
        Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
    ) {
        Icon(Icons.AutoMirrored.Rounded.Undo, null, Modifier.size(20.dp), tint = Night.text)
        Text("تراجع", style = Type.callout.semibold(), color = Night.text)
    }
    Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp), Alignment.End) {
        Text("الشاشة تبقى مضاءة", style = Type.footnote, color = Night.sub)
        Text("العدّ محفوظ على جهازك", style = Type.footnote, color = Night.sub)
    }
}

// Words

private fun stepLine(progress: UmrahProgress) =
    if (progress.finished) "اكتملت الخطوات الخمس" else "الخطوة ${progress.step.ordinal + 1} من 5 · ${progress.step.fullName}"

private fun headline(progress: UmrahProgress): String = when {
    progress.finished -> "تمّت العمرة"
    progress.step == UmrahStep.TAWAF -> if (progress.roundsComplete) "اكتمل الطواف" else "حول الكعبة"
    progress.step == UmrahStep.SAI -> if (progress.roundsComplete) "اكتمل السعي" else if (progress.saiHeadsToMarwa) "إلى المروة" else "إلى الصفا"
    else -> progress.step.fullName
}

private fun detail(progress: UmrahProgress): String = if (progress.finished) "تقبّل الله منك" else when (progress.step) {
    UmrahStep.IHRAM -> "من الميقات"
    UmrahStep.TAWAF -> "7 أشواط"
    UmrahStep.PRAYER -> "أو في أي مكان من المسجد"
    UmrahStep.SAI -> "انتهيت عند المروة"
    UmrahStep.TRIM -> "وبه تتم العمرة"
}

private fun hint(progress: UmrahProgress): String = when {
    progress.finished -> "عمرة جديدة"
    progress.roundsComplete -> "اضغط للخطوة التالية"
    progress.step == UmrahStep.TAWAF -> "اضغط عند إتمام الشوط"
    progress.step == UmrahStep.SAI -> if (progress.saiHeadsToMarwa) "اضغط عند وصول المروة" else "اضغط عند وصول الصفا"
    else -> "اضغط عند الإتمام"
}

private fun spokenButton(progress: UmrahProgress): String = progress.currentRound?.let { round ->
    "${progress.step.fullName}، الشوط $round من 7، ${headline(progress)}"
} ?: "${headline(progress)}، ${detail(progress)}"
