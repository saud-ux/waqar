import SwiftUI
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords

/// Manual city selection (decision D10): the bundled list, searched on the device without a network.
/// Selecting a city keeps it while travelling until the user switches back to automatic location.
struct CityPickerView: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        List {
            Section {
                WaqarRTLTextField(placeholder: tr("ابحث باسم المدينة بالعربية أو الإنجليزية"), text: $query, identifier: "city.search")
                    .frame(minHeight: 44)
            } footer: {
                Text(tr("قائمة المدن محفوظة على جهازك وتعمل دون اتصال بالإنترنت."))
            }
            if session.locationMode != .automatic {
                Section {
                    Button {
                        session.useCurrentLocation()
                        dismiss()
                    } label: {
                        Label(tr("استخدام موقعي الحالي بدلًا من المدينة المختارة"), systemImage: "location.fill")
                    }
                    .accessibilityIdentifier("city.useLocation")
                }
            }
            if query.trimmingCharacters(in: .whitespaces).isEmpty, let current = session.manualCity {
                Section(tr("المدينة المختارة")) { row(current, duplicates: []) }
            }
            resultsSection
        }
        .scrollDismissesKeyboard(.immediately)
        .scrollContentBackground(.hidden)
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle(tr("اختيار المدينة"))
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var resultsSection: some View {
        if let catalog = session.cityCatalog {
            let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
            let cities = searching ? catalog.search(query, limit: 60) : suggestions(catalog)
            let duplicates = duplicateKeys(cities)
            let title = searching ? tr("النتائج") : tr("مدن مقترحة")
            Section(title) {
                if cities.isEmpty {
                    Text(tr("لا توجد مدينة بهذا الاسم في القائمة. جرّب كتابة الاسم بطريقة أخرى أو بالإنجليزية، أو استخدم تحديد الموقع."))
                        .font(.subheadline)
                        .foregroundStyle(WaqarPalette.muted)
                        .accessibilityIdentifier("city.noResults")
                }
                ForEach(cities) { city in
                    Button {
                        session.selectCity(city)
                        dismiss()
                    } label: {
                        row(city, duplicates: duplicates)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("city.result")
                }
            }
        } else {
            Section {
                Text(tr("تعذّر تحميل قائمة المدن. استخدم تحديد الموقع بدلًا من ذلك."))
                    .foregroundStyle(WaqarPalette.muted)
            }
        }
    }

    private func row(_ city: WaqarCity, duplicates: Set<String>) -> some View {
        let selected = session.manualCity?.id == city.id
        let detail = detailLine(city, showCoordinates: duplicates.contains(key(city)))
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(city.displayName).font(.headline)
                Text(detail).font(.caption).foregroundStyle(WaqarPalette.muted)
            }
            Spacer(minLength: 8)
            if selected {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(WaqarPalette.forest).accessibilityHidden(true)
            }
        }
        .foregroundStyle(WaqarPalette.ink)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        // Plain String concatenation: no bidi-isolation marks in the spoken label.
        .accessibilityLabel(tr("{}، {}", city.displayName, detail))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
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

    /// Before typing: the largest Saudi cities, then the largest city of each GCC country.
    private func suggestions(_ catalog: WaqarCityCatalog) -> [WaqarCity] {
        let saudi = catalog.cities.filter { $0.countryCode == "SA" }.sorted { $0.population > $1.population }.prefix(12)
        let gulf = ["AE", "KW", "QA", "BH", "OM"].compactMap { code in
            catalog.cities.filter { $0.countryCode == code }.max { $0.population < $1.population }
        }
        return Array(saudi) + gulf
    }
}
