package com.saudux.waqar.widget

import android.content.Context
import com.saudux.waqar.core.WidgetCatalog
import com.saudux.waqar.core.WidgetEntry
import com.saudux.waqar.core.WidgetLook
import com.saudux.waqar.core.WidgetReady
import com.saudux.waqar.core.WidgetStyles
import com.saudux.waqar.waqar

/**
 * D260: the looks chosen in «الويدجت», one per kind (both sizes of a kind, and the same widget placed twice, share
 * it), in Prefs "waqar.widget.styles.v1". All 21 are drawn with theirs: the eight prayer widgets since phase 1,
 * the other thirteen since phase 2.
 */
internal object WidgetLooks {
    fun entry(kind: WidgetKind): WidgetEntry? = WidgetCatalog.ofKind(kind.name)
    fun kind(entry: WidgetEntry): WidgetKind? = WidgetKind.entries.firstOrNull { it.name == entry.kind }

    private var memo: Pair<String, Map<String, WidgetLook>>? = null

    /** Every saved look; read in a widget's composition, so a change draws it again. */
    fun saved(context: Context): Map<String, WidgetLook> {
        val text = context.waqar.prefs.widgetStyles.value
        memo?.let { (at, looks) -> if (at == text) return looks }
        return WidgetStyles.parse(text).also { memo = text to it }
    }

    /** The look [kind] is drawn with, or null to draw it as before (nothing saved, or not styled yet). */
    fun of(context: Context, kind: WidgetKind): WidgetLook? {
        val entry = entry(kind)?.takeIf { it.styled } ?: return null
        return saved(context)[entry.id]
    }

    /** D269 «تصميمي»: the last look the person made of [entry], also while a ready one is shown. */
    fun mine(context: Context, entry: WidgetEntry): WidgetLook? = WidgetStyles.parse(context.waqar.prefs.widgetMine.value)[entry.id]

    /** «تراجع» puts «تصميمي» back too. */
    fun keepMine(context: Context, entry: WidgetEntry, look: WidgetLook?) {
        val prefs = context.waqar.prefs
        prefs.widgetMine.value = if (look != null) WidgetStyles.with(prefs.widgetMine.value, entry.id, look) else WidgetStyles.without(prefs.widgetMine.value, entry.id)
    }

    /** Saves at once (the editor has no «حفظ») and draws only that kind's widgets again. */
    fun save(context: Context, entry: WidgetEntry, look: WidgetLook) {
        val prefs = context.waqar.prefs
        prefs.widgetStyles.value = WidgetStyles.with(prefs.widgetStyles.value, entry.id, look)
        if (WidgetReady.of(entry, look) == null) prefs.widgetMine.value = WidgetStyles.with(prefs.widgetMine.value, entry.id, look)
        kind(entry)?.let { Widgets.restyled(context, it) }
    }

    /**
     * «تراجع» back to before anything was saved, or «أعِد الشكل الأصلي»: the kind is drawn as it was before again.
     * Draws the kind again only when something was saved.
     */
    fun forget(context: Context, entry: WidgetEntry) {
        val prefs = context.waqar.prefs
        val before = prefs.widgetStyles.value
        val after = WidgetStyles.without(before, entry.id)
        if (after == before) return
        prefs.widgetStyles.value = after
        kind(entry)?.let { Widgets.restyled(context, it) }
    }
}
