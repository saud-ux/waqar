import SwiftUI
import WaqarAdhkarCore
import WaqarPrayerCore
import WaqarPresentationCore

/// The Hijri date on «المزيد» as a calendar leaf (D25, 2026-11-03), combining options «مع المواقيت» and
/// «الوجهين» of the [leaf demo](https://claude.ai/artifact/HPVYbGNFerfDPft9AGXMBo):
/// - front: weekday, Gregorian date, the large Hijri day, month and year, an occasion / white-days /
///   leaves-left tag, and that day's six times computed for the user's place (never invented);
/// - back («اقلب»): «ذكر اليوم» from the approved Hisn al-Muslim data (D16).
/// Swiping sideways or the arrows turn the days (a forward turn tears the leaf off, following the
/// finger while it drags); tapping the leaf
/// or «التقويم» opens the full calendar. Reduce Motion turns the tear and the flip into plain changes.
struct WaqarCalendarLeaf: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var offset = 0
    @State private var forward = true
    /// Bumped at the moment the leaf comes free, for a firmer tap than the page turn.
    @State private var ripTick = 0
    /// How far the top leaf is torn, 0…1 (owner, 2026-11-04: it follows the finger). A drag moves
    /// it up to 0.6 (fold and rip); releasing past 0.3, the button and VoiceOver run it to 1.
    @State private var tear: Double = 0
    @State private var tearing = false
    /// Steps of the rip under the finger, for small ticks while the perforation gives way.
    @State private var ripStep = 0
    @State private var showBack = false
    @State private var angle: Double = 0
    @State private var openCalendar = false
    /// The appearance around the leaf; the paper itself always reads as paper (D31).
    @Environment(\.colorScheme) private var scheme
    /// Re-renders the leaf when the Hijri correction changes (D29).
    @AppStorage(WaqarHijriCalendar.offsetKey) private var hijriOffset = 0

    private typealias P = WaqarHorizonPalette
    private static let paper = Color(hex: 0xFFFDF6)
    private static let paperEdge = Color(hex: 0xF1EADA)
    private static let paperEdge2 = Color(hex: 0xE9E0CB)
    private static let rule = Color(hex: 0xE2D6BD)
    private static let goldInk = Color(hex: 0x8A6A2F)
    private static let deep = Color(hex: 0x173B32)

    var body: some View {
        let model = WaqarHijriCalendar(timeZone: session.currentTimeZone, dayOffset: hijriOffset)
        let today = model.day(.now)
        let day = model.day(model.calendar.date(byAdding: .day, value: offset, to: today.date) ?? today.date)
        let left = model.month(containing: day.date).days.count - day.day
        VStack(spacing: 0) {
            header(model, day)
            // Ragged remains of the leaves already torn off, under the rings.
            WaqarLeafStub()
                .fill(Self.paper)
                .shadow(color: Self.rule, radius: 0, y: 1)
                .frame(height: 12)
                .padding(.horizontal, 2)
                .padding(.top, -4)
                .padding(.bottom, -8)
                .environment(\.layoutDirection, .leftToRight)
                .brightness(scheme == .dark ? -0.08 : 0)
                .zIndex(2)
                .accessibilityHidden(true)
            ZStack(alignment: .top) {
                // Tomorrow's leaf shows underneath while today's is being torn.
                if tear > 0, offset < 400 {
                    let next = model.day(model.calendar.date(byAdding: .day, value: offset + 1, to: today.date) ?? day.date)
                    paper(front(model, next, left: model.month(containing: next.date).days.count - next.day))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                leaf(model, day, left: left)
                    .modifier(WaqarTearEffect(progress: tear))
                    .id(offset)
                    .zIndex(Double(-offset))
                    .transition(forward ? AnyTransition.identity : AnyTransition.waqarDrop)
            }
            .padding(.bottom, CGFloat(Self.edges(left)) * 5)
            .background(alignment: .bottom) { thickness(left) }
            .padding(.top, -4)
            .zIndex(1)
            controls
                .padding(.top, 12)
        }
        .navigationDestination(isPresented: $openCalendar) { WaqarHijriCalendarView() }
        .sensoryFeedback(.selection, trigger: offset)
        .sensoryFeedback(.impact(flexibility: .rigid, intensity: 0.9), trigger: ripTick)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: ripStep)
        .onChange(of: tear) { old, new in
            guard !tearing else { return }
            if old < 0.55 && new >= 0.55 { ripTick += 1 }
            let step = new > 0.22 && new < 0.55 ? Int((new - 0.22) / 0.055) + 1 : 0
            if step != 0 && step != ripStep { ripStep = step }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: showBack)
    }

    // MARK: - Parts

    private func header(_ model: WaqarHijriCalendar, _ day: WaqarHijriCalendar.Day) -> some View {
        HStack {
            Text("\(model.monthName(day)) \(WaqarArabic.digits(day.year)) هـ")
                .font(.headline.weight(.bold))
            Spacer(minLength: 8)
            Button { openCalendar = true } label: {
                Label("التقويم", systemImage: "calendar")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(P.onHero.opacity(0.14), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("التقويم الهجري")
            .accessibilityHint("يفتح الشهر كاملًا والمناسبات القادمة")
            .accessibilityIdentifier("more.hijriCalendar")
        }
        .foregroundStyle(P.onHero)
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 20)
        .background(
            LinearGradient(colors: [P.heroTop, P.heroBottom], startPoint: .top, endPoint: .bottom),
            in: UnevenRoundedRectangle(topLeadingRadius: 22, bottomLeadingRadius: 6, bottomTrailingRadius: 6,
                                       topTrailingRadius: 22, style: .continuous))
        .overlay(alignment: .bottom) { rings }
        .shadow(color: Self.deep.opacity(0.25), radius: 6, y: 3)
        .zIndex(2)
    }

    /// Five binding rings across the header's lower edge.
    private var rings: some View {
        HStack {
            ForEach(0..<5, id: \.self) { _ in
                Capsule()
                    .fill(LinearGradient(colors: [Color(hex: 0x9AA39F), Color(hex: 0xF2F4F3), Color(hex: 0x8C9590)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: 9, height: 20)
                    .shadow(color: .black.opacity(0.3), radius: 1, y: 1)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 28)
        .offset(y: 10)
        .accessibilityHidden(true)
    }

    private func leaf(_ model: WaqarHijriCalendar, _ day: WaqarHijriCalendar.Day, left: Int) -> some View {
        paper(ZStack {
            front(model, day, left: left)
                .opacity(showBack ? 0 : 1)
                .accessibilityHidden(showBack)
            back(day)
                .opacity(showBack ? 1 : 0)
                .accessibilityHidden(!showBack)
        })
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
        .contentShape(Rectangle())
        .onTapGesture { if !showBack && tear == 0 { openCalendar = true } }
        .simultaneousGesture(
            // 24 pt, as before: a shorter distance takes the drag from the «المزيد» scroll view, which
            // then stops scrolling (UI tests: More buttons out of reach, PR #31).
            DragGesture(minimumDistance: 24, coordinateSpace: .global)
                .onChanged { value in
                    guard !reduceMotion, !tearing, offset < 400 else { return }
                    let dx = value.translation.width, dy = value.translation.height
                    // A drag to the right tears the leaf, like turning the page of an Arabic book.
                    if dx > 0 && abs(dx) > abs(dy) {
                        if tear == 0 { showBack = false; angle = 0 }
                        // Starts from the recognition distance so the leaf does not jump.
                        tear = min(0.6, Double(max(0, dx - 20)) / 300)
                    } else if tear > 0 {
                        tear = 0
                    }
                }
                .onEnded { value in
                    let dx = value.translation.width, dy = value.translation.height
                    if tear > 0 {
                        let flick = value.predictedEndTranslation.width - dx > 120
                        if tear >= 0.3 || flick {
                            completeTear()
                        } else {
                            withAnimation(.spring(duration: 0.25)) { tear = 0 }
                        }
                        return
                    }
                    guard abs(dx) > 40, abs(dx) > abs(dy) * 1.5 else { return }
                    turn(dx > 0 ? 1 : -1)
                })
    }

    /// The paper of a leaf: padding, cream background, shadow, kept light in dark mode.
    private func paper<Content: View>(_ content: Content) -> some View {
        content
        .padding(.horizontal, 18)
        .padding(.top, 22)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .background(Self.paper, in: UnevenRoundedRectangle(topLeadingRadius: 4, bottomLeadingRadius: 20,
                                                           bottomTrailingRadius: 20, topTrailingRadius: 4,
                                                           style: .continuous))
        .shadow(color: Color(hex: 0x3C280A).opacity(0.10), radius: 8, y: 4)
        // D31: the leaf stays cream paper in dark mode, a little dimmer so it does not glare at night.
        .environment(\.colorScheme, .light)
        .brightness(scheme == .dark ? -0.08 : 0)
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection) {
        switch direction {
        case .increment: turn(1)
        case .decrement: turn(-1)
        @unknown default: break
        }
    }

    private func front(_ model: WaqarHijriCalendar, _ day: WaqarHijriCalendar.Day, left: Int) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                Text(model.weekdayName(day.date))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(P.gold)
                Spacer(minLength: 8)
                VStack(spacing: 0) {
                    Text(WaqarArabic.digits(day.gregorianDay))
                        .font(WaqarBrandFont.numbers(size: 22, relativeTo: .title3, weight: .bold, fallback: .title3.weight(.bold)))
                    Text(model.gregorianMonthYear(day))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color(hex: 0x7D6A4A))
                }
                .foregroundStyle(Color(hex: 0x43574F))
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(Color(hex: 0xFFFBF0), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(hex: 0xD9CBB0), lineWidth: 1.5))
            }
            Text(WaqarArabic.digits(day.day))
                .font(WaqarBrandFont.numbers(size: 96, relativeTo: .largeTitle, weight: .bold,
                                             fallback: .system(size: 96, weight: .heavy, design: .rounded)))
                .foregroundStyle(day.occasion == nil ? Self.deep : Self.goldInk)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.top, -8)
            Text("\(model.monthName(day)) \(WaqarArabic.digits(day.year)) هـ")
                .font(.headline.weight(.bold))
            tag(day, left: left, month: model.monthName(day))
                .padding(.top, 10)
            times(day)
                .padding(.top, 12)
        }
        .foregroundStyle(P.ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.fullText(day))
        .accessibilityValue(accessibilitySummary(model, day, left: left))
        .accessibilityHint("اسحب لأعلى أو لأسفل لتغيير اليوم")
        .accessibilityAdjustableAction(adjust)
    }

    private func tag(_ day: WaqarHijriCalendar.Day, left: Int, month: String) -> some View {
        let style: (text: String, symbol: String?, fill: Color, ink: Color)
        if let occasion = day.occasion {
            style = (occasion, "sparkles", Color(hex: 0xF3E6C8), Color(hex: 0x6E5126))
        } else if day.isWhiteDay {
            style = ("من الأيام البيض", "moon.fill", Color(hex: 0xF1ECDD), Color(hex: 0x6E5E3A))
        } else if offset == 0 {
            style = (Self.leavesLeft(left, month: month), nil, Color(hex: 0xEEF3F0), P.muted)
        } else {
            style = (Self.relative(offset), nil, Color(hex: 0xEEF3F0), P.muted)
        }
        let (text, symbol, fill, ink) = style
        return HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).imageScale(.small) }
            Text(text)
        }
        .font(.footnote.weight(.bold))
        .foregroundStyle(ink)
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(fill, in: Capsule())
    }

    /// The day's six times for the user's place. Without a place or method nothing is invented.
    @ViewBuilder
    private func times(_ day: WaqarHijriCalendar.Day) -> some View {
        let zone = session.currentTimeZone
        let prayerDay = session.prayerDay(on: day.date)
        VStack(spacing: 8) {
            Color.clear
                .frame(height: 1)
                .overlay(Line().stroke(Self.rule, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])))
            if let prayerDay {
                let next = session.upcoming.flatMap {
                    WaqarPrayerDay.dayString(for: $0.time, timeZone: zone) == prayerDay.localDay ? $0.prayer : nil
                }
                let entries = WaqarDayTimeEntry.entries(day: prayerDay, next: next, performed: { _ in false })
                HStack(spacing: 2) {
                    ForEach(entries) { entry in
                        VStack(spacing: 1) {
                            Text(entry.name).font(.caption2)
                            Text(entry.time.map { Self.clock($0, zone) } ?? "—")
                                .font(WaqarBrandFont.numbers(size: 13, relativeTo: .caption, weight: .medium,
                                                             fallback: .caption.weight(.semibold)))
                        }
                        .foregroundStyle(entry.isNext ? P.onAccent : Color(hex: 0x2A3B34))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(entry.isNext ? P.accent : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            } else {
                Text("حدّد موقعك أو مدينتك لتظهر مواقيت اليوم هنا.")
                    .font(.caption)
                    .foregroundStyle(P.muted)
                    .frame(minHeight: 40)
            }
        }
    }

    private func back(_ day: WaqarHijriCalendar.Day) -> some View {
        let dhikr = WaqarDailyDhikr.text(for: day, in: WaqarContentCatalogs.sharedAdhkar)
        return VStack(spacing: 12) {
            Text("ذكر اليوم")
                .font(.caption.weight(.bold))
                .foregroundStyle(P.gold)
            Text(dhikr ?? "أذكار اليوم في تبويب الأذكار.")
                .font(.title3.weight(.semibold))
                .lineSpacing(8)
                .multilineTextAlignment(.center)
                .foregroundStyle(Self.deep)
                .fixedSize(horizontal: false, vertical: true)
            Text("من حصن المسلم")
                .font(.caption)
                .foregroundStyle(P.muted)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("more.dailyDhikr")
    }

    /// Leaves left in the month, drawn as one or two paper edges under the leaf.
    private static func edges(_ left: Int) -> Int { left > 3 ? 2 : (left > 0 ? 1 : 0) }

    private func thickness(_ left: Int) -> some View {
        ZStack(alignment: .bottom) {
            if Self.edges(left) == 2 {
                UnevenRoundedRectangle(bottomLeadingRadius: 18, bottomTrailingRadius: 18, style: .continuous)
                    .fill(Self.paperEdge2)
                    .frame(height: 40)
                    .padding(.horizontal, 12)
                    .shadow(color: Color(hex: 0x3C280A).opacity(0.12), radius: 8, y: 6)
            }
            if Self.edges(left) > 0 {
                UnevenRoundedRectangle(bottomLeadingRadius: 18, bottomTrailingRadius: 18, style: .continuous)
                    .fill(Self.paperEdge)
                    .frame(height: 40)
                    .padding(.horizontal, 6)
                    .padding(.bottom, Self.edges(left) == 2 ? 5 : 0)
            }
        }
        .accessibilityHidden(true)
    }

    private var controls: some View {
        HStack(spacing: 10) {
            roundButton("chevron.right", label: "اليوم السابق") { turn(-1) }
            Spacer(minLength: 4)
            Button(action: flip) {
                Label(showBack ? "التاريخ" : "اقلب", systemImage: "arrow.triangle.2.circlepath")
                    .font(.footnote.weight(.bold))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 40)
                    .background(P.card, in: Capsule())
                    .shadow(color: Color(hex: 0x142A20).opacity(0.1), radius: 4, y: 2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showBack ? "اعرض التاريخ" : "اقلب الورقة لذكر اليوم")
            .accessibilityIdentifier("more.leafFlip")
            if offset != 0 {
                Button { turnToToday() } label: {
                    Text("عودة لليوم")
                        .font(.footnote.weight(.bold))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(P.card, in: Capsule())
                        .shadow(color: Color(hex: 0x142A20).opacity(0.1), radius: 4, y: 2)
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
            Spacer(minLength: 4)
            roundButton("chevron.left", label: "اليوم التالي") { turn(1) }
        }
        .foregroundStyle(P.accent)
    }

    private func roundButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(P.card, in: Circle())
                .shadow(color: Color(hex: 0x142A20).opacity(0.1), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - Actions

    /// Moves one day. Forward tears the leaf off (unless Reduce Motion is on); back drops the
    /// previous leaf in. The direction is set first so the leaf that leaves uses the right transition.
    private func turn(_ step: Int) {
        let target = min(400, max(-90, offset + step))
        guard target != offset, !tearing else { return }
        if step > 0 && !reduceMotion { completeTear(); return }
        forward = step > 0
        DispatchQueue.main.async {
            showBack = false
            angle = 0
            withAnimation(reduceMotion ? nil : .spring(duration: 0.38)) { offset = target }
        }
    }

    /// Runs the tear from where it is to the end, then shows the next day without a transition.
    /// The tear paces itself inside `WaqarTearEffect`, so it runs on a linear clock.
    private func completeTear() {
        guard offset < 400, !tearing else { return }
        let from = tear
        let duration = 1.05 * (1 - from)
        tearing = true
        forward = true
        showBack = false
        angle = 0
        if from < 0.55 {
            // The rip finishes at 55% of the tear.
            DispatchQueue.main.asyncAfter(deadline: .now() + duration * (0.55 - from) / (1 - from)) { ripTick += 1 }
        }
        withAnimation(.linear(duration: duration)) {
            tear = 1
        } completion: {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                offset += 1
                tear = 0
            }
            tearing = false
        }
    }

    private func turnToToday() {
        guard offset != 0 else { return }
        forward = false
        DispatchQueue.main.async {
            showBack = false
            withAnimation(reduceMotion ? nil : .spring(duration: 0.38)) { offset = 0 }
        }
    }

    /// Turns the leaf over in two halves so neither face is ever shown mirrored.
    private func flip() {
        guard !reduceMotion else { showBack.toggle(); return }
        withAnimation(.easeIn(duration: 0.16)) { angle = 90 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            showBack.toggle()
            angle = -90
            withAnimation(.easeOut(duration: 0.2)) { angle = 0 }
        }
    }

    // MARK: - Text

    private func accessibilitySummary(_ model: WaqarHijriCalendar, _ day: WaqarHijriCalendar.Day, left: Int) -> String {
        var parts = [model.gregorianText(day.date)]
        if let occasion = day.occasion { parts.append(occasion) }
        if day.isWhiteDay { parts.append("من الأيام البيض") }
        if offset != 0 { parts.append(Self.relative(offset)) }
        return parts.joined(separator: "، ")
    }

    static func leavesLeft(_ left: Int, month: String) -> String {
        switch left {
        case 0: return "آخر ورقة في \(month)"
        case 1: return "باقي ورقة واحدة في \(month)"
        case 2: return "باقي ورقتان في \(month)"
        case 3...10: return "باقي \(WaqarArabic.digits(left)) أوراق في \(month)"
        default: return "باقي \(WaqarArabic.digits(left)) ورقة في \(month)"
        }
    }

    static func relative(_ offset: Int) -> String {
        if offset >= 0 { return WaqarHijriCalendar.distance(offset) }
        switch -offset {
        case 1: return "أمس"
        case 2: return "قبل يومين"
        case 3...10: return "قبل \(WaqarArabic.digits(-offset)) أيام"
        default: return "قبل \(WaqarArabic.digits(-offset)) يومًا"
        }
    }

    private static func clock(_ date: Date, _ zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = zone
        formatter.dateFormat = "h:mm"
        return formatter.string(from: date)
    }
}

/// A horizontal line for the dashed rule above the times.
private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.minX, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
    }
}

/// The leaf that is torn off (owner, 2026-11-04: «تنطوي وتنقطع صدق»; mockup in
/// docs/design-proposals/2026-11-04-leaf-tear/). Three beats on one progress: the bottom corner folds
/// over showing the paper's back; the top rips along the perforation with a jagged edge; then the
/// loose leaf swings from its torn corner and falls.
private struct WaqarTearEffect: ViewModifier, Animatable {
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    static func ramp(_ x: Double, _ from: Double, _ to: Double) -> Double {
        let t = min(max((x - from) / (to - from), 0), 1)
        return t * t * (3 - 2 * t)
    }

    func body(content: Content) -> some View {
        let curl = Self.ramp(progress, 0, 0.35)
        // The rip runs along the perforation from the folded side to the far side.
        let front = CGFloat(Self.ramp(progress, 0.22, 0.55))
        let free = max(0, (progress - 0.55) / 0.45)
        let fall = free * free
        // A short jerk when the leaf comes free, then the swing and the fall.
        let snap = sin(min(1, free * 4) * .pi) * (1 - free)
        // While still held by the rings the leaf strains downward a little.
        let strain = Double((1 - front) * front) * curl * 3
        let fold = CGFloat(150 * curl * (1 - 0.4 * fall))
        return content
            // Shade on the side that lifts.
            .overlay {
                LinearGradient(colors: [.black.opacity(0.18 * curl), .clear],
                               startPoint: .bottomLeading, endPoint: UnitPoint(x: 0.35, y: 0.65))
                    .allowsHitTesting(false)
            }
            .mask { WaqarTornLeafShape(depth: 11, front: front, fold: fold) }
            // White paper fibres along the part of the edge already torn.
            .overlay {
                WaqarTornEdge(depth: 11, front: front)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
                    .shadow(color: Color(hex: 0x785F32).opacity(0.25), radius: 0, y: 1.2)
                    .allowsHitTesting(false)
            }
            // The folded corner: the back of the paper, mirrored over the fold line.
            .overlay {
                WaqarFoldFlap(fold: fold)
                    .fill(LinearGradient(colors: [Color(hex: 0xD9CBA8), Color(hex: 0xEFE5CE), Color(hex: 0xFBF4E3)],
                                         startPoint: .bottomLeading, endPoint: .topTrailing))
                    .shadow(color: Color(hex: 0x3C280A).opacity(0.35 * curl), radius: 5, x: -4, y: 4)
                    .allowsHitTesting(false)
            }
            .rotation3DEffect(.degrees(18 * curl + 34 * fall), axis: (x: 1, y: -0.4, z: 0),
                              anchor: .top, perspective: 0.55)
            .rotationEffect(.degrees(-18 * fall + 4 * snap), anchor: .topTrailing)
            .offset(x: -40 * fall, y: (front >= 0.999 ? 3 : 0) + strain + 560 * fall)
            .opacity(1 - Self.ramp(progress, 0.82, 1))
    }
}

private let waqarToothJitter: [CGFloat] = [0.35, 0.8, 0.55, 1.0, 0.45, 0.7, 0.6, 0.9]

/// Points of the torn top edge: teeth `depth` deep wherever the rip `front` (0…1 of the width,
/// from the left) has passed, flat where the leaf is still attached.
private func waqarTornPoints(in rect: CGRect, top: CGFloat, depth: CGFloat, front: CGFloat) -> [CGPoint] {
    let teeth = 26
    let step = rect.width / CGFloat(teeth)
    var points: [CGPoint] = []
    for i in 0..<teeth {
        let reach = min(max((front * rect.width - CGFloat(i) * step) / step, 0), 1)
        let d = depth * reach
        points.append(CGPoint(x: rect.minX + step * (CGFloat(i) + 0.5), y: top + d * (1 - waqarToothJitter[i % 8])))
        points.append(CGPoint(x: rect.minX + step * CGFloat(i + 1), y: top + d))
    }
    return points
}

/// The leaf outline while it tears: the torn top and the bottom-left corner cut off by the fold.
/// Sides and bottom reach past the leaf so its shadow is never clipped at rest.
private struct WaqarTornLeafShape: Shape {
    var depth: CGFloat
    var front: CGFloat
    var fold: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(front, fold) }
        set { front = newValue.first; fold = newValue.second }
    }
    func path(in rect: CGRect) -> Path {
        let bleed: CGFloat = 30
        let top = front < 0.001 ? rect.minY - bleed : rect.minY
        let firstDepth = front < 0.001 ? 0 : depth * min(front * 26, 1)
        var p = Path()
        p.move(to: CGPoint(x: rect.minX - bleed, y: top + firstDepth))
        p.addLine(to: CGPoint(x: rect.minX, y: top + firstDepth))
        // One continuous outline: `addLines` would start a new subpath here.
        for point in waqarTornPoints(in: rect, top: top, depth: front < 0.001 ? 0 : depth, front: front) {
            p.addLine(to: point)
        }
        p.addLine(to: CGPoint(x: rect.maxX + bleed, y: top))
        p.addLine(to: CGPoint(x: rect.maxX + bleed, y: rect.maxY + bleed))
        if fold > 0.5 {
            p.addLine(to: CGPoint(x: rect.minX + fold, y: rect.maxY + bleed))
            p.addLine(to: CGPoint(x: rect.minX + fold, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - fold))
            p.addLine(to: CGPoint(x: rect.minX - bleed, y: rect.maxY - fold))
        } else {
            p.addLine(to: CGPoint(x: rect.minX - bleed, y: rect.maxY + bleed))
        }
        p.closeSubpath()
        return p
    }
}

/// Only the part of the top edge already torn, stroked white as paper fibres.
private struct WaqarTornEdge: Shape {
    var depth: CGFloat
    var front: CGFloat
    var animatableData: CGFloat {
        get { front }
        set { front = newValue }
    }
    func path(in rect: CGRect) -> Path {
        guard front > 0.001 else { return Path() }
        let firstDepth = depth * min(front * 26, 1)
        let torn = [CGPoint(x: rect.minX, y: rect.minY + firstDepth)]
            + waqarTornPoints(in: rect, top: rect.minY, depth: depth, front: front)
                .filter { $0.x <= rect.minX + front * rect.width + 1 }
        var p = Path()
        p.addLines(torn.map { CGPoint(x: $0.x, y: $0.y + 1) })
        return p
    }
}

/// The folded-over corner: the bottom-left corner reflected across the fold line.
private struct WaqarFoldFlap: Shape {
    var fold: CGFloat
    var animatableData: CGFloat {
        get { fold }
        set { fold = newValue }
    }
    func path(in rect: CGRect) -> Path {
        guard fold > 0.5 else { return Path() }
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY - fold))
        p.addLine(to: CGPoint(x: rect.minX + fold, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + fold, y: rect.maxY - fold))
        p.closeSubpath()
        return p
    }
}

/// Paper left under the rings by the leaves already torn off: a strip with a ragged lower edge.
private struct WaqarLeafStub: Shape {
    func path(in rect: CGRect) -> Path {
        let teeth = 26
        let step = rect.width / CGFloat(teeth)
        let base = rect.minY + rect.height * 0.5
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: base))
        for i in stride(from: teeth - 1, through: 0, by: -1) {
            p.addLine(to: CGPoint(x: rect.minX + step * (CGFloat(i) + 0.5), y: base + rect.height * 0.5 * waqarToothJitter[i % 8]))
            p.addLine(to: CGPoint(x: rect.minX + step * CGFloat(i), y: base))
        }
        p.closeSubpath()
        return p
    }
}

private extension AnyTransition {
    static var waqarDrop: AnyTransition {
        .asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity)
    }
}

/// «ذكر اليوم»: general adhkar from the approved Hisn al-Muslim data (D16), one per day in turn, shown
/// exactly as published. Only text items that pass `mayPublish` are used; none tied to a moment
/// (waking, wudu, rain…).
enum WaqarDailyDhikr {
    static let ids = ["MORNING_H91", "MORNING_H96", "MORNING_H98", "MORNING_H88",
                      "MORNING_H87", "MORNING_H83", "DISTRESS_H124", "DISTRESS_H125"]

    static func text(for day: WaqarHijriCalendar.Day, in catalog: AdhkarCatalog?) -> String? {
        guard let catalog else { return nil }
        let items = ids.compactMap { id in catalog.entries.first { $0.id == id && $0.mayPublish(verifiedQuranCorpus: false) } }
        guard !items.isEmpty else { return nil }
        let dayNumber = Int((day.date.timeIntervalSinceReferenceDate / 86_400).rounded(.down))
        let item = items[((dayNumber % items.count) + items.count) % items.count]
        let text = item.segments?.compactMap(\.text).joined() ?? item.bodyAr ?? ""
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
