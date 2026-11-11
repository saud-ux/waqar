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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let ramadan = WaqarRamadan.day(now: .now, timeZone: session.currentTimeZone) {
                    fastingBoard(day: ramadan.day)
                    plan(day: ramadan.day, year: ramadan.year)
                    checklist(day: ramadan.day, year: ramadan.year)
                } else {
                    beforeRamadan
                    plan(day: nil, year: nil)
                }
                if let dua = WaqarRamadan.iftarDua { duaCard(dua) }
                Text("لا يوجد وقت «إمساك» رسمي في تقويم أم القرى؛ السحور ينتهي بأذان الفجر. المواقيت محسوبة لمدينتك.")
                    .font(.caption)
                    .foregroundStyle(P.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(P.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle("رمضان")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Countdown

    @ViewBuilder private func fastingBoard(day: Int) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            if let phase = WaqarRamadan.phase(now: context.date, days: session.days, timeZone: session.currentTimeZone) {
                WaqarRamadanNight {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("رمضان · اليوم \(WaqarArabic.digits(day)) · \(phase.title)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color(hex: 0xE3C995))
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        Text(WaqarRamadan.countdown(to: phase.target, now: context.date))
                            .font(WaqarBrandFont.numbers(size: 44, relativeTo: .largeTitle, weight: .bold,
                                                         fallback: .system(size: 44, weight: .bold)))
                            .environment(\.layoutDirection, .leftToRight)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .accessibilityIdentifier("ramadan.countdown")
                        Text(phase.countdownLabel).font(.subheadline).opacity(0.9)
                        HStack(spacing: 8) {
                            timeBox("السحور ينتهي (الفجر)", session.today?.times[.fajr])
                            timeBox("الإفطار (المغرب)", session.today?.times[.maghrib])
                        }
                        if let fraction = phase.fastFraction {
                            ProgressView(value: fraction)
                                .tint(Color(hex: 0xE3C995))
                                .accessibilityLabel("مضى من الصيام")
                                .accessibilityValue(WaqarArabic.digits(Int(fraction * 100)) + "%")
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            } else {
                Text(WaqarPrayerEmptyMessage.text(for: session))
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .waqarHorizonCard(radius: 22)
            }
        }
    }

    private func timeBox(_ title: String, _ time: Date?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).opacity(0.8)
            Text(time.map { WaqarDates.time($0, timeZone: session.currentTimeZone) } ?? "—")
                .font(.title3.weight(.bold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder private var beforeRamadan: some View {
        if let until = WaqarRamadan.untilRamadan(now: .now, timeZone: session.currentTimeZone) {
            WaqarRamadanNight {
                VStack(alignment: .leading, spacing: 6) {
                    Text("رمضان \(WaqarArabic.digits(until.start.year)) هـ")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color(hex: 0xE3C995))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    Text(WaqarHijriCalendar.distance(until.days))
                        .font(.largeTitle.weight(.bold))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    Text("يبدأ \(WaqarHijriCalendar(timeZone: session.currentTimeZone).gregorianText(until.start.date)) وفق تقويم أم القرى. عند دخوله يظهر هنا عدّاد الإفطار وقائمة اليوم، وتتحوّل الرئيسية.")
                        .font(.footnote)
                        .opacity(0.9)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ramadan.until")
        }
    }

    // MARK: - Khatma plan

    private func plan(day: Int?, year: Int?) -> some View {
        let per = WaqarRamadan.pagesPerDay(plan: store.plan)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("خطة الختمة").font(.headline)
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
                            .foregroundStyle(P.onAccent)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(P.accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("ابدأ ورد اليوم من الصفحة \(WaqarArabic.digits(wird.from))")
                }
                ProgressView(value: min(1, Double(doneDays) / 30))
                    .tint(P.accent)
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
        .waqarHorizonCard(radius: 22)
    }

    // MARK: - Today

    private func checklist(day: Int, year: Int) -> some View {
        let todayKey = WaqarPrayerDay.dayString(for: .now, timeZone: session.currentTimeZone)
        return VStack(alignment: .leading, spacing: 0) {
            Text("يومك").font(.headline).padding(.bottom, 6)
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
        .waqarHorizonCard(radius: 22)
    }

    private func checkRow(_ title: String, detail: String, isOn: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: isOn ? "checkmark.square.fill" : "square")
                    .font(.title2)
                    .foregroundStyle(isOn ? P.accent : Color(hex: 0xC9D6D1))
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
        VStack(spacing: 6) {
            Text("دعاء الإفطار").font(.caption.weight(.bold)).foregroundStyle(P.goldInk)
            Text(text)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color(light: 0x173B32, dark: 0xEEE8DF))
                .multilineTextAlignment(.center)
                .lineSpacing(8)
                .fixedSize(horizontal: false, vertical: true)
            // المصدر يُعرض في «المصادر والتراخيص» فقط (owner, 2026-11-04).
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(LinearGradient(colors: [Color(light: 0xFBF6E8, dark: 0x2A251D), Color(light: 0xF0E5CB, dark: 0x221E18)],
                                   startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous))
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
