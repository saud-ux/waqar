import Foundation
import WaqarPresentationCore
import WaqarWords

/// The words of the approved mockup (D228), shared by the screen and the background notification.
/// Android has the same words in `UmrahWords.kt`.
enum WaqarUmrahWords {
    private static func digits(_ n: Int) -> String { WaqarArabic.digits(n) }

    private static func toMarwa(_ run: WaqarUmrahRun) -> Bool { (run.counter?.count ?? run.progress.saiRounds) % 2 == 0 }

    static func isTawaf(_ run: WaqarUmrahRun) -> Bool { run.progress.step == .tawaf }

    static func doneText(_ run: WaqarUmrahRun) -> String { isTawaf(run) ? tr("اكتمل الطواف") : tr("اكتمل السعي") }

    static func isDone(_ run: WaqarUmrahRun) -> Bool { run.counter?.done == true || run.progress.roundsComplete }

    static func headline(_ run: WaqarUmrahRun) -> String {
        if isDone(run) { return doneText(run) }
        if isTawaf(run) { return tr("حول الكعبة") }
        return toMarwa(run) ? tr("إلى المروة") : tr("إلى الصفا")
    }

    static func question(_ run: WaqarUmrahRun) -> String { tr("أنهيت الشوط {}؟", digits((run.counter?.count ?? 0) + 1)) }

    static func questionHeader(_ run: WaqarUmrahRun) -> String {
        run.progress.mode == .confirm ? tr("أكّد الشوط") : tr("لم نتأكد من هذا الشوط")
    }

    static func questionDetail(_ run: WaqarUmrahRun) -> String {
        let pending = run.counter?.pending ?? 0
        if pending == 2 { return tr("وبعده شوط آخر نسألك عنه") }
        if pending > 2 { return tr("وبعده {} نسألك عنها", digits(pending - 1)) }
        if !isTawaf(run) { return toMarwa(run) ? tr("أي أنك وصلت المروة") : tr("أي أنك وصلت الصفا") }
        return tr("أي أنك تجاوزت خط الحجر الأسود")
    }

    static func signalWord(_ level: Int) -> String {
        switch level {
        case 0: return tr("قوية")
        case 1: return tr("متوسطة")
        default: return tr("ضعيفة")
        }
    }

    /// The pill under the big number while the phone counts.
    static func pill(_ run: WaqarUmrahRun, signal: Int) -> String {
        if run.progress.mode == .manual {
            if isTawaf(run) { return tr("اضغط عند إتمام الشوط") }
            return toMarwa(run) ? tr("اضغط عند وصول المروة") : tr("اضغط عند وصول الصفا")
        }
        if (run.counter as? WaqarTawafCounter)?.beforeFirstLine == true { return tr("العدّ يبدأ من خط الحجر الأسود") }
        if run.counter?.checking == true { return tr("يتأكد من الشوط…") }
        if run.progress.mode == .confirm { return tr("ينبهك إذا انتهى الشوط") }
        return tr("يعدّ تلقائيًا · الإشارة {}", signalWord(signal))
    }

    static func roundLine(_ run: WaqarUmrahRun) -> String {
        isDone(run) ? tr("7 أشواط") : tr("الشوط {} من 7", digits(run.round))
    }

    static var lateTitle: String { tr("بدأت بعد خط الحجر الأسود") }
    static var lateDetail: String { tr("هذا الشوط لا يُحسب، والعدّ يبدأ من خط الحجر الأسود القادم.") }

    static func modeTitle(_ mode: WaqarCountMode) -> String {
        switch mode {
        case .auto: return tr("يعدّ تلقائيًا")
        case .confirm: return tr("أكّد كل شوط بضغطة")
        case .manual: return tr("أعدّ بنفسي")
        }
    }

    static func modeDetail(_ mode: WaqarCountMode) -> String {
        switch mode {
        case .auto: return tr("وإذا شك يسألك")
        case .confirm: return tr("ينبهك وأنت تؤكد، وهذا الأضمن")
        case .manual: return tr("كما هو الآن، بدون موقع")
        }
    }
}
