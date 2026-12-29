package com.saudux.waqar.ui.more

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.wrapContentSize
import androidx.compose.material.icons.rounded.Check
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.absoluteOffset
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Undo
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.AbsoluteAlignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.saudux.waqar.core.WidgetCatalog
import com.saudux.waqar.core.WidgetControl
import com.saudux.waqar.core.WidgetEntry
import com.saudux.waqar.core.WidgetLook
import com.saudux.waqar.core.WidgetPart
import com.saudux.waqar.core.WidgetSize
import com.saudux.waqar.core.WidgetReady
import com.saudux.waqar.core.WidgetStyle
import com.saudux.waqar.core.UndoHistory
import com.saudux.waqar.core.tr
import com.saudux.waqar.core.waqarLook
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.WaqarPage
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.bold
import com.saudux.waqar.ui.corners
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.rightwards
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.widget.WidgetKind
import com.saudux.waqar.widget.WidgetLooks
import com.saudux.waqar.widget.WidgetPicture
import com.saudux.waqar.widget.Widgets
import kotlin.math.abs
import kotlin.math.sign

/**
 * D260: the approved editor («تصاميم الاختيار», approved-widget-editor SPEC): the widget pinned at the top in its
 * real drawing with «تراجع» in the bar above. D269 (design 3, owner 2026-12-29 «اعتمد 3»): under it the list of looks, «تصميم وقار»
 * first; «تعديل» on the chosen one opens the four tabs in the list's place. Every change is kept at once (no «حفظ»); a whole drag counts once.
 * A tap on a part of the picture hides it. Since phase 2 every one of them is styled, so «قريبًا» is gone.
 */
@Composable
fun WidgetEditorScreen(id: String) {
    val entry = remember(id) { WidgetCatalog.of(id) }
    val kind = entry?.let { WidgetLooks.kind(it) }
    if (entry == null || kind == null) { WaqarPage(tr("الويدجت"), background = Horizon.page) {}; return }
    val context = LocalContext.current
    val view = LocalView.current
    // What was saved when the editor opened. Each step of «تراجع» remembers whether a look was saved then, so going
    // back to a step with nothing saved (the editor's opening, or after «تصميم وقار») draws the widget as before.
    val opened = remember(id) { WidgetLooks.saved(context)[id] }
    val history = remember(id) { UndoHistory<KeptLook>() }
    var look by remember(id) { mutableStateOf(opened ?: entry.waqarLook()) }
    // This kind has a saved look, so it is drawn styled: «تصميم وقار» is offered.
    var saved by remember(id) { mutableStateOf(opened != null) }
    // The look a finger is dragging to; kept when the finger lifts.
    var dragging by remember(id) { mutableStateOf<WidgetLook?>(null) }
    var canUndo by remember(id) { mutableStateOf(false) }
    var tab by remember(id) { mutableIntStateOf(0) }
    val toast = remember { EditorToast() }
    // «تصميمي»: a look saved before D269 is the person's own too.
    var mine by remember(id) { mutableStateOf(WidgetLooks.mine(context, entry) ?: opened?.takeIf { WidgetReady.of(entry, it) == null }) }
    remember(id) { history.also { it.reset(KeptLook(look, saved, mine)) } }
    // «تعديل»: the controls are open in the list's place.
    var editing by remember(id) { mutableStateOf(false) }
    BackHandler(editing) { editing = false }

    fun keep(next: WidgetLook) {
        dragging = null
        if (next == look && saved) return
        look = next
        WidgetLooks.save(context, entry, next)
        if (WidgetReady.of(entry, next) == null) mine = next
        saved = true
        history.record(KeptLook(next, true, mine))
        canUndo = history.canUndo
    }
    fun undo() {
        val back = history.undo() ?: return
        dragging = null
        look = back.look
        saved = back.saved
        canUndo = history.canUndo
        if (back.saved) WidgetLooks.save(context, entry, back.look) else WidgetLooks.forget(context, entry)
        mine = back.mine
        WidgetLooks.keepMine(context, entry, back.mine)
        view.tick()
        toast.show(tr("تراجعت عن آخر تغيير"))
    }
    // «تصميم وقار»: forgets the saved look (the phone draws the widget as before the page), shows the defaults,
    // and keeps the look in «تراجع», which saves it again. No question asked: «تراجع» covers it.
    fun restoreOriginal() {
        if (!saved) return
        dragging = null
        WidgetLooks.forget(context, entry)
        // «تعديل» starts from WAQAR's own drawing (D270).
        look = entry.waqarLook()
        saved = false
        history.record(KeptLook(look, false, mine))
        canUndo = history.canUndo
        view.tick()
        toast.show(tr("عادت الويدجت إلى شكلها الأصلي"))
    }

    val shown = dragging ?: look
    Box(Modifier.fillMaxSize().background(Horizon.page)) {
        Column(Modifier.fillMaxSize()) {
            WaqarTopBar(entry.name, tint = Horizon.ink, titlePadding = 92.dp) {
                AnimatedVisibility(canUndo, enter = if (motionAllowed) fadeIn(tween(200)) else EnterTransition.None, exit = if (motionAllowed) fadeOut(tween(200)) else ExitTransition.None) {
                    Row(
                        Modifier.heightIn(min = 44.dp).clip(corners(13.dp)).clickable(role = Role.Button) { undo() }.padding(horizontal = 10.dp),
                        Arrangement.spacedBy(5.dp), Alignment.CenterVertically,
                    ) {
                        Icon(Icons.AutoMirrored.Rounded.Undo, null, Modifier.size(17.dp), tint = Horizon.accent)
                        Text(tr("تراجع"), style = Type.footnote.bold(), color = Horizon.accent)
                    }
                }
            }
            // With nothing saved the phone draws WAQAR's own, so the picture does too, until its controls are open.
            Preview(entry.of(shown), kind, if (saved || editing) shown else null, hides = editing) { part ->
                keep(look.with(part.id, false))
                view.tick()
                toast.show(tr("أزلت «{}» · أعِده من «المحتوى»", part.label))
            }
            // Only the tabs with something to change: WAQAR's own drawing keeps its colours, and «من وقار» its parts.
            val panes = buildList {
                add(Pane.SHAPE)
                if (!look.isWaqars) add(Pane.COLORS)
                add(Pane.DIGITS)
                if (entry.of(look).parts.isNotEmpty()) add(Pane.CONTENT)
            }
            val titles = panes.map { tr(it.arabic) }
            val swiped = remember { BooleanArray(1) }
            val swipe = with(LocalDensity.current) { 45.dp.toPx() }
            AnimatedContent(
                editing, Modifier.weight(1f), label = "editing",
                transitionSpec = {
                    if (!motionAllowed) EnterTransition.None togetherWith ExitTransition.None
                    else if (targetState) (slideInVertically(tween(340)) { it / 3 } + fadeIn(tween(240))) togetherWith fadeOut(tween(120))
                    else fadeIn(tween(240)) togetherWith (slideOutVertically(tween(280)) { it / 3 } + fadeOut(tween(200)))
                },
            ) { open ->
                if (!open) Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 12.dp).padding(top = 12.dp, bottom = 24.dp), Arrangement.spacedBy(8.dp)) {
                    Looks(entry, kind, if (saved) look else null, mine, onEdit = { view.tick(); editing = true }) { choice ->
                        view.tick()
                        if (choice == null) restoreOriginal() else keep(choice)
                    }
                    if (Widgets.canAdd(context)) TextButton(
                        { Widgets.add(context, kind) },
                        Modifier.padding(top = 4.dp).fillMaxWidth().heightIn(min = 50.dp),
                        shape = corners(14.dp),
                        colors = ButtonDefaults.textButtonColors(containerColor = Horizon.accent, contentColor = Horizon.onAccent),
                    ) { Text(tr("أضفها إلى الشاشة الرئيسية"), style = Type.subheadline.semibold(), textAlign = TextAlign.Center) }
                }
                else Column(
                    Modifier.fillMaxSize().verticalScroll(rememberScrollState())
                        // «تبويبات تنسحب»: a sideways swipe over a pane opens the next or the one before, once a swipe.
                        .sideways(Unit, onMove = { _, dx ->
                            if (!swiped[0] && abs(dx) > swipe) {
                                swiped[0] = true
                                val next = (tab + sign(dx).toInt() * rightwards).coerceIn(0, titles.lastIndex)
                                if (next != tab) { view.tick(); tab = next }
                            }
                        }, onEnd = { swiped[0] = false }),
                ) {
                    Row(Modifier.fillMaxWidth().padding(start = 18.dp, end = 12.dp, top = 10.dp), Arrangement.SpaceBetween, Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text(tr("تعديل التصميم"), style = Type.headline.bold(), color = Horizon.ink)
                            Text(tr("اضغط أي جزء في الويدجت ليختفي، وأعِده من «المحتوى»."), style = Type.caption, color = Horizon.muted)
                        }
                        TextButton(
                            { view.tick(); editing = false }, Modifier.padding(start = 10.dp).heightIn(min = 46.dp), shape = corners(13.dp),
                            colors = ButtonDefaults.textButtonColors(containerColor = Horizon.accent, contentColor = Horizon.onAccent),
                        ) { Text(tr("تم"), style = Type.subheadline.bold()) }
                    }
                    EditorTabs(titles, tab.coerceAtMost(panes.lastIndex)) { tab = it }
                    AnimatedContent(
                        panes[tab.coerceAtMost(panes.lastIndex)], label = "pane",
                        transitionSpec = {
                            val side = if (targetState > initialState) -1 else 1
                            if (motionAllowed) (fadeIn(tween(260)) + slideInHorizontally(tween(260)) { side * it / 28 }) togetherWith fadeOut(tween(120))
                            else EnterTransition.None togetherWith ExitTransition.None
                        },
                    ) { pane ->
                        Column(Modifier.fillMaxWidth().padding(start = 12.dp, end = 12.dp, top = 6.dp, bottom = 36.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            val editor = Editor(entry.of(look), kind, look, shown, ::keep) { dragging = it }
                            when (pane) {
                                Pane.SHAPE -> editor.ShapePane()
                                Pane.COLORS -> editor.ColorsPane()
                                Pane.DIGITS -> editor.DigitsPane()
                                Pane.CONTENT -> editor.ContentPane { toast.show(it) }
                            }
                        }
                    }
                }
            }
        }
        EditorToastHost(toast)
    }
}

/**
 * D269 (owner, 2026-12-29: «وابيك تحط خيار انه تستخدم الشكل الي حاطينه وقار», then «اعتمد 3»): the list of looks, each with
 * this widget's real picture: «تصميم وقار» first, then the person's own and the ready ones. [current] null is «تصميم وقار».
 * The chosen one has «تعديل»; what is changed there is kept in «تصميمي».
 */
@Composable
private fun Looks(entry: WidgetEntry, kind: WidgetKind, current: WidgetLook?, mine: WidgetLook?, onEdit: () -> Unit, onChoose: (WidgetLook?) -> Unit) {
    val minute = rememberMinute()
    val ready = current?.let { WidgetReady.of(entry, it) }
    @Composable
    fun choice(label: String, about: String, look: WidgetLook?, chosen: Boolean) = Row(
        Modifier.fillMaxWidth().clip(corners(18.dp)).background(Horizon.card)
            .then(if (chosen) Modifier.border(2.dp, Horizon.accent, corners(18.dp)) else Modifier)
            .selectable(chosen, role = Role.RadioButton) { onChoose(look) }.padding(horizontal = 14.dp, vertical = 9.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Box(
            Modifier.size(25.dp).then(if (chosen) Modifier.background(Horizon.accent, CircleShape) else Modifier.border(2.dp, Horizon.muted.copy(alpha = 0.5f), CircleShape)),
            Alignment.Center,
        ) { if (chosen) Icon(Icons.Rounded.Check, null, Modifier.size(17.dp), tint = Horizon.onAccent) }
        Column(Modifier.weight(1f)) {
            Text(label, style = Type.callout.bold(), color = Horizon.ink)
            Text(about, style = Type.footnote, color = Horizon.muted)
        }
        if (chosen) TextButton(
            onEdit, Modifier.heightIn(min = 44.dp), shape = corners(13.dp), contentPadding = PaddingValues(horizontal = 14.dp),
            colors = ButtonDefaults.textButtonColors(containerColor = Horizon.accent, contentColor = Horizon.onAccent),
        ) { Text(tr("تعديل"), style = Type.footnote.bold()) }
        // The start of the widget at a size that can be read, rather than all of a wide one made tiny.
        val scale = if (entry.size == WidgetSize.LARGE) 0.2f else 0.4f
        Box(Modifier.size(if (entry.size == WidgetSize.MEDIUM) 98.dp else 63.dp, 63.dp).clip(corners(13.dp)).background(WidgetBackdrop).clearAndSetSemantics {}) {
            WidgetImage(
                rememberWidgetPicture(kind, look, scale, minute), kind.sheet, scale,
                Modifier.wrapContentSize(Alignment.TopStart, unbounded = true), now = minute,
            )
        }
    }
    choice(tr("تصميم وقار"), tr("التصميم الأصلي"), null, current == null)
    if (mine != null) choice(tr("تصميمي"), tr("آخر تعديل أجريته"), mine, current != null && ready == null)
    for (one in WidgetReady.entries) choice(tr(one.label), tr(one.about), one.look(entry), ready == one)
}

private enum class Pane(val arabic: String) { SHAPE("الشكل"), COLORS("الألوان"), DIGITS("الخط والأرقام"), CONTENT("المحتوى") }

/** A step of «تراجع»: the look, whether it was saved then (false: the widget was drawn as before the page), and «تصميمي» then. */
private data class KeptLook(val look: WidgetLook, val saved: Boolean, val mine: WidgetLook?)

/** How big the pinned picture is: small 1, medium .92, large .6 of the widget. */
private fun previewScale(entry: WidgetEntry) = when (entry.size) { WidgetSize.SMALL -> 1f; WidgetSize.MEDIUM -> 0.92f; WidgetSize.LARGE -> 0.6f }

/** The widget on the dusk backdrop; each part that can be tapped hides with a tap. */
@Composable
private fun Preview(entry: WidgetEntry, kind: WidgetKind, look: WidgetLook?, hides: Boolean, onHide: (WidgetPart) -> Unit) {
    val scale = previewScale(entry)
    val picture = rememberWidgetPicture(kind, look, scale, rememberMinute())
    Box(
        Modifier.padding(start = 12.dp, end = 12.dp, top = 14.dp).fillMaxWidth().clip(corners(22.dp)).background(WidgetBackdrop)
            .heightIn(min = 150.dp).padding(horizontal = 8.dp, vertical = 12.dp),
        Alignment.Center,
    ) {
        WidgetImage(picture, kind.sheet, scale, Modifier.semantics { picture?.description?.let { contentDescription = it } }, now = rememberSecond()) {
            if (hides && look != null && picture != null) PartButtons(entry, look, picture, scale, onHide)
        }
    }
}

/** A button over every part that is drawn, the biggest first so the one inside wins the tap. */
@Composable
private fun androidx.compose.foundation.layout.BoxScope.PartButtons(entry: WidgetEntry, look: WidgetLook, picture: WidgetPicture, scale: Float, onHide: (WidgetPart) -> Unit) {
    val boxes = picture.parts.filter { it.tappable && look.drawn(entry, it.id) }.sortedByDescending { it.box.width() * it.box.height() }
    for (box in boxes) {
        val part = entry.part(box.id) ?: continue
        Box(
            Modifier.align(AbsoluteAlignment.TopLeft).absoluteOffset((box.box.left * scale).dp, (box.box.top * scale).dp)
                .size((box.box.width() * scale).dp, (box.box.height() * scale).dp)
                .clickable(role = Role.Button, onClickLabel = tr("إخفاء {}", part.label)) { onHide(part) }
                .semantics { contentDescription = tr("إخفاء {}", part.label) },
        )
    }
}

/** One open editor's cards; [keep] saves a look, [drag] only shows one while a finger is on a bar. */
private class Editor(
    val entry: WidgetEntry, val kind: WidgetKind, val look: WidgetLook, val shown: WidgetLook,
    val keep: (WidgetLook) -> Unit, val drag: (WidgetLook) -> Unit,
) {
    val s: WidgetStyle get() = look.style
    fun has(control: WidgetControl) = entry.shows(control, look)
    fun style(change: WidgetStyle.() -> WidgetStyle) = keep(look.copy(style = s.change()))
    fun dragStyle(change: WidgetStyle.() -> WidgetStyle) = drag(look.copy(style = s.change()))

    @Composable
    fun Card(visible: Boolean, content: @Composable () -> Unit) = AnimatedVisibility(
        visible,
        enter = if (motionAllowed) fadeIn(tween(220)) + expandVertically(tween(260)) else EnterTransition.None,
        exit = if (motionAllowed) fadeOut(tween(160)) + shrinkVertically(tween(220)) else ExitTransition.None,
    ) { content() }

    /** «الشكل». */
    @Composable
    fun ShapePane() {
        val ink = Horizon.accent
        val solid = hex(s.solid.removePrefix("#").toLong(16))
        Card(true) {
            Card(has(WidgetControl.BG)) {
                EditorCard(tr("الخلفية")) {
                    if (look.isWaqars) Segments(tr("الخلفية"), listOf(Choice("waqar", tr("خلفية وقار")), Choice("solid", tr("لون"))), s.bg, true) { style { withBackground(it) } }
                    else Segments(tr("الخلفية"), listOf(
                        Choice("sky", tr("سماء الوقت"), chip = Chips.sky), Choice("clear", tr("شفافة"), chip = Chips.clear),
                        Choice("tint", tr("ظل خفيف"), chip = Chips.tint), Choice("glass", tr("زجاج"), chip = Chips.glass),
                        Choice("solid", tr("لون"), chip = Chips.solid(solid)),
                    ), s.bg, true) { style { withBackground(it) } }
                }
            }
        }
        Card(has(WidgetControl.PARTS)) {
            EditorCard(tr("الأجزاء التي داخلها"), tr("المربعات والأزرار")) {
                Segments(tr("الأجزاء التي داخلها"), listOf(
                    Choice("fill", tr("معبّأة"), chip = Chips.shape("fill", ink)), Choice("line", tr("إطار فقط"), chip = Chips.shape("line", ink)),
                    Choice("none", tr("نص فقط"), chipWord = "أبج"),
                ), s.parts, true) { style { copy(parts = it) } }
            }
        }
        Card(has(WidgetControl.OP)) {
            WideBar(tr("قوة الخلفية"), shown.style.op, 0..100, WidgetStyle().op, BarGlyph.OPACITY, "${shown.style.op}%", true,
                onDrag = { dragStyle { copy(op = it) } }, onDone = { style { copy(op = it) } })
        }
        Card(has(WidgetControl.SOLID)) {
            EditorCard(tr("لون الخلفية")) { Swatches(WidgetStyle.SOLIDS, s.solid, true, { style { copy(solid = it) } }) }
        }
        Card(has(WidgetControl.RADIUS)) {
            WideBar(tr("الزوايا"), shown.style.radius, WidgetStyle.RADIUS, WidgetStyle().radius, BarGlyph.RADIUS, "${shown.style.radius}", true,
                onDrag = { dragStyle { copy(radius = it) } }, onDone = { style { copy(radius = it) } })
        }
        Card(has(WidgetControl.BW)) {
            val bw = shown.style.bw
            WideBar(tr("سمك الإطار"), bw, WidgetStyle.BORDER, WidgetStyle().bw, BarGlyph.BORDER, if (bw > 0) "$bw" else tr("بدون"), true,
                onDrag = { dragStyle { copy(bw = it) } }, onDone = { style { copy(bw = it) } })
        }
    }

    /** «الألوان». */
    @Composable
    fun ColorsPane() {
        val ink = Horizon.accent
        val accent = has(WidgetControl.ACC)
        Card(accent) {
            EditorCard(tr("لون التمييز"), tr("للأزرار والأشرطة")) { Swatches(WidgetStyle.ACCENTS, s.acc, true, { style { copy(acc = it) } }) }
        }
        Card(has(WidgetControl.CG)) {
            EditorCard(tr("لون المربعات"), tr("التي فيها الصلوات")) {
                Segments(tr("لون المربعات"), listOf(
                    Choice("plain", tr("عادي"), chip = Chips.plain), Choice("sky", tr("تدرّج وقت كل صلاة"), chip = Chips.daySky),
                ), s.cg, true) { style { copy(cg = it) } }
            }
        }
        Card(has(WidgetControl.MK)) {
            EditorCard(tr("لون الصلاة القادمة"), tr("التي حولها إطار")) {
                // Without «لون التمييز» on this widget the pill is not offered; the accent's own swatch stands for it.
                val selected = if (s.mk.isEmpty()) (if (accent) null else s.acc) else s.mk
                val pill: (@Composable () -> Unit)? = if (accent) { { SamePill(s.mk.isEmpty(), true) { style { copy(mk = "") } } } } else null
                Swatches(WidgetStyle.MARKS, selected, true, { style { copy(mk = it) } }, pill)
            }
        }
        Card(has(WidgetControl.MKS)) {
            EditorCard(tr("شكل تمييزها")) {
                Segments(tr("شكل تمييزها"), listOf(
                    Choice("line", tr("إطار"), chip = Chips.shape("line", ink)), Choice("thick", tr("إطار عريض"), chip = Chips.shape("thick", ink)),
                    Choice("fill", tr("تعبئة"), chip = Chips.shape("fill", ink)),
                ), s.mks, true) { style { copy(mks = it) } }
            }
        }
        Card(true) {
            EditorCard(tr("لون النص")) {
                Segments(tr("لون النص"), listOf(Choice("auto", tr("تلقائي"), tr("حسب الخلفية")), Choice("w", tr("أبيض")), Choice("d", tr("غامق"))),
                    s.txt, true) { style { copy(txt = it) } }
            }
        }
        Card(true) {
            EditorCard(tr("ظل للنص"), tr("يوضّح النص فوق الصور")) {
                Segments(tr("ظل للنص"), listOf(Choice("auto", tr("تلقائي")), Choice("on", tr("دائمًا")), Choice("off", tr("بدون"))),
                    s.tsh, true) { style { copy(tsh = it) } }
            }
        }
    }

    /** «الخط والأرقام». */
    @Composable
    fun DigitsPane() {
        Card(true) {
            EditorCard(tr("الخط"), note = tr("آيات القرآن تبقى بخط المصحف دائمًا.")) {
                Segments(tr("الخط"), listOf(Choice("waqar", tr("وقار")), Choice("plex", tr("بسيط")), Choice("kufi", tr("كوفي"))),
                    s.font, true) { style { copy(font = it) } }
            }
        }
        Card(true) {
            WideBar(tr("حجم النص"), shown.style.size, if (look.isWaqars) WidgetStyle.OWN_SIZE else WidgetStyle.SIZE, WidgetStyle().size, BarGlyph.SIZE, "${shown.style.size}%", true,
                onDrag = { dragStyle { copy(size = it) } }, onDone = { style { copy(size = it) } })
        }
        Card(has(WidgetControl.DIG)) {
            EditorCard(tr("الأرقام")) {
                Segments(tr("الأرقام"), listOf(Choice("en", "123"), Choice("ar", "١٢٣")), s.dig, true) { style { copy(dig = it) } }
            }
        }
        Card(has(WidgetControl.H24)) {
            EditorCard(tr("الساعة")) {
                Segments(tr("الساعة"), listOf(Choice("12", tr("12 ساعة")), Choice("24", tr("24 ساعة"))), s.h24, true) { style { copy(h24 = it) } }
            }
        }
    }

    /** «المحتوى»: a picture tile for each part that can change the widget now. */
    @Composable
    fun ContentPane(say: (String) -> Unit) {
        val tiles = entry.parts.filter { entry.showsTile(it, look) }
        Card(true) {
            EditorCard(tr("ماذا يظهر في «{}»", entry.name), tr("{} من {} ظاهرة", tiles.count { look.shows(it) }, tiles.size),
                note = tr("اضغط المربع ليتوقف، واضغطه مرة أخرى ليعمل.")) {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    for (pair in tiles.chunked(2)) Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp)) {
                        for (part in pair) Tile(part, Modifier.weight(1f))
                        if (pair.size == 1) Spacer(Modifier.weight(1f))
                    }
                    if (entry.parts.any { !look.shows(it) }) Box(
                        Modifier.fillMaxWidth().clip(corners(14.dp)).background(WidgetEditorColors.restore)
                            .clickable(role = Role.Button) { keep(look.allParts(entry)); say(tr("عادت كل الأجزاء")) }.padding(10.dp),
                        Alignment.Center,
                    ) { Text(tr("أعِد كل الأجزاء"), style = Type.subheadline.bold().copy(fontFamily = WaqarFonts.headings, fontSize = 14.sp), color = Horizon.accent) }
                }
            }
        }
    }

    /** The widget with [part] on and everything else faded, the part outlined in gold. A tap turns it on or off. */
    @Composable
    private fun Tile(part: WidgetPart, modifier: Modifier) {
        val on = look.shows(part)
        val scale = when (entry.size) { WidgetSize.SMALL -> 0.8f; WidgetSize.MEDIUM -> 0.43f; WidgetSize.LARGE -> 0.41f }
        val picture = rememberWidgetPicture(kind, look.with(part.id, true), scale, rememberMinute())
        val forest = Horizon.accent
        Column(
            modifier.clip(corners(15.dp)).background(WidgetEditorColors.tile)
                .then(if (on) Modifier.outlined(forest) else Modifier)
                .toggleable(on, role = Role.Checkbox) { keep(look.with(part.id, it)) }.padding(6.dp),
            Arrangement.spacedBy(6.dp), Alignment.CenterHorizontally,
        ) {
            Box(Modifier.fillMaxWidth().heightIn(min = 74.dp).clip(corners(11.dp)).background(TileBackdrop), Alignment.Center) {
                WidgetImage(picture, kind.sheet, scale, Modifier.padding(vertical = 6.dp).alpha(if (on) 1f else 0.35f), grey = !on) {
                    val boxes = picture?.parts?.filter { it.id == part.id }.orEmpty()
                    if (boxes.isNotEmpty()) Canvas(Modifier.fillMaxSize()) {
                        val k = scale * density
                        // Everything but the part fades to .12.
                        var clipped: () -> Unit = { drawRect(TileBackdrop, alpha = 0.88f) }
                        for (b in boxes) {
                            val inner = clipped
                            clipped = { clipRect(b.box.left * k, b.box.top * k, b.box.right * k, b.box.bottom * k, ClipOp.Difference) { inner() } }
                        }
                        clipped()
                        for (b in boxes) drawRoundRect(
                            hex(0xF5C451), Offset(b.box.left * k - 1.5f * density, b.box.top * k - 1.5f * density),
                            Size(b.box.width() * k + 3 * density, b.box.height() * k + 3 * density), CornerRadius(4 * density), Stroke(2.2f * density),
                        )
                    }
                }
                Box(
                    Modifier.align(Alignment.TopEnd).padding(4.dp).size(22.dp).background(if (on) forest else Color(0x8C28241E), CircleShape),
                    Alignment.Center,
                ) { Text(if (on) "✓" else "+", style = Type.caption.bold(), color = if (on) Horizon.onAccent else Color.White) }
            }
            Text(part.label, Modifier.fillMaxWidth(), style = Type.caption.semibold().copy(fontSize = 12.5.sp, textDecoration = if (on) null else TextDecoration.LineThrough),
                color = if (on) Horizon.ink else Horizon.muted, textAlign = TextAlign.Center, maxLines = 2)
        }
    }
}

private val TileBackdrop = Brush.verticalGradient(listOf(hex(0x2E4C78), hex(0xB48FA6)))

/** The chosen tile's forest ring, inside its edge. */
private fun Modifier.outlined(color: Color) = drawWithContent {
    drawContent()
    val w = 2.dp.toPx()
    drawRoundRect(color, Offset(w / 2, w / 2), Size(size.width - w, size.height - w), CornerRadius(15.dp.toPx() - w / 2), Stroke(w))
}
