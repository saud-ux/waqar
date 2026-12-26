package com.saudux.waqar.ui.umrah

import com.saudux.waqar.core.CountMode
import com.saudux.waqar.core.SaiCounter
import com.saudux.waqar.core.TawafCounter
import com.saudux.waqar.core.UmrahProgress
import com.saudux.waqar.core.UmrahRun
import com.saudux.waqar.core.UmrahStep
import com.saudux.waqar.core.tr

/* The words of the approved mockup (D228), shared by the screen and the lock-screen notification. */

internal val UmrahRun.isTawaf get() = progress.step == UmrahStep.TAWAF

/** The round being walked, 1…7 (7 when done). */
internal val UmrahRun.round: Int get() = counter?.let { if (it.done) UmrahProgress.ROUNDS else it.count + 1 } ?: (progress.currentRound ?: UmrahProgress.ROUNDS)

private val UmrahRun.toMarwa get() = (counter?.count ?: progress.saiRounds) % 2 == 0

internal fun UmrahRun.doneText() = if (isTawaf) tr("اكتمل الطواف") else tr("اكتمل السعي")

internal fun UmrahRun.headline(): String = when {
    counter?.done != false && progress.roundsComplete -> doneText()
    isTawaf -> tr("حول الكعبة")
    toMarwa -> tr("إلى المروة")
    else -> tr("إلى الصفا")
}

internal fun UmrahRun.question() = tr("أنهيت الشوط {}؟", (counter?.count ?: 0) + 1)

internal fun UmrahRun.questionHeader() = if (progress.mode == CountMode.CONFIRM) tr("أكّد الشوط") else tr("لم نتأكد من هذا الشوط")

internal fun UmrahRun.questionDetail(): String {
    val pending = counter?.pending ?: 0
    return when {
        pending == 2 -> tr("وبعده شوط آخر نسألك عنه")
        pending > 2 -> tr("وبعده {} نسألك عنها", pending - 1)
        !isTawaf -> if (toMarwa) tr("أي أنك وصلت المروة") else tr("أي أنك وصلت الصفا")
        else -> tr("أي أنك تجاوزت خط الحجر الأسود")
    }
}

internal fun signalWord(level: Int) = when (level) {
    0 -> tr("قوية")
    1 -> tr("متوسطة")
    else -> tr("ضعيفة")
}

/** The pill under the big number while the phone counts. */
internal fun UmrahRun.pill(signal: Int): String = when {
    progress.mode == CountMode.MANUAL -> when {
        isTawaf -> tr("اضغط عند إتمام الشوط")
        toMarwa -> tr("اضغط عند وصول المروة")
        else -> tr("اضغط عند وصول الصفا")
    }
    (counter as? TawafCounter)?.beforeFirstLine == true -> tr("العدّ يبدأ من خط الحجر الأسود")
    counter?.checking == true -> tr("جارٍ التأكد من الشوط…")
    progress.mode == CountMode.CONFIRM -> tr("ينبّهك عند انتهاء الشوط")
    else -> tr("يعدّ تلقائيًا · الإشارة {}", signalWord(signal))
}

/** The small words at the top of the lock-screen card. */
internal fun UmrahRun.signalLine(signal: Int): String = when {
    progress.mode == CountMode.MANUAL -> tr("أعدّ بنفسي")
    counter?.checking == true -> tr("جارٍ التأكد…")
    else -> tr("الإشارة {}", signalWord(signal))
}

internal fun UmrahRun.roundLine() = if (counter?.done == true || progress.roundsComplete) tr("7 أشواط") else tr("الشوط {} من 7", round)

internal val UmrahRun.asking get() = (counter?.pending ?: 0) > 0

internal val UmrahRun.saiCounter get() = counter as? SaiCounter

internal fun lateTitle() = tr("بدأت بعد خط الحجر الأسود")
internal fun lateDetail() = tr("هذا الشوط لا يُحسب، والعدّ يبدأ من خط الحجر الأسود القادم.")
