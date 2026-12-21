package com.saudux.waqar.ui.ramadan

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Bedtime
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Ramadan
import com.saudux.waqar.core.tr
import com.saudux.waqar.ui.CountdownText
import com.saudux.waqar.ui.Horizon
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.aheadChevron
import com.saudux.waqar.ui.calendar.brandNumbers
import com.saudux.waqar.ui.home.softShadow
import com.saudux.waqar.ui.hex
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar

/**
 * Home in Ramadan (D30): the fast's countdown over a night sky, leading to the Ramadan screen. Draws
 * nothing outside the month. [previewDay] shows a chosen Ramadan day, for tests and pictures only.
 */
@Composable
fun RamadanHomeCard(previewDay: Int? = null) {
    val session = LocalContext.current.waqar.session
    val router = LocalRouter.current
    val now by rememberNow()
    val day = previewDay ?: Ramadan.day(now, session.zone)?.day ?: return
    val phase = Ramadan.phase(now, session.days)
    val shape = RoundedCornerShape(26.dp)
    val gold = hex(0xE3C995)
    Row(
        Modifier.fillMaxWidth().softShadow(shape, hex(0x0E2621).copy(alpha = 0.22f), 14.dp, 8.dp).clip(shape)
            .drawBehind {
                drawRect(Brush.radialGradient(0.024f to hex(0x2B4E66), 0.512f to hex(0x14283A), 1f to hex(0x0D1B28),
                    center = Offset(size.width * 0.85f, 0f), radius = 420.dp.toPx()))
                for (star in cardStars) drawCircle(Color.White.copy(alpha = 0.6f), 0.8.dp.toPx(), Offset(star.x * size.width, star.y * size.height))
            }
            .clickable(onClickLabel = tr("يفتح صفحة رمضان"), role = Role.Button) { router.push(Screen.Ramadan) }
            .padding(16.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Icon(Icons.Rounded.Bedtime, null, Modifier.size(26.dp), tint = gold)
        Column(Modifier.weight(1f), Arrangement.spacedBy(2.dp)) {
            Text(tr("رمضان · اليوم {}", day), style = Type.caption.semibold(), color = gold)
            if (phase == null) Text(tr("حدّد موقعك لعدّاد الإفطار"), style = Type.subheadline, color = Horizon.onHero)
            else {
                CountdownText(phase.target, brandNumbers(26, FontWeight.Bold), Horizon.onHero)
                Text(phase.kind.countdownLabel, style = Type.caption, color = Horizon.onHero.copy(alpha = 0.9f))
            }
        }
        Icon(aheadChevron, null, Modifier.size(20.dp), tint = Horizon.onHero.copy(alpha = 0.7f))
    }
}

/** The iPhone's 26 stars, from the same number sequence, as fractions of the card. */
private val cardStars: List<Offset> = buildList {
    var seed = 0xA11AuL
    fun next(): Float {
        seed = seed * 6364136223846793005uL + 1442695040888963407uL
        return ((seed shr 33) and 0xFFFFuL).toFloat() / 65535
    }
    repeat(26) { add(Offset(next(), next() * 0.7f)) }
}
