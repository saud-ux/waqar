import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore

/// «رمضان» from «المزيد» (D30). During Ramadan it shows the fasting countdown, the khatma plan with
/// today's wird, the day's checklist and the iftar supplication. Before Ramadan it counts the days
/// to its start and lets the user pick the plan in advance.
struct RamadanScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @ObservedObject private var store = WaqarRamadanStore.shared
    private typealias P = WaqarHorizonPalette
    private typealias R = WaqarRamadanTheme

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                WaqarRamadanBand(height: 54)
                    .padding(.horizontal, -16)
                if let ramadan = WaqarRamadan.day(now: .now, timeZone: session.currentTimeZone) {
                    fastingBoard(day: ramadan.day)
                    checklist(day: ramadan.day, year: ramadan.year)
                    plan(day: ramadan.day, year: ramadan.year)
                } else {
                    beforeRamadan
                    plan(day: nil, year: nil)
                }
                if let dua = WaqarRamadan.iftarDua { duaCard(dua) }
                WaqarRamadanBand(height: 38, bottom: true)
                    .padding(.horizontal, -16)
            }
            .foregroundStyle(R.ink)
            .padding(.horizontal, 16)
            .padding(.bottom, 0)
        }
        .background { WaqarRamadanPaper().ignoresSafeArea() }
        .environment(\.colorScheme, .light)
        .navigationTitle("رمضان")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Countdown

    @ViewBuilder private func fastingBoard(day: Int) -> some View {
        WaqarRamadanArch(title: "رمضان مبارك", subtitle: "اليوم \(WaqarArabic.digits(day)) من رمضان") {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                if let phase = WaqarRamadan.phase(now: context.date, days: session.days, timeZone: session.currentTimeZone) {
                    VStack(spacing: 4) {
                        Text(phase.countdownLabel)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(R.goldLight)
                        Text(WaqarRamadan.countdown(to: phase.target, now: context.date))
                            .font(WaqarBrandFont.numbers(size: 38, relativeTo: .largeTitle, weight: .bold,
                                                         fallback: .system(size: 38, weight: .bold)))
                            .environment(\.layoutDirection, .leftToRight)
                            .accessibilityIdentifier("ramadan.countdown")
                        if let fraction = phase.fastFraction {
                            ProgressView(value: fraction)
                                .tint(R.gold)
                                .padding(.horizontal, 8)
                                .accessibilityLabel("مضى من الصيام")
                                .accessibilityValue(WaqarArabic.digits(Int(fraction * 100)) + "%")
                        }
                        HStack {
                            Text("الفجر " + clock(session.today?.times[.fajr]))
                            Spacer()
                            Text("المغرب " + clock(session.today?.times[.maghrib]))
                        }
                        .font(.caption2)
                        .opacity(0.85)
                        .padding(.horizontal, 8)
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    Text(WaqarPrayerEmptyMessage.text(for: session))
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    private func clock(_ time: Date?) -> String {
        time.map { WaqarDates.time($0, timeZone: session.currentTimeZone) } ?? "—"
    }

    @ViewBuilder private var beforeRamadan: some View {
        if let until = WaqarRamadan.untilRamadan(now: .now, timeZone: session.currentTimeZone) {
            let model = WaqarHijriCalendar(timeZone: session.currentTimeZone)
            WaqarRamadanArch(title: "رمضان كريم",
                             subtitle: "رمضان \(WaqarArabic.digits(until.start.year)) هـ · يبدأ \(model.gregorianText(until.start.date))") {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let left = max(0, Int(model.calendar.startOfDay(for: until.start.date).timeIntervalSince(context.date)))
                    HStack(spacing: 6) {
                        unit(left / 86_400, "يوم")
                        unit(left / 3_600 % 24, "ساعة")
                        unit(left / 60 % 60, "دقيقة")
                        unit(left % 60, "ثانية")
                    }
                    .environment(\.layoutDirection, .rightToLeft)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("رمضان بعد " + WaqarHijriCalendar.distance(until.days))
            .accessibilityIdentifier("ramadan.until")
        }
    }

    private func unit(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(WaqarArabic.digits(value))
                .font(WaqarBrandFont.numbers(size: 20, relativeTo: .title3, weight: .bold,
                                             fallback: .system(size: 20, weight: .bold)))
                .foregroundStyle(R.goldLight)
            Text(label).font(.caption2).opacity(0.85)
        }
        .frame(width: 54)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(R.gold.opacity(0.6), lineWidth: 1))
    }

    // MARK: - Khatma plan

    private func plan(day: Int?, year: Int?) -> some View {
        let per = WaqarRamadan.pagesPerDay(plan: store.plan)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("✿ خطة الختمة").font(.headline).foregroundStyle(R.blueDeep)
                Spacer()
                Text("\(WaqarArabic.digits(Int(per.rounded()))) صفحة يوميًا").font(.caption).foregroundStyle(P.muted)
            }
            Picker("الخطة", selection: $store.plan) {
                Text("ختمة").tag(1)
                Text("ختمتان").tag(2)
                Text("ثلاث").tag(3)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("ramadan.plan")
            if let day, let year {
                let wird = WaqarRamadan.wird(day: day, plan: store.plan)
                let doneDays = store.wirdDays(year: year)
                let behind = Int(((Double(day) - Double(doneDays)) * per).rounded())
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("ورد اليوم: الصفحات \(WaqarArabic.digits(wird.from))–\(WaqarArabic.digits(wird.to))")
                            .font(.subheadline.weight(.semibold))
                        Text(store.finishedWird(year: year, day: day) && behind <= 0
                             ? "أنت على الخطة، بارك الله فيك."
                             : behind > 0 ? "متأخر \(WaqarArabic.digits(behind)) صفحة عن الخطة" : "متقدّم \(WaqarArabic.digits(-behind)) صفحة عن الخطة")
                            .font(.caption)
                            .foregroundStyle(P.muted)
                    }
                    Spacer(minLength: 8)
                    NavigationLink {
                        QuranReaderView(page: wird.from, focus: nil)
                    } label: {
                        Text("ابدأ")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(R.cream)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(R.blue, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("ابدأ ورد اليوم من الصفحة \(WaqarArabic.digits(wird.from))")
                }
                ProgressView(value: min(1, Double(doneDays) / 30))
                    .tint(R.blue)
                    .accessibilityLabel("أيام الورد المكتملة")
                    .accessibilityValue("\(WaqarArabic.digits(doneDays)) من 30")
            } else {
                Text("يُقسَّم المصحف على أيام رمضان، ويظهر ورد كل يوم هنا عند دخول الشهر.")
                    .font(.caption)
                    .foregroundStyle(P.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .waqarRamadanCard()
    }

    // MARK: - Today

    private func checklist(day: Int, year: Int) -> some View {
        let todayKey = WaqarPrayerDay.dayString(for: .now, timeZone: session.currentTimeZone)
        return VStack(alignment: .leading, spacing: 0) {
            Text("✿ يومك").font(.headline).foregroundStyle(R.blueDeep).padding(.bottom, 6)
            checkRow("صيام اليوم", detail: "يُستخدم لتذكير الإفطار إن فعّلته",
                     isOn: session.fastingDays.contains(todayKey), id: "ramadan.fasting") {
                session.setFasting(!session.fastingDays.contains(todayKey), onLocalDay: todayKey)
            }
            Divider()
            checkRow("صلاة التراويح", detail: "تسجيل لك فقط", isOn: store.prayedTarawih(year: year, day: day), id: "ramadan.tarawih") {
                store.toggleTarawih(year: year, day: day)
            }
            Divider()
            checkRow("ورد اليوم من القرآن", detail: "يحسب في خطة الختمة", isOn: store.finishedWird(year: year, day: day), id: "ramadan.wird") {
                store.toggleWird(year: year, day: day)
            }
        }
        .padding(16)
        .waqarRamadanCard()
    }

    private func checkRow(_ title: String, detail: String, isOn: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: isOn ? "checkmark.square.fill" : "square")
                    .font(.title2)
                    .foregroundStyle(isOn ? R.blue : R.gold.opacity(0.6))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.body.weight(.semibold))
                    Text(detail).font(.caption).foregroundStyle(P.muted)
                }
                Spacer()
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func duaCard(_ text: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "moon.stars.fill")
                .font(.title3)
                .foregroundStyle(R.gold)
                .padding(.top, 16)
                .accessibilityHidden(true)
            Text("✿ دعاء الإفطار ✿").font(.caption.weight(.bold)).foregroundStyle(R.goldLight)
            Text(text)
                .font(.title3.weight(.semibold))
                .foregroundStyle(R.cream)
                .multilineTextAlignment(.center)
                .lineSpacing(8)
                .fixedSize(horizontal: false, vertical: true)
            // المصدر يُعرض في «الحقوق والتراخيص» فقط (owner, 2026-11-04).
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.bottom, 18)
        .background(R.blue, in: UnevenRoundedRectangle(topLeadingRadius: 120, bottomLeadingRadius: 18,
                                                        bottomTrailingRadius: 18, topTrailingRadius: 120, style: .continuous))
        .padding(4)
        .overlay(UnevenRoundedRectangle(topLeadingRadius: 124, bottomLeadingRadius: 22,
                                        bottomTrailingRadius: 22, topTrailingRadius: 124, style: .continuous)
            .strokeBorder(R.gold, lineWidth: 2))
        .accessibilityElement(children: .combine)
    }
}

/// Home in Ramadan (option د): the fast's countdown with today's times, under the next-prayer card,
/// leading to the Ramadan screen. Shown only during Ramadan.
struct RamadanHomeCard: View {
    @EnvironmentObject private var session: WaqarSession
    let day: Int

    var body: some View {
        NavigationLink { RamadanScreen() } label: {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                WaqarRamadanNight(compact: true) {
                    HStack(alignment: .center, spacing: 12) {
                        Image(systemName: "moon.stars.fill")
                            .font(.title2)
                            .foregroundStyle(Color(hex: 0xE3C995))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            let phase = WaqarRamadan.phase(now: context.date, days: session.days, timeZone: session.currentTimeZone)
                            Text("رمضان · اليوم \(WaqarArabic.digits(day))")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color(hex: 0xE3C995))
                            if let phase {
                                Text(WaqarRamadan.countdown(to: phase.target, now: context.date))
                                    .font(WaqarBrandFont.numbers(size: 26, relativeTo: .title, weight: .bold,
                                                                 fallback: .title.weight(.bold)))
                                    .environment(\.layoutDirection, .leftToRight)
                                Text(phase.countdownLabel).font(.caption).opacity(0.9)
                            } else {
                                Text("حدّد موقعك لعدّاد الإفطار").font(.subheadline)
                            }
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.left").font(.footnote.weight(.semibold)).opacity(0.7)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("يفتح صفحة رمضان")
        .accessibilityIdentifier("home.ramadan")
    }
}
