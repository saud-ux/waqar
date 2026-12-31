package com.saudux.waqar.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.RectF
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.util.SizeF
import android.util.TypedValue
import android.widget.RemoteViews
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.LocalContext
import androidx.glance.LocalSize
import androidx.glance.action.ActionParameters
import androidx.glance.action.actionParametersOf
import androidx.glance.action.clickable
import androidx.glance.appwidget.AndroidRemoteViews
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.LocalAppWidgetOptions
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.action.actionRunCallback
import androidx.glance.appwidget.action.actionStartActivity
import androidx.glance.appwidget.appWidgetBackground
import androidx.glance.appwidget.provideContent
import androidx.glance.layout.Box
import androidx.glance.layout.absolutePadding
import androidx.glance.layout.fillMaxSize
import androidx.glance.semantics.contentDescription
import androidx.glance.semantics.semantics
import com.saudux.waqar.MainActivity
import com.saudux.waqar.R
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.WidgetLook
import com.saudux.waqar.core.WidgetStyle
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.ui.Appearance
import com.saudux.waqar.ui.Look
import com.saudux.waqar.waqar
import java.time.Instant
import kotlin.math.sqrt

/** The drawn picture, with Android's own running digits and the tap areas over it. */
class HomeWidget(private val kind: WidgetKind) : GlanceAppWidget() {
    override val sizeMode = SizeMode.Exact

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        Widgets.now = Instant.now()
        val stored = context.waqar.prefs.widgetSnapshot
        provideContent { WidgetContent(kind, stored.value, Widgets.now) }
    }
}

@Composable
internal fun WidgetContent(kind: WidgetKind, stored: String, now: Instant) {
    val context = LocalContext.current
    val size = LocalSize.current
    @Suppress("DEPRECATION")
    val sizes = if (Build.VERSION.SDK_INT < 31) null
        else LocalAppWidgetOptions.current.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)?.size
    val snapshot = remember(stored) { WidgetSnapshot.parse(stored) }
    val extras = WidgetExtras.read(context, kind)
    val appearance = Appearance.of(context.waqar.prefs.appearance.value)
    // D260: the kind's look from «الويدجت»; without one it is drawn as before.
    val style = WidgetLooks.of(context, kind)
    val looks = remember(snapshot, now, size, extras, appearance, style) { drawLooks(context, kind, snapshot, now, size, sizes ?: 2, extras, appearance, style) }
    val picture = looks.first()
    // D243: the panel widget may open a web page.
    val web = snapshot?.panelWidget?.link?.takeIf { kind == WidgetKind.PANEL && it.startsWith("https://") && DeepLink.parse(it) == null }
    // D268: the names or the hadiths may have been hidden since; Home then.
    val link = context.waqar.library.allowed(kind.link(snapshot, now))
    val tap = web?.let { actionStartActivity(Intent(Intent.ACTION_VIEW, Uri.parse(it)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) } ?: open(context, link)
    // A styled widget keeps its own corners («الزوايا») and its clear ground, so the launcher does not round it again.
    val root = GlanceModifier.fillMaxSize().let { if (style == null) it.appWidgetBackground() else it }
    Box(root.clickable(tap)) {
        AndroidRemoteViews(pictureViews(context, looks), GlanceModifier.fillMaxSize())
        picture.times.forEachIndexed { i, time ->
            Box(GlanceModifier.fillMaxSize().within(time.box, size)) {
                AndroidRemoteViews(timeViews(context, time, looks.last().times[i].color), GlanceModifier.fillMaxSize())
            }
        }
        picture.taps.forEach { tap ->
            Box(GlanceModifier.fillMaxSize().within(tap.box, size)) {
                val action = tap.share?.let { share(it) }
                    ?: tap.action?.let { actionRunCallback<WidgetAction>(actionParametersOf(WidgetAction.COMMAND to it)) } ?: open(context, tap.link)
                Box(GlanceModifier.fillMaxSize().clickable(action).semantics { contentDescription = tap.label }) {}
            }
        }
    }
}

private fun GlanceModifier.within(box: RectF, size: DpSize) = absolutePadding(
    box.left.dp, box.top.dp, (size.width.value - box.right).coerceAtLeast(0f).dp, (size.height.value - box.bottom).coerceAtLeast(0f).dp,
)

/** D260: the phone's own share sheet with [text], as «شارك» on «آية اليوم». */
private fun share(text: String) = actionStartActivity(
    Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text), null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
)

private fun open(context: Context, link: DeepLink) =
    actionStartActivity(Intent(Intent.ACTION_VIEW, Uri.parse(link.url), context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))

/**
 * The light and the dark picture: from Android 12 the launcher itself swaps them, before that only the current one is
 * drawn. A widget may hold pictures of one and a half screens in all, so they share that between the [sizes] Android keeps.
 * Design 96 (owner, 2026-12-23): the widgets follow «المظهر» in the app; «فاتح», «داكن» and «زيتوني» draw the one look
 * whatever the phone is in, and «تلقائي» follows the phone as before.
 */
private fun drawLooks(
    context: Context, kind: WidgetKind, snapshot: WidgetSnapshot?, now: Instant, size: DpSize, sizes: Int, extras: WidgetExtras, appearance: Appearance,
    style: WidgetLook?,
): List<WidgetPicture> {
    val night = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
    val looks = (if (Build.VERSION.SDK_INT >= 31) listOf(false, true) else listOf(night)).map { appearance.look(it) }
    val drawn = looks.distinct()
    val screen = context.resources.displayMetrics
    val room = 1.5f * screen.widthPixels * screen.heightPixels / (drawn.size * sizes.coerceAtLeast(1))
    val sharpness = minOf(screen.density, sqrt(room / (size.width.value * size.height.value)))
    val pictures = drawn.associateWith { drawWidget(context, kind, snapshot, now, size, it.isDark, sharpness, extras = extras, olive = it == Look.OLIVE, look = style) }
    return looks.map { pictures.getValue(it) }
}

private var fonts: WidgetFonts? = null

internal fun drawWidget(
    context: Context, kind: WidgetKind, snapshot: WidgetSnapshot?, now: Instant, size: DpSize, dark: Boolean, pixelsPerDp: Float,
    extras: WidgetExtras = WidgetExtras.read(context, kind), olive: Boolean = false,
    /** D260: the kind's saved look from «الويدجت»; null (nothing saved) draws it exactly as before. */
    look: WidgetLook? = null,
): WidgetPicture {
    val w = size.width.value.coerceAtLeast(40f)
    val h = size.height.value.coerceAtLeast(40f)
    val wide = kind.isWide(w, h)
    val base = kind.wide?.takeIf { wide } ?: kind.large?.takeIf { kind.isLarge(w, h) } ?: kind.base
    val styled = look?.let { WidgetLooks.entry(kind)?.takeIf { entry -> entry.styled }?.let { entry -> entry to it } }
    val radius = when {
        // «الزوايا» is in the iPhone's points, and the sheet is scaled as a whole.
        // WAQAR's own drawing keeps the phone's corners until they are changed.
        styled != null && !(styled.second.isWaqars && styled.second.style.radius == WidgetStyle().radius) ->
            styled.second.style.radius * minOf(w / base.first, h / base.second)
        Build.VERSION.SDK_INT < 31 -> 22f
        else -> context.resources.run { getDimension(android.R.dimen.system_app_widget_background_radius) / displayMetrics.density }
    }
    val faces = fonts ?: WidgetFonts(context).also { fonts = it }
    val own = look?.takeIf { it.isWaqars && WidgetLooks.entry(kind)?.waqar != null }
    // D270 «حجم النص» of WAQAR's own drawing: the whole of it is drawn on a smaller or a larger sheet.
    val k = (own?.style?.size ?: 100) / 100f
    val face = when (own?.style?.font) { "kufi" -> faces.kufi; "plex" -> android.graphics.Typeface.DEFAULT; else -> null }
    val painter = WidgetPainter(faces, w, h, base.first / k to base.second / k, pixelsPerDp, radius, face)
    val name = if (kind == WidgetKind.NAME_DAY) NameOfDay.of(context, snapshot, now) else null
    if (own != null) {
        // The words of WAQAR's drawing follow the ground: its dark colours on a dark one.
        val night = when (own.style.bg) { "sky" -> true; "solid" -> WidgetStyle.luminance(own.style.solid) <= 0.55; else -> dark }
        val picture = if (kind == WidgetKind.PANEL) panelPicture(context, snapshot?.panelWidget?.image) else null
        return WidgetDrawing(kind, snapshot, now, night, wide, painter, extras, picture, olive && own.style.bg == "waqar", name, own).draw()
    }
    val daily = if (kind == WidgetKind.DAILY_VERSE || kind == WidgetKind.HADITH_DAY) DayWords.of(context, kind, snapshot, now, dark, olive) else null
    if (styled != null) return StyledDrawing(styled.first, styled.second, snapshot, now, dark, wide, painter, faces, extras, name, daily).draw()
    // D293: with nothing saved, on their photo.
    if (daily != null) return StyledDrawing(WidgetLooks.entry(kind)!!, WidgetLook(), snapshot, now, dark, wide, painter, faces, extras, name, daily).draw()
    val photo = if (kind == WidgetKind.PANEL) panelPicture(context, snapshot?.panelWidget?.image) else null
    return WidgetDrawing(kind, snapshot, now, dark, wide, painter, extras, photo, olive, name).draw()
}

/** D243: the panel widget's picture, read once per file and kept small. */
private var panelPhoto: Pair<String, Bitmap>? = null

private fun panelPicture(context: Context, path: String?): Bitmap? {
    val file = PanelSettings.widgetImage(context, path) ?: return null
    val key = "${file.path}@${file.lastModified()}"
    panelPhoto?.let { (at, bitmap) -> if (at == key) return bitmap }
    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeFile(file.path, bounds)
    if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
    var sample = 1
    while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= 900) sample *= 2
    val bitmap = BitmapFactory.decodeFile(file.path, BitmapFactory.Options().apply { inSampleSize = sample }) ?: return null
    panelPhoto = key to bitmap
    return bitmap
}

private fun pictureViews(context: Context, looks: List<WidgetPicture>) = RemoteViews(context.packageName, R.layout.widget_picture).apply {
    if (Build.VERSION.SDK_INT >= 31) setIcon(R.id.widget_picture, "setImageIcon", Icon.createWithBitmap(looks.first().bitmap), Icon.createWithBitmap(looks.last().bitmap))
    else setImageViewBitmap(R.id.widget_picture, looks.first().bitmap)
    setContentDescription(R.id.widget_picture, looks.first().description)
}

private fun timeViews(context: Context, time: LiveTime, nightColor: Int) =
    RemoteViews(context.packageName, when (time.align) {
        Align.RIGHT -> R.layout.widget_time_right
        Align.CENTER -> R.layout.widget_time_center
        Align.LEFT -> R.layout.widget_time_left
    }).apply {
        setChronometer(R.id.widget_time, SystemClock.elapsedRealtime() + time.at.toEpochMilli() - System.currentTimeMillis(), null, true)
        setChronometerCountDown(R.id.widget_time, time.countsDown)
        setTextViewTextSize(R.id.widget_time, TypedValue.COMPLEX_UNIT_DIP, time.size)
        if (Build.VERSION.SDK_INT >= 31) setColorInt(R.id.widget_time, "setTextColor", time.color, nightColor) else setTextColor(R.id.widget_time, time.color)
    }

/** A tap that acts in the app and leaves the widget on the Home Screen (D238): counting a dhikr, or the recitation. */
class WidgetAction : ActionCallback {
    override suspend fun onAction(context: Context, glanceId: GlanceId, parameters: ActionParameters) {
        val command = parameters[COMMAND] ?: return
        Widgets.act(context.applicationContext, command)
    }

    companion object {
        val COMMAND = ActionParameters.Key<String>("waqar.widget.command")
    }
}
