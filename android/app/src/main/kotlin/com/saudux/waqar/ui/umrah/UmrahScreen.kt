package com.saudux.waqar.ui.umrah

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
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
import androidx.compose.runtime.LaunchedEffect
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.CountMode
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.UmrahProgress
import com.saudux.waqar.core.UmrahRun
import com.saudux.waqar.core.UmrahStep
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.ui.ConfirmDialog
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.ramadan.LightStatusBar
import com.saudux.waqar.ui.rememberAssetImage
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.ui.umrah.UmrahLive.detail
import com.saudux.waqar.ui.umrah.UmrahLive.title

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
 * «عمرتي» (D61, D228): the five steps as a strip and one large card. «ابدأ العمرة» starts the tawaf;
 * the phone then counts each round by itself when it is certain and asks «أنهيت الشوط؟» when it is not.
 * The seven boxes show the counted rounds, the asked ones and the round being walked. «أعدّ بنفسي» keeps
 * D61's counting by tap. The screen stays on while open; with the phone locked the notification carries on.
 */
@Composable
fun UmrahScreen() {
    val context = LocalContext.current
    UmrahLive.version.intValue // read, so every change draws again
    val run = UmrahLive.run(context)
    val progress = run.progress
    var confirmReset by remember { mutableStateOf(false) }
    var sheet by remember { mutableStateOf(false) }
    var startMode by remember(progress.mode) { mutableStateOf(progress.mode) }
    val act: (UmrahRun.() -> Unit) -> Unit = { UmrahLive.act(context, it) }
    val ask = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) {
        val allowed = UmrahService.hasLocation(context)
        UmrahLive.noLocation = !allowed
        act { start(if (allowed) startMode else CountMode.MANUAL) }
    }
    val view = LocalView.current
    DisposableEffect(view) {
        view.keepScreenOn = true
        onDispose { view.keepScreenOn = false }
    }
    // A run saved before the app was closed carries on reading the phone.
    LaunchedEffect(Unit) { UmrahService.follow(context, run) }
    LightStatusBar()
    Column(Modifier.fillMaxSize().background(Night.page)) {
        WaqarTopBar(tr("عمرتي"), tint = Night.text) {
            IconButton({ confirmReset = true }) { Icon(Icons.Rounded.Replay, tr("بدء من جديد"), tint = Night.gold) }
        }
        Column(Modifier.fillMaxSize().padding(start = 20.dp, end = 20.dp, top = 4.dp, bottom = 14.dp), Arrangement.spacedBy(12.dp)) {
            Text(stepLine(progress), style = Type.subheadline, color = Night.sub)
            StepStrip(progress) { step -> act { jump(step) } }
            val counting = progress.isCounting && !sheet
            if (counting) SevenBoxes(run)
            val card = Modifier.weight(1f)
            when {
                sheet -> SheetCard(card, progress.mode, { mode -> act { choose(mode) } }) { sheet = false }
                progress.step == UmrahStep.IHRAM && !progress.finished -> StartCard(card, startMode, { startMode = it }) {
                    if (startMode == CountMode.MANUAL) act { start(CountMode.MANUAL) } else ask.launch(UmrahService.permissions)
                }
                progress.finished -> BigCard(card, onClick = { act { newUmrah() } }, label = tr("تمّت العمرة، عمرة جديدة")) {
                    Icon(Icons.Rounded.Check, null, Modifier.size(92.dp), tint = Night.gold)
                    Text(tr("تمّت العمرة"), style = Type.title.bold(), color = Night.text)
                    Pill(tr("عمرة جديدة"))
                }
                progress.isCounting -> CountCard(card, run, act)
                progress.step == UmrahStep.PRAYER && progress.toSafa -> SafaCard(card, act)
                progress.step == UmrahStep.PRAYER -> PrayerCard(card) { act { walkToSafa() } }
                else -> BigCard(card, onClick = { act { trim() } }, label = tr("الحلق أو التقصير، وبه تتم العمرة")) {
                    Text(tr("الخطوة {}", 5), style = Type.title3, color = Night.sub)
                    Text(tr("الحلق أو التقصير"), style = Type.title.bold(), color = Night.text, textAlign = TextAlign.Center)
                    Text(tr("وبه تتم العمرة"), style = Type.title3, color = Night.sub)
                    Pill(tr("اضغط عند الإتمام"))
                }
            }
            if (counting) Footer(run, act) { sheet = true }
        }
    }
    if (confirmReset) ConfirmDialog(
        tr("بدء عمرة جديدة؟"), tr("ابدأ من جديد"), tr("يُمسح عدّ الأشواط والخطوات الحالية."), destructive = true, onDismiss = { confirmReset = false },
    ) { act { newUmrah() } }
}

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
        val state = if (done) tr("تمّت") else if (current) tr("الخطوة الحالية") else tr("لم تبدأ")
        Column(
            Modifier.weight(1f).clickable(role = Role.Button) { onTap(step) }.clearAndSetSemantics { contentDescription = tr("{}، {}", step.fullName, state) }
                .heightIn(min = 58.dp),
            Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally,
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

/**
 * Option «أ», the seven boxes: gold for a counted round, a gold ring for one waiting for its answer, and
 * the round being walked filling up from the start side as the phone sees it go.
 */
@Composable
private fun SevenBoxes(run: UmrahRun) {
    UmrahLive.version.intValue // the run is the same object after a change: read, so this draws again
    val c = run.counter
    val done = c?.count ?: (run.progress.completedRounds ?: 0)
    val pending = c?.pending ?: 0
    val part = if (run.automatic) (c?.progress ?: 0.0).toFloat() else 0f
    Row(Modifier.fillMaxWidth().clearAndSetSemantics { contentDescription = tr("{} من 7", done) }, Arrangement.spacedBy(6.dp)) {
        repeat(UmrahProgress.ROUNDS) { i ->
            val box = Modifier.weight(1f).height(8.dp).clip(CircleShape)
            when {
                i < done -> Spacer(box.background(Night.gold))
                i < done + pending -> Spacer(box.background(Night.line).border(2.dp, Night.gold, CircleShape))
                i == done && done < UmrahProgress.ROUNDS -> Box(box.background(Night.line)) {
                    Spacer(Modifier.fillMaxHeight().fillMaxWidth(part.coerceIn(.04f, 1f)).background(Night.text, CircleShape))
                }
                else -> Spacer(box.background(Night.line))
            }
        }
    }
}

// The large card

private val cardShape get() = corners(36.dp)

@Composable
private fun BigCard(
    modifier: Modifier, gold: Boolean = false, onClick: (() -> Unit)? = null, label: String? = null,
    content: @Composable ColumnScope.() -> Unit,
) = Column(
    modifier.fillMaxWidth().clip(cardShape).background(Night.surface).border(2.dp, if (gold) Night.gold else Night.line, cardShape)
        .then(if (onClick != null) Modifier.clickable(role = Role.Button, onClick = onClick) else Modifier)
        .then(if (label != null) Modifier.clearAndSetSemantics { contentDescription = label } else Modifier)
        .padding(horizontal = 16.dp, vertical = 12.dp),
    Arrangement.spacedBy(4.dp, Alignment.CenterVertically), Alignment.CenterHorizontally, content,
)

@Composable
private fun Pill(text: String, dot: Boolean = false, pulse: Boolean = false) = Row(
    Modifier.padding(top = 10.dp).background(Night.line, corners(15.dp)).heightIn(min = 42.dp).padding(horizontal = 16.dp, vertical = 8.dp),
    Arrangement.spacedBy(8.dp), Alignment.CenterVertically,
) {
    if (dot) {
        val fade = if (pulse) rememberInfiniteTransition().animateFloat(1f, .2f, infiniteRepeatable(tween(1000), RepeatMode.Reverse)).value else 1f
        Spacer(Modifier.size(8.dp).alpha(fade).background(Night.gold, CircleShape))
    }
    Text(text, style = Type.subheadline.bold(), color = Night.text, textAlign = TextAlign.Center)
}

@Composable
private fun GoButton(text: String, modifier: Modifier = Modifier, onClick: () -> Unit) = Box(
    modifier.fillMaxWidth().heightIn(min = 66.dp).clip(corners(22.dp)).background(Night.gold).clickable(role = Role.Button, onClick = onClick),
    Alignment.Center,
) { Text(text, style = Type.title3.bold().copy(fontSize = 21.sp), color = Night.onGold) }

@Composable
private fun Answers(yes: String, onYes: () -> Unit, onNo: () -> Unit) = Row(Modifier.fillMaxWidth().padding(top = 16.dp), Arrangement.spacedBy(10.dp)) {
    Answer(yes, Night.gold, Night.onGold, 1.5f, onYes)
    Answer(tr("لا"), Night.line, Night.text, 1f, onNo)
}

@Composable
private fun RowScope.Answer(text: String, background: Color, ink: Color, weight: Float, onClick: () -> Unit) = Box(
    Modifier.weight(weight).heightIn(min = 60.dp).clip(corners(19.dp)).background(background).clickable(role = Role.Button, onClick = onClick),
    Alignment.Center,
) { Text(text, style = Type.title3.bold().copy(fontSize = 19.sp), color = ink, maxLines = 1) }

/** «طريقة العدّ»: the three ways, as radio rows. */
@Composable
private fun Modes(selected: CountMode, onPick: (CountMode) -> Unit) = Column(Modifier.fillMaxWidth().selectableGroup().padding(bottom = 12.dp), Arrangement.spacedBy(8.dp)) {
    for (mode in CountMode.entries) {
        val on = mode == selected
        val shape = corners(18.dp)
        Row(
            Modifier.fillMaxWidth().heightIn(min = 58.dp).clip(shape).background(Night.page).then(if (on) Modifier.border(2.dp, Night.gold, shape) else Modifier)
                .selectable(on, role = Role.RadioButton) { onPick(mode) }.padding(horizontal = 14.dp, vertical = 7.dp),
            Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
        ) {
            Box(Modifier.size(22.dp).border(if (on) 7.dp else 2.dp, if (on) Night.gold else Night.sub, CircleShape))
            Column(Modifier.weight(1f)) {
                Text(mode.title, style = Type.subheadline.bold().copy(fontSize = 15.5.sp), color = Night.text)
                Text(mode.detail, style = Type.footnote, color = Night.sub)
            }
        }
    }
}

@Composable
private fun StartCard(modifier: Modifier, mode: CountMode, onPick: (CountMode) -> Unit, onStart: () -> Unit) = BigCard(modifier) {
    Modes(mode, onPick)
    GoButton(tr("ابدأ العمرة"), onClick = onStart)
    Text(tr("اضغطه قبل أن تصل إلى الحجر الأسود"), Modifier.padding(top = 8.dp), style = Type.subheadline, color = Night.sub, textAlign = TextAlign.Center)
}

@Composable
private fun SheetCard(modifier: Modifier, mode: CountMode, onPick: (CountMode) -> Unit, onDone: () -> Unit) = BigCard(modifier) {
    Text(tr("طريقة العدّ"), Modifier.padding(bottom = 12.dp), style = Type.title2.bold(), color = Night.text)
    Modes(mode, onPick)
    GoButton(tr("تم"), onClick = onDone)
}

@Composable
private fun CountCard(modifier: Modifier, run: UmrahRun, act: (UmrahRun.() -> Unit) -> Unit) {
    UmrahLive.version.intValue // the run is the same object after a change: read, so this draws again
    val c = run.counter
    when {
        c?.done == true || run.progress.roundsComplete -> BigCard(modifier, label = tr("{}، 7 أشواط", run.doneText())) {
            Icon(Icons.Rounded.Check, null, Modifier.size(92.dp), tint = Night.gold)
            Text(run.doneText(), style = Type.title.bold(), color = Night.text)
            Text(tr("7 أشواط"), style = Type.title3, color = Night.sub)
        }
        run.asking -> BigCard(modifier.semantics { liveRegion = LiveRegionMode.Assertive }, gold = true) {
            Text(run.questionHeader(), style = Type.title3, color = Night.sub)
            Text(run.question(), Modifier.padding(vertical = 8.dp), style = Type.title.bold().copy(fontSize = 33.sp), color = Night.text, textAlign = TextAlign.Center)
            Text(run.questionDetail(), style = Type.title3, color = Night.sub, textAlign = TextAlign.Center)
            Answers(tr("نعم، أنهيته"), { act { yes() } }, { act { no() } })
        }
        run.lateStart -> BigCard(modifier.semantics { liveRegion = LiveRegionMode.Assertive }, gold = true) {
            Text(tr("الشوط {} من 7", run.round), style = Type.title3, color = Night.sub)
            Text(lateTitle(), Modifier.padding(vertical = 8.dp), style = Type.title.bold(), color = Night.text, textAlign = TextAlign.Center)
            Text(lateDetail(), style = Type.title3, color = Night.sub, textAlign = TextAlign.Center)
            GoButton(tr("تمام"), Modifier.padding(top = 18.dp)) { act { dismissLate() } }
        }
        else -> {
            val manual = !run.automatic
            BigCard(modifier, onClick = if (manual) ({ act { plus() } }) else null,
                // In the phone's counting the pill (signal, «جارٍ التأكد من الشوط…») is read out with the round.
                label = tr("{}، الشوط {} من 7، {}", run.progress.step.fullName, run.round, run.headline()) +
                    (if (manual) "" else tr("، ") + run.pill(UmrahLive.signal))) {
                Text(tr("أنت في الشوط"), style = Type.title3.copy(fontSize = 18.sp), color = Night.sub)
                Text("${run.round}", Modifier.weight(1f, fill = false), style = Type.time(148, FontWeight.Bold), color = Night.gold, maxLines = 1,
                    autoSize = TextAutoSize.StepBased(60.sp, 148.sp, 4.sp))
                Text(tr("من {}", UmrahProgress.ROUNDS), style = Type.title3.copy(fontSize = 18.sp), color = Night.sub)
                Text(run.headline(), Modifier.padding(top = 2.dp), style = Type.title2.bold(), color = Night.text)
                Pill(run.pill(UmrahLive.signal), dot = !manual, pulse = c?.checking == true)
            }
        }
    }
}

@Composable
private fun PrayerCard(modifier: Modifier, onWalk: () -> Unit) = BigCard(modifier) {
    // D152: the owner's picture of the Kaaba and Maqam Ibrahim, on the two-rak'ah step only.
    if (!PanelSettings.shows(PanelLook.Part.UMRAH_PHOTO)) Spacer(Modifier.weight(1f)) else Image(
        rememberAssetImage("UmrahMaqamIbrahim.imageset/umrah_maqam_ibrahim.jpg"), null,
        Modifier.weight(1f).fillMaxWidth().padding(bottom = 8.dp).clip(corners(24.dp)), contentScale = ContentScale.Crop,
    )
    Text(tr("الخطوة {}", 3), style = Type.title3.copy(fontSize = 18.sp), color = Night.sub)
    Text(tr("ركعتان خلف المقام"), style = Type.title.bold(), color = Night.text, textAlign = TextAlign.Center, maxLines = 2,
        autoSize = TextAutoSize.StepBased(20.sp, 29.sp, 1.sp))
    Text(tr("أو في أي مكان من المسجد"), style = Type.title3.copy(fontSize = 18.sp), color = Night.sub, textAlign = TextAlign.Center)
    Pill(tr("إذا وصلت الصفا نسألك ونكمل"))
    GoButton(tr("امشِ إلى الصفا"), Modifier.padding(top = 16.dp), onWalk)
}

@Composable
private fun SafaCard(modifier: Modifier, act: (UmrahRun.() -> Unit) -> Unit) {
    var later by remember { mutableStateOf(false) }
    BigCard(modifier.semantics { liveRegion = LiveRegionMode.Polite }) {
        Text(tr("الخطوة {}", 4), style = Type.title3.copy(fontSize = 18.sp), color = Night.sub)
        Text(tr("وصلت الصفا؟"), style = Type.title.bold(), color = Night.text)
        Text(if (later) tr("تمام، نسألك لاحقًا") else tr("نبدأ عدّ السعي"), style = Type.title3.copy(fontSize = 18.sp), color = Night.sub)
        Answers(tr("نعم، ابدأ"), { act { startSai() } }, { later = true })
    }
}

@Composable
private fun Footer(run: UmrahRun, act: (UmrahRun.() -> Unit) -> Unit, onModes: () -> Unit) = Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(10.dp)) {
    UmrahLive.version.intValue // the run is the same object after a change: read, so this draws again
    val c = run.counter
    val canUndo = (c?.count ?: 0) > 0 || (c?.pending ?: 0) > 0 || run.progress.roundsComplete
    val canPlus = c != null && !c.done
    FootButton(Modifier.weight(1f), canUndo, { act { undo() } }) {
        Icon(Icons.AutoMirrored.Rounded.Undo, null, Modifier.size(20.dp), tint = Night.text)
        Text(tr("تراجع"), style = Type.callout.bold(), color = Night.text, maxLines = 1)
    }
    FootButton(Modifier.weight(1f), canPlus, { act { plus() } }, tr("أضف شوطًا")) {
        Text("+1", style = Type.time(20, FontWeight.Bold), color = Night.text)
    }
    FootButton(Modifier.weight(1.2f), true, onModes) {
        Text(tr("طريقة العدّ"), style = Type.subheadline.bold(), color = Night.sub, maxLines = 1, autoSize = TextAutoSize.StepBased(10.sp, 15.sp, .5.sp))
    }
}

@Composable
private fun FootButton(modifier: Modifier, enabled: Boolean, onClick: () -> Unit, label: String? = null, content: @Composable RowScope.() -> Unit) = Row(
    modifier.alpha(if (enabled) 1f else .45f).heightIn(min = 54.dp).clip(corners(16.dp)).background(Night.surface)
        .clickable(enabled, role = Role.Button, onClick = onClick)
        .then(if (label != null) Modifier.clearAndSetSemantics { contentDescription = label } else Modifier).padding(horizontal = 8.dp),
    Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), Alignment.CenterVertically, content,
)

// Words

private fun stepLine(progress: UmrahProgress) =
    if (progress.finished) tr("اكتملت الخطوات الخمس") else tr("الخطوة {} من 5 · {}", progress.step.ordinal + 1, progress.step.fullName)
