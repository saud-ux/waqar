import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords

/// Manual city selection (decision D10): the bundled list, searched on the device without a network.
/// Selecting a city keeps it while travelling until the user switches back to automatic location.
/// D237: the owner's «تنزلق بنعومة» sheet (design 93 «١»): the rows come in one after another, rows that
/// stop matching fold away while typing and the typed letters turn gold, the chosen row's check pops in,
/// the sheet goes down, and then the city and its times change on Home.
struct CityPickerView: View {
    /// Opened as a sheet: its own title and close button. Pushed from a settings page: the navigation bar's.
    var asSheet = false
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var query = ""
    @State private var appeared = false
    /// The row just tapped: its check pops in before the sheet goes down.
    @State private var chosenID: Int?
    @State private var choosingLocation = false
    @State private var leaving = false

    private typealias P = WaqarHorizonPalette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if asSheet { header }
                searchField
                myLocationRow
                cityList
            }
            .padding(.horizontal, 16)
            .padding(.top, asSheet ? 0 : 12)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(P.page.ignoresSafeArea())
        .navigationTitle(tr("اختر مدينتك"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { appeared = true }
    }

    // MARK: - Title, search and «موقعي الحالي»

    private var header: some View {
        HStack(spacing: 8) {
            Text(tr("اختر مدينتك"))
                .font(.title3.weight(.bold))
                .foregroundStyle(P.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: WaqarLook.text(12, .prayer), weight: .bold))
                    .foregroundStyle(P.muted)
                    .frame(width: 28, height: 28)
                    .background(P.chip, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tr("إغلاق"))
            .accessibilityIdentifier("city.close")
        }
        .padding(.top, 14)
        .padding(.bottom, 4)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: WaqarLook.text(15, .prayer), weight: .semibold))
                .foregroundStyle(P.muted)
                .accessibilityHidden(true)
            WaqarRTLTextField(placeholder: tr("ابحث عن مدينة"), text: $query, identifier: "city.search")
                .frame(minHeight: 44)
        }
        .padding(.horizontal, 12)
        .background(P.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: WaqarLook.corner(14), style: .continuous).strokeBorder(P.track, lineWidth: 1))
        .padding(.bottom, 10)
    }

    /// Back to automatic location: what «استخدام موقعي الحالي» did before D237.
    private var myLocationRow: some View {
        let marked = choosingLocation || (chosenID == nil && session.locationMode == .automatic)
        return VStack(spacing: 0) {
            Button { useMyLocation() } label: {
                HStack(spacing: 10) {
                    WaqarRadarGlyph()
                        .frame(width: 22, height: 22)
                        .frame(width: 32, height: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("موقعي الحالي"))
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(WaqarPalette.forest)
                        Text(tr("تلقائي · يتغيّر عندما تسافر"))
                            .font(.caption2)
                            .foregroundStyle(P.muted)
                    }
                    Spacer(minLength: 8)
                    check(marked)
                }
                .padding(.horizontal, 6)
                .padding(.top, 8)
                .padding(.bottom, 12)
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(tr("{}، {}", tr("موقعي الحالي"), tr("تلقائي · يتغيّر عندما تسافر")))
                .accessibilityAddTraits(marked ? [.isButton, .isSelected] : .isButton)
            }
            .buttonStyle(WaqarCityPressStyle())
            .accessibilityIdentifier("city.useLocation")
            Rectangle()
                .fill(P.track)
                .frame(height: 1)
                .padding(.bottom, 10)
        }
    }

    // MARK: - The cities

    @ViewBuilder private var cityList: some View {
        if let catalog = session.cityCatalog {
            let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
            let cities = searching ? catalog.search(query, limit: 60) : suggestions(catalog)
            let duplicates = duplicateKeys(cities)
            Text(tr("المدن"))
                .font(.caption.weight(.bold))
                .foregroundStyle(P.goldInk)
                .padding(.horizontal, 4)
                .padding(.bottom, 6)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                if cities.isEmpty {
                    Text(tr("لا توجد مدينة بهذا الاسم في القائمة. جرّب كتابة الاسم بطريقة أخرى أو بالإنجليزية، أو استخدم تحديد الموقع."))
                        .font(.subheadline)
                        .foregroundStyle(P.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .accessibilityIdentifier("city.noResults")
                        .transition(.opacity)
                }
                ForEach(Array(cities.enumerated()), id: \.element.id) { index, city in
                    row(city, index: index, duplicates: duplicates, typed: searching ? query : nil)
                        .transition(.opacity)
                }
            }
            // Rows that stop matching fold away; the others close up smoothly.
            .animation(reduceMotion ? nil : .timingCurve(0.3, 0.8, 0.3, 1, duration: 0.35), value: query)
        } else {
            Text(tr("تعذّر تحميل قائمة المدن. استخدم تحديد الموقع بدلًا من ذلك."))
                .font(.subheadline)
                .foregroundStyle(P.muted)
                .padding(.horizontal, 4)
        }
    }

    private var markedCityID: Int? {
        choosingLocation ? nil : (chosenID ?? session.manualCity?.id)
    }

    private func row(_ city: WaqarCity, index: Int, duplicates: Set<String>, typed: String?) -> some View {
        let marked = markedCityID == city.id
        let detail = detailLine(city, showCoordinates: duplicates.contains(key(city)))
        let shown = appeared || reduceMotion
        return Button { choose(city) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(highlighted(city.displayName, typed: typed))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(P.ink)
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(P.muted)
                }
                Spacer(minLength: 8)
                check(marked)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .background(marked ? P.goldSoft : Color.clear, in: RoundedRectangle(cornerRadius: WaqarLook.corner(12), style: .continuous))
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            // Plain String concatenation: no bidi-isolation marks in the spoken label.
            .accessibilityLabel(tr("{}، {}", city.displayName, detail))
            .accessibilityAddTraits(marked ? [.isButton, .isSelected] : .isButton)
        }
        .buttonStyle(WaqarCityPressStyle())
        .accessibilityIdentifier("city.result")
        // One after another as the sheet comes up (40 ms apart).
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : 12)
        .animation(reduceMotion ? nil : .timingCurve(0.2, 0.8, 0.3, 1, duration: 0.45).delay(0.16 + 0.04 * Double(min(index, 14))),
                   value: appeared)
    }

    /// The green check, which pops in on the chosen row.
    private func check(_ shown: Bool) -> some View {
        Image(systemName: "checkmark")
            .font(.system(size: WaqarLook.text(11, .prayer), weight: .heavy))
            .foregroundStyle(Color.white)
            .frame(width: 22, height: 22)
            .background(WaqarPalette.forest, in: Circle())
            .scaleEffect(shown ? 1 : 0.01)
            .opacity(shown ? 1 : 0)
            .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.55), value: shown)
            .accessibilityHidden(true)
    }

    // MARK: - Choosing

    private func choose(_ city: WaqarCity) {
        guard !leaving else { return }
        leaving = true
        chosenID = city.id
        let session = self.session
        let dismiss = self.dismiss
        let quick = reduceMotion
        Task { @MainActor in
            // The check pops in, the sheet goes down, then the city and its times change.
            try? await Task.sleep(for: .milliseconds(quick ? 150 : 420))
            dismiss()
            if !quick { try? await Task.sleep(for: .milliseconds(300)) }
            session.selectCity(city)
        }
    }

    private func useMyLocation() {
        guard !leaving else { return }
        leaving = true
        choosingLocation = true
        let session = self.session
        let dismiss = self.dismiss
        let quick = reduceMotion
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(quick ? 150 : 420))
            dismiss()
            session.useCurrentLocation()
        }
    }

    // MARK: - Words

    /// The typed letters in gold, found with the search's own folding (ة/ه, hamzas, harakat).
    private func highlighted(_ name: String, typed: String?) -> AttributedString {
        guard let typed, let range = Self.matchRange(of: typed, in: name) else { return AttributedString(name) }
        var text = AttributedString(String(name[name.startIndex..<range.lowerBound]))
        var match = AttributedString(String(name[range]))
        match.foregroundColor = P.gold
        text += match
        text += AttributedString(String(name[range.upperBound..<name.endIndex]))
        return text
    }

    /// Where the typed words fall in the name, letter for letter after folding both alike.
    static func matchRange(of typed: String, in name: String) -> Range<String.Index>? {
        let wanted = WaqarSearchNormalizer.key(typed)
        guard !wanted.isEmpty else { return nil }
        var folded: [Character] = []
        var owners: [String.Index] = []
        var index = name.startIndex
        while index < name.endIndex {
            let character = name[index]
            let piece = character.isWhitespace ? " " : WaqarSearchNormalizer.key(String(character))
            for letter in piece {
                folded.append(letter)
                owners.append(index)
            }
            index = name.index(after: index)
        }
        let target = Array(wanted)
        guard target.count <= folded.count else { return nil }
        for start in 0...(folded.count - target.count) where Array(folded[start..<(start + target.count)]) == target {
            return owners[start]..<name.index(after: owners[start + target.count - 1])
        }
        return nil
    }

    private func detailLine(_ city: WaqarCity, showCoordinates: Bool) -> String {
        var parts = [String]()
        if !city.regionDisplayName.isEmpty && city.regionDisplayName != city.displayName { parts.append(city.regionDisplayName) }
        parts.append(city.countryDisplayName)
        if showCoordinates {
            parts.append(coordinate(city.latitude, positive: tr("ش|جهة"), negative: tr("ج|جهة")) + " " + coordinate(city.longitude, positive: tr("ق|جهة"), negative: tr("غ|جهة")))
        }
        return parts.joined(separator: tr("، "))
    }

    private func coordinate(_ value: Double, positive: String, negative: String) -> String {
        WaqarArabic.digits(String(format: "%.2f", abs(value))).replacingOccurrences(of: ".", with: ".") + "° " + (value >= 0 ? positive : negative)
    }

    private func key(_ city: WaqarCity) -> String { city.displayName + "|" + city.regionDisplayName + "|" + city.countryCode }

    private func duplicateKeys(_ cities: [WaqarCity]) -> Set<String> {
        var seen = [String: Int]()
        for city in cities { seen[key(city), default: 0] += 1 }
        return Set(seen.filter { $0.value > 1 }.keys)
    }

    /// Before typing: the chosen city, the largest Saudi cities, then the largest city of each GCC country.
    private func suggestions(_ catalog: WaqarCityCatalog) -> [WaqarCity] {
        let saudi = catalog.cities.filter { $0.countryCode == "SA" }.sorted { $0.population > $1.population }.prefix(Int(WaqarLook.number(.citySuggestions)))
        let gulf = ["AE", "KW", "QA", "BH", "OM"].compactMap { code in
            catalog.cities.filter { $0.countryCode == code }.max { $0.population < $1.population }
        }
        var list = Array(saudi) + gulf
        if let current = session.manualCity, !list.contains(where: { $0.id == current.id }) { list.insert(current, at: 0) }
        return list
    }
}

/// A row gives a little under the finger (design 93).
private struct WaqarCityPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? WaqarHorizonPalette.chip : Color.clear,
                        in: RoundedRectangle(cornerRadius: WaqarLook.corner(12), style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.17), value: configuration.isPressed)
    }
}
