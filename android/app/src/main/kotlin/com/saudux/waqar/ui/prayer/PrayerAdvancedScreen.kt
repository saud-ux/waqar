package com.saudux.waqar.ui.prayer

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.provider.Settings
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AccountBalance
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ErrorOutline
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.NightsStay
import androidx.compose.material.icons.rounded.PanTool
import androidx.compose.material.icons.rounded.Public
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material.icons.rounded.WbSunny
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.AsrMethod
import com.saudux.waqar.core.CalcMethod
import com.saudux.waqar.core.HighLatitude
import com.saudux.waqar.core.MethodPolicy
import com.saudux.waqar.core.MethodResolution
import com.saudux.waqar.core.MethodResolution.Source
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.ui.LocalRouter
import com.saudux.waqar.ui.PrimaryButton
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.Type
import com.saudux.waqar.ui.WaqarPage
import com.saudux.waqar.ui.WaqarPalette
import com.saudux.waqar.ui.WaqarSurface
import com.saudux.waqar.ui.WaqarTopBar
import com.saudux.waqar.ui.semibold
import com.saudux.waqar.waqar

/** The three lists that open over «إعدادات متقدمة», as the iPhone's pickers do. */
private enum class Choice(private val arabic: String) {
    METHOD("طريقة الحساب"), ASR("حساب وقت العصر"), HIGH_LATITUDE("خطوط العرض العليا");

    val title get() = tr(arabic)
}

private val AUTOMATIC_METHOD: String get() = tr("تلقائي (أم القرى داخل المملكة)")

@Composable
fun PrayerAdvancedScreen() {
    val session = LocalContext.current.waqar.session
    val places = rememberSaveableStateHolder()
    var open by rememberSaveable { mutableStateOf<Choice?>(null) }
    val close = { open = null }
    BackHandler(open != null, close)
    AnimatedContent(
        open, label = "choice",
        transitionSpec = {
            // Right to left, so a new page comes from the left.
            val from = if (targetState != null) -1 else 1
            (slideInHorizontally(tween(280)) { from * it / 4 } + fadeIn(tween(220))) togetherWith
                (slideOutHorizontally(tween(280)) { -from * it / 8 } + fadeOut(tween(160)))
        },
    ) { choice ->
        // The page keeps its scroll place while a list is open.
        places.SaveableStateProvider(choice?.name ?: "page") {
            when (choice) {
                null -> AdvancedPage(session) { open = it }
                Choice.METHOD -> ChoicePage(
                    choice.title, listOf(null to AUTOMATIC_METHOD) + CalcMethod.entries.map { it to methodLabel(it, session) },
                    session.calculation.method, close, session::setCalculationMethod,
                )
                Choice.ASR -> ChoicePage(choice.title, AsrMethod.entries.map { it to it.title }, session.calculation.asr, close, session::setAsrMethod)
                Choice.HIGH_LATITUDE -> ChoicePage(choice.title, HighLatitude.entries.map { it to it.title }, session.calculation.highLatitude, close, session::setHighLatitude)
            }
        }
    }
}

@Composable
private fun AdvancedPage(session: WaqarSession, onOpen: (Choice) -> Unit) {
    val router = LocalRouter.current
    val settings = session.calculation
    WaqarPage(tr("إعدادات متقدمة")) {
        InfoPanel(tr("إعدادات متقدمة"), tr("اختر طريقة حساب المواقيت ووقت العصر، وخصّص الحساب في خطوط العرض العليا، وحدّد مواعيد الإقامة لمسجدك عند الحاجة."), Icons.Rounded.Tune)

        Heading(tr("طريقة حساب المواقيت"))
        Card(20.dp) {
            ChoiceRow(Icons.Rounded.Tune, Choice.METHOD.title, settings.method?.let { methodLabel(it, session) } ?: AUTOMATIC_METHOD) { onOpen(Choice.METHOD) }
            HorizontalDivider(Modifier.padding(horizontal = 16.dp), color = WaqarPalette.sand.copy(alpha = 0.35f))
            ChoiceRow(Icons.Rounded.WbSunny, Choice.ASR.title, settings.asr.title) { onOpen(Choice.ASR) }
        }
        Text(methodExplanation(session.method), style = Type.caption, color = WaqarPalette.muted)

        Heading(tr("حساب الفجر والعشاء"))
        Card(19.dp) {
            ChoiceRow(Icons.Rounded.Public, Choice.HIGH_LATITUDE.title, settings.highLatitude.title) { onOpen(Choice.HIGH_LATITUDE) }
            // This method has its own rule for each season and ignores the choice above, so the page says so.
            val ownRule = (session.method as? MethodResolution.Resolved)?.method == CalcMethod.MOONSIGHTING_COMMITTEE
            Text(
                if (ownRule) tr("طريقة لجنة رؤية الهلال لها تقديرها الخاص للفجر والعشاء حسب الفصل، فلا يغيّرها هذا الخيار.")
                else tr("يُستخدم هذا التقدير فقط عندما لا يمكن حساب الشفق بصورة معتادة."),
                Modifier.padding(start = 16.dp, end = 16.dp, bottom = 16.dp), style = Type.caption, color = WaqarPalette.muted,
            )
        }
        if (session.highLatitudeApproximation) InfoPanel(tr("حساب تقريبي مستخدم اليوم"), tr("الفجر أو العشاء مقدّر بسبب خط العرض الحالي؛ راجع الطريقة المستخدمة."))
        if (session.ramadanIshaRule) InfoPanel(tr("قاعدة العشاء في رمضان"), tr("طبّقت طريقة الحساب المختارة قاعدتها الخاصة للعشاء في رمضان."))

        Heading(tr("إقامة الصلاة"))
        RouteRow(tr("مواعيد الإقامة"), tr("اضبط موعدًا مستقلًا لكل صلاة حسب مسجدك"), Icons.Rounded.AccountBalance) { router.push(Screen.IqamaSettings) }
        InfoPanel(tr("تنبيه مهم"), tr("لا يفترض وقار توقيت الإقامة لأي مسجد. تبقى جميع قواعد الإقامة غير مفعّلة حتى تضبطها بنفسك."), Icons.Rounded.ErrorOutline)
    }
}

private fun methodLabel(method: CalcMethod, session: WaqarSession): String {
    val country = session.place?.countryCode
    // A NeedsUserChoice with no suggestion stays without one, as on the iPhone.
    val resolution = session.method
    val suggested = if (resolution is MethodResolution.NeedsUserChoice) resolution.suggested else MethodPolicy.suggested(country)
    return if (method == suggested && country?.uppercase() != "SA") tr("{} — مقترحة لبلدك", method.title) else method.title
}

private fun methodExplanation(resolution: MethodResolution): String = when (resolution) {
    is MethodResolution.Resolved -> {
        val name = resolution.method.title
        when (resolution.source) {
            Source.SAUDI_DEFAULT -> tr("داخل المملكة تُستخدم {} تلقائيًا، ويمكنك تغييرها.", name)
            Source.USER_CHOICE -> tr("الطريقة المحفوظة: {}.", name)
            Source.MOROCCO_DEFAULT -> tr("داخل المغرب تُستخدم طريقة {} تلقائيًا، ويمكنك تغييرها.", name)
            Source.UK_DEFAULT -> tr("داخل المملكة المتحدة تُستخدم طريقة {} تلقائيًا، وهي الأقرب لجدول لندن الموحّد، ويمكنك تغييرها.", name)
        }
    }
    is MethodResolution.NeedsUserChoice -> tr("خارج المملكة لا يفترض وقار طريقة حساب؛ اختر طريقة معتمدة لبلدك.")
}

/** One list of choices; a tap saves and goes back. */
@Composable
private fun <T> ChoicePage(title: String, options: List<Pair<T, String>>, selected: T, onBack: () -> Unit, onChoose: (T) -> Unit) =
    Column(Modifier.fillMaxSize().background(WaqarPalette.ivory)) {
        WaqarTopBar(title, onBack = onBack)
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 28.dp)) {
            Card(20.dp) {
                options.forEachIndexed { index, (value, label) ->
                    if (index > 0) HorizontalDivider(Modifier.padding(start = 16.dp), color = WaqarPalette.sand.copy(alpha = 0.35f))
                    Row(
                        Modifier.fillMaxWidth().selectable(value == selected, role = Role.RadioButton) { onChoose(value); onBack() }
                            .heightIn(min = 50.dp).padding(horizontal = 16.dp, vertical = 10.dp),
                        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
                    ) {
                        Text(label, Modifier.weight(1f), style = Type.body, color = WaqarPalette.ink)
                        if (value == selected) Icon(Icons.Rounded.Check, null, tint = WaqarPalette.forest)
                    }
                }
            }
        }
    }

@Composable
private fun Heading(title: String) = Text(title, Modifier.semantics { heading() }, style = Type.headline, color = WaqarPalette.ink)

@Composable
private fun Card(radius: Dp, content: @Composable () -> Unit) =
    Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(radius)).background(WaqarPalette.cream)) { content() }

@Composable
private fun ChoiceRow(icon: ImageVector, title: String, value: String, onClick: () -> Unit) = Row(
    Modifier.fillMaxWidth().clickable(role = Role.Button, onClick = onClick).padding(16.dp), Arrangement.spacedBy(10.dp), Alignment.CenterVertically,
) {
    Icon(icon, null, Modifier.size(22.dp), tint = WaqarPalette.forest)
    Text(title, Modifier.weight(1.15f), style = Type.body, color = WaqarPalette.ink)
    Text(value, Modifier.weight(1f), style = Type.subheadline, color = WaqarPalette.muted, textAlign = TextAlign.End)
    Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, Modifier.size(20.dp), tint = WaqarPalette.muted)
}

/** `PrayerSettingsRouteRow` */
@Composable
private fun RouteRow(title: String, detail: String, icon: ImageVector, onClick: () -> Unit) {
    val shape = RoundedCornerShape(17.dp)
    Row(
        Modifier.fillMaxWidth().clip(shape).background(WaqarPalette.cream).border(0.8.dp, WaqarPalette.sand.copy(alpha = 0.3f), shape)
            .clickable(role = Role.Button, onClick = onClick).padding(12.dp),
        Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
    ) {
        Box(Modifier.size(40.dp).background(WaqarPalette.sageSoft, RoundedCornerShape(12.dp)), Alignment.Center) {
            Icon(icon, null, Modifier.size(22.dp), tint = WaqarPalette.forest)
        }
        Column(Modifier.weight(1f), Arrangement.spacedBy(4.dp)) {
            Text(title, style = Type.subheadline.semibold(), color = WaqarPalette.ink)
            Text(detail, style = Type.caption, color = WaqarPalette.muted)
        }
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, Modifier.size(20.dp), tint = WaqarPalette.muted)
    }
}

/** `PrayerSettingsInfoPanel` */
@Composable
private fun InfoPanel(title: String, body: String, icon: ImageVector = Icons.Rounded.Info) = Row(
    Modifier.fillMaxWidth().background(WaqarPalette.sageSoft.copy(alpha = 0.6f), RoundedCornerShape(18.dp)).padding(16.dp), Arrangement.spacedBy(10.dp),
) {
    Icon(icon, null, Modifier.size(22.dp), tint = WaqarPalette.forest)
    Column(Modifier.weight(1f), Arrangement.spacedBy(6.dp)) {
        Text(title, style = Type.subheadline.semibold(), color = WaqarPalette.ink)
        Text(body, style = Type.caption, color = WaqarPalette.muted)
    }
}

/** The iPhone's Focus guide, for Android's «عدم الإزعاج». It explains and opens the settings; WAQAR never switches it. */
@Composable
fun FocusGuideScreen() {
    val context = LocalContext.current
    WaqarPage(tr("وضع عدم الإزعاج")) {
        InfoPanel(tr("الهدوء وقت الصلاة"), tr("يمكنك استخدام وضع «عدم الإزعاج» في جوالك لتقليل الإشعارات غير الضرورية أثناء الصلاة."), Icons.Rounded.NightsStay)
        WaqarSurface {
            Column(verticalArrangement = Arrangement.spacedBy(13.dp)) {
                Heading(tr("ضبط «عدم الإزعاج» في أندرويد"))
                listOf(
                    tr("افتح الإعدادات في جوالك، ثم «عدم الإزعاج»."),
                    tr("أنشئ جدولًا أو وضعًا مخصصًا للصلاة وحدد التطبيقات المسموح بها."),
                    tr("اضبط تشغيله من إعدادات الجوال حسب ما يناسبك."),
                ).forEachIndexed { index, step ->
                    Row(Modifier.semantics(mergeDescendants = true) {}, Arrangement.spacedBy(10.dp)) {
                        Box(Modifier.size(22.dp).border(1.5.dp, WaqarPalette.muted, CircleShape), Alignment.Center) {
                            Text("${index + 1}", style = Type.caption2.semibold(), color = WaqarPalette.muted)
                        }
                        Text(step, Modifier.weight(1f), style = Type.subheadline, color = WaqarPalette.muted)
                    }
                }
                PrimaryButton(tr("فتح إعدادات «عدم الإزعاج»"), Modifier.fillMaxWidth(), icon = Icons.Rounded.Settings) { openDoNotDisturb(context) }
            }
        }
        InfoPanel(tr("الأذان أثناء «عدم الإزعاج»"), tr("قد لا تسمع أذان وقار وتنبيهاته إذا كان «عدم الإزعاج» شغّالًا، إلا إذا أضفت وقار إلى التطبيقات المسموح بها."))
        InfoPanel(tr("لا يوجد تبديل وهمي"), tr("وقار لا يشغّل وضع «عدم الإزعاج» في جوالك ولا يوقفه، ولا يطلب صلاحية ذلك. الإرشادات هنا فقط."), Icons.Rounded.PanTool)
    }
}

/** The first page has no public name in Android but nearly every phone has it; the others are close to it. */
private fun openDoNotDisturb(context: Context) {
    for (page in listOf("android.settings.ZEN_MODE_SETTINGS", Settings.ACTION_ZEN_MODE_PRIORITY_SETTINGS, Settings.ACTION_SOUND_SETTINGS)) {
        try { return context.startActivity(Intent(page)) } catch (_: ActivityNotFoundException) {} catch (_: SecurityException) {}
    }
}
