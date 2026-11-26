import SwiftUI
import CoreLocation
import WaqarPrayerCore
import WaqarPresentationCore

/// «المساجد القريبة» without Apple Maps (owner, 2026-11-26, D139). Mosques come from
/// OpenStreetMap (every place of worship tagged Muslim within 10 km of the place already chosen
/// for prayer times), through the public Overpass API, in ONE request: far more complete than the
/// ~25 places an Apple Maps search returns (D91). No map tiles are shown: each mosque is a row
/// with its distance and the direction it lies in (a small arrow from north and «شمال شرق»…).
/// «الاتجاهات» opens Google Maps or Waze. Never requests a second location permission, never
/// invents a name, distance or hour. OSM credit (ODbL) lives in «الحقوق والتراخيص» (D64).
struct WaqarNearbyMosquesView: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.openURL) private var openURL
    @State private var results: [MosqueResult] = []
    @State private var loading = false
    @State private var errorMessage: String?
    @State private var showCityPicker = false
    @State private var query = ""
    @State private var showUnnamed = false

    private typealias P = WaqarHorizonPalette
    private var chosenPlace: WaqarResolvedPlace? { session.place }
    private var searchKey: String {
        guard let place = chosenPlace else { return "no-place" }
        return "\(place.latitude),\(place.longitude)"
    }

    private var named: [MosqueResult] { results.filter { $0.name != nil } }
    private var unnamedCount: Int { results.count - named.count }
    private var shown: [MosqueResult] {
        let base = showUnnamed ? results : named
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return base }
        let needle = MosqueText.fold(q)
        return base.filter { MosqueText.fold($0.name ?? "") .contains(needle) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                if chosenPlace != nil {
                    content
                } else {
                    WaqarEmptyState(symbol: "location.slash", title: "الموقع غير محدد",
                                    explanation: "اختر مدينتك أولًا من وقار. لن نطلب إذن الموقع تلقائيًا.")
                    Button("اختيار المدينة") { showCityPicker = true }
                        .buttonStyle(.borderedProminent)
                        .tint(P.accent)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(P.page.ignoresSafeArea())
        .navigationTitle("المساجد القريبة")
        .navigationBarTitleDisplayMode(.inline)
        // The Home art hides its own bar; a pushed discovery screen needs a visible back button.
        .toolbar(.visible, for: .navigationBar)
        .task(id: searchKey) { await search() }
        .refreshable { await search() }
        .sheet(isPresented: $showCityPicker) {
            NavigationStack { CityPickerView() }
                .environment(\.layoutDirection, .rightToLeft)
        }
    }

    // MARK: Parts

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "building.columns.fill")
                .font(.title3)
                .foregroundStyle(P.onAccent)
                .frame(width: 46, height: 46)
                .background(P.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("المساجد القريبة").font(.title2.bold()).foregroundStyle(P.ink)
                Text(chosenPlace?.cityName ?? "حدّد مدينتك لعرض المساجد")
                    .font(.footnote).foregroundStyle(P.muted)
            }
            Spacer(minLength: 8)
            Button { showCityPicker = true } label: {
                Label("المدينة", systemImage: "location")
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .frame(minHeight: 34)
                    .background(P.card, in: Capsule())
            }
            .buttonStyle(.plain)
            .foregroundStyle(P.accent)
            .accessibilityLabel("تغيير المدينة")
            .accessibilityIdentifier("mosques.changeCity")
        }
        .padding(.top, 12)
    }

    @ViewBuilder private var content: some View {
        if loading && results.isEmpty {
            VStack(spacing: 10) {
                ForEach(0..<5, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(P.card)
                        .frame(height: 74)
                        .redacted(reason: .placeholder)
                }
            }
            .accessibilityLabel("جاري البحث عن المساجد")
        } else if let errorMessage {
            WaqarEmptyState(symbol: "wifi.exclamationmark", title: "تعذّر البحث", explanation: errorMessage)
            Button("إعادة المحاولة") { Task { await search() } }
                .buttonStyle(.borderedProminent)
                .tint(P.accent)
        } else if results.isEmpty {
            WaqarEmptyState(symbol: "mappin.slash", title: "ما لقينا مساجد مسجّلة هنا",
                            explanation: "جرّب مدينة ثانية أو أعد البحث لاحقًا. لا نعرض مساجد غير موجودة في المصدر.")
        } else {
            summary
            searchField
            LazyVStack(spacing: 10) {
                ForEach(shown) { mosque in row(mosque) }
            }
            if unnamedCount > 0 {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { showUnnamed.toggle() }
                } label: {
                    Text(showUnnamed ? "إخفاء المساجد بلا اسم"
                                     : "إظهار \(WaqarArabic.digits(unnamedCount)) \(Self.mosques(unnamedCount)) بلا اسم في الخريطة")
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                .buttonStyle(.plain)
                .foregroundStyle(P.accent)
                .accessibilityIdentifier("mosques.unnamed")
            }
            Text("المسافة بخط مستقيم من \(chosenPlace?.source == .manualCity ? "مركز المدينة المختارة" : "موقع المواقيت المحفوظ")، وليست مسافة الطريق.")
                .font(.caption2)
                .foregroundStyle(P.muted)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("mosques.note")
        }
    }

    private var summary: some View {
        let nearest = named.first ?? results.first
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(WaqarArabic.digits(named.count)) \(Self.mosques(named.count)) ضمن ١٠ كم")
                    .font(.headline)
                    .foregroundStyle(P.ink)
                    .accessibilityIdentifier("mosques.count")
                if let nearest {
                    Text("الأقرب على بعد \(nearest.distanceText)")
                        .font(.caption)
                        .foregroundStyle(P.muted)
                }
            }
            Spacer()
            if loading { ProgressView().accessibilityLabel("جاري التحديث") }
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(P.muted).accessibilityHidden(true)
            TextField("ابحث باسم المسجد", text: $query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("mosques.search")
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(P.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func row(_ mosque: MosqueResult) -> some View {
        HStack(spacing: 12) {
            // The direction the mosque lies in from the search centre, north at the top.
            VStack(spacing: 2) {
                Image(systemName: "location.north.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .rotationEffect(.degrees(mosque.bearing))
                    .foregroundStyle(P.accent)
                    .frame(width: 34, height: 34)
                    .background(P.soft, in: Circle())
                Text(mosque.distanceShort)
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(P.muted)
            }
            .frame(width: 52)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(mosque.name ?? "مسجد بلا اسم في الخريطة")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(mosque.name == nil ? P.muted : P.ink)
                    .lineLimit(2)
                Text(([mosque.directionName] + [mosque.street].compactMap { $0 }).joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(P.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            Menu {
                Button { open(mosque, app: .google) } label: { Label("خرائط Google", systemImage: "map") }
                Button { open(mosque, app: .waze) } label: { Label("Waze", systemImage: "car") }
            } label: {
                Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                    .font(.title3)
                    .foregroundStyle(P.onAccent)
                    .frame(width: 42, height: 42)
                    .background(P.accent, in: Circle())
            }
            .accessibilityLabel("الاتجاهات إلى " + (mosque.name ?? "المسجد"))
            .accessibilityIdentifier("mosques.directions")
        }
        .padding(12)
        .background(P.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel((mosque.name ?? "مسجد بلا اسم") + "، " + mosque.distanceText + "، " + mosque.directionName)
        .accessibilityIdentifier("mosques.result")
    }

    // MARK: Directions (no Apple Maps)

    private enum NavApp { case google, waze }

    /// Universal links: they open the app when installed and the website otherwise.
    private func open(_ mosque: MosqueResult, app: NavApp) {
        let lat = mosque.latitude, lon = mosque.longitude
        let link: String
        switch app {
        case .google:
            link = "https://www.google.com/maps/dir/?api=1&destination=\(lat),\(lon)&travelmode=walking"
        case .waze:
            link = "https://waze.com/ul?ll=\(lat),\(lon)&navigate=yes"
        }
        if let url = URL(string: link) { openURL(url) }
    }

    // MARK: Search

    private static let radius: CLLocationDistance = 10_000
    private static let endpoint = URL(string: "https://overpass-api.de/api/interpreter")!

    static func mosques(_ n: Int) -> String {
        n == 1 ? "مسجد" : n == 2 ? "مسجدان" : (3...10).contains(n) ? "مساجد" : "مسجدًا"
    }

    @MainActor
    private func search() async {
        guard let place = chosenPlace else {
            results = []; errorMessage = nil; loading = false
            return
        }
        loading = true
        errorMessage = nil
        defer { loading = false }
        // Every Muslim place of worship (point, building or area) within 10 km, with its centre.
        let ql = """
        [out:json][timeout:25];
        nwr["amenity"="place_of_worship"]["religion"="muslim"](around:\(Int(Self.radius)),\(place.latitude),\(place.longitude));
        out center tags 400;
        """
        var request = URLRequest(url: Self.endpoint, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue("Waqar iOS (mosque finder)", forHTTPHeaderField: "User-Agent")
        var form = URLComponents()
        form.queryItems = [URLQueryItem(name: "data", value: ql)]
        request.httpBody = form.percentEncodedQuery?.data(using: .utf8)
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard !Task.isCancelled else { return }
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            let decoded = try JSONDecoder().decode(OverpassResponse.self, from: data)
            let origin = CLLocation(latitude: place.latitude, longitude: place.longitude)
            results = decoded.elements.compactMap { MosqueResult($0, origin: origin) }
                .filter { $0.meters <= Self.radius }
                .sorted { $0.meters < $1.meters }
        } catch {
            guard !Task.isCancelled else { return }
            if results.isEmpty {
                errorMessage = "يحتاج البحث إلى اتصال بالإنترنت. أعد المحاولة عند توفر الاتصال."
            }
        }
    }
}

// MARK: - Data

private struct OverpassResponse: Decodable {
    struct Element: Decodable {
        struct Center: Decodable { let lat: Double; let lon: Double }
        let type: String
        let id: Int
        let lat: Double?
        let lon: Double?
        let center: Center?
        let tags: [String: String]?
    }
    let elements: [Element]
}

private enum MosqueText {
    /// For search: no harakat, alef forms and taa marbuta folded, lower case.
    static func fold(_ s: String) -> String {
        var t = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "ar"))
        for (a, b) in [("أ", "ا"), ("إ", "ا"), ("آ", "ا"), ("ة", "ه"), ("ى", "ي")] { t = t.replacingOccurrences(of: a, with: b) }
        return t
    }
}

private struct MosqueResult: Identifiable {
    let id: String
    /// The Arabic name when tagged, else the local name; nil when the map has none (never invented).
    let name: String?
    let street: String?
    let latitude: Double
    let longitude: Double
    let meters: CLLocationDistance
    /// Degrees from north, clockwise, from the search centre.
    let bearing: Double

    init?(_ element: OverpassResponse.Element, origin: CLLocation) {
        guard let lat = element.lat ?? element.center?.lat, let lon = element.lon ?? element.center?.lon else { return nil }
        let tags = element.tags ?? [:]
        let raw = tags["name:ar"] ?? tags["name"]
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines)
        id = "\(element.type)/\(element.id)"
        name = (trimmed?.isEmpty ?? true) ? nil : trimmed
        street = tags["addr:street"]
        latitude = lat
        longitude = lon
        meters = origin.distance(from: CLLocation(latitude: lat, longitude: lon))
        let φ1 = origin.coordinate.latitude * .pi / 180, φ2 = lat * .pi / 180
        let Δλ = (lon - origin.coordinate.longitude) * .pi / 180
        let y = sin(Δλ) * cos(φ2)
        let x = cos(φ1) * sin(φ2) - sin(φ1) * cos(φ2) * cos(Δλ)
        bearing = (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    }

    var distanceText: String {
        meters < 1000 ? "\(Int((meters / 10).rounded() * 10)) متر" : String(format: "%.1f كم", meters / 1000)
    }

    var distanceShort: String {
        meters < 1000 ? "\(Int((meters / 10).rounded() * 10)) م" : String(format: "%.1f كم", meters / 1000)
    }

    var directionName: String {
        let names = ["شمال", "شمال شرق", "شرق", "جنوب شرق", "جنوب", "جنوب غرب", "غرب", "شمال غرب"]
        return names[Int((bearing + 22.5) / 45) % 8]
    }
}
