import SwiftUI
import UIKit
import CoreLocation
import WaqarPrayerCore
import WaqarPresentationCore

/// «المساجد القريبة» without Apple Maps (owner, 2026-11-26, D139). Mosques come from
/// OpenStreetMap (every place of worship tagged Muslim within 10 km of the place already chosen
/// for prayer times), through the public Overpass API, in ONE request: far more complete than the
/// ~25 places an Apple Maps search returns (D91). D140: distances from the phone's own fix when
/// location is already allowed, a wider query, duplicate merging, and fallback Overpass servers.
/// D141: a MapLibre map (OpenFreeMap tiles, see WaqarMosqueMap) with a pin per
/// mosque and the blue dot of the phone's exact position; each row also keeps its distance and
/// the direction it lies in. «الاتجاهات» opens Google Maps or Waze. Location is asked for only
/// when the user taps «موقعي». Never invents a name, distance or hour. OSM credit (ODbL) lives in
/// «الحقوق والتراخيص» (D64). D142: the map fills the screen and the list is a bottom panel.
struct WaqarNearbyMosquesView: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @State private var results: [MosqueResult] = []
    @State private var loading = false
    @State private var errorMessage: String?
    @State private var showCityPicker = false
    @State private var query = ""
    @State private var showUnnamed = false
    /// Where distances are measured from: the phone's own fix when iOS already allows it (D140).
    @State private var origin: MosqueOrigin = .savedPlace
    @StateObject private var fix = MosqueFixProvider()
    /// Where the last search was centred: the map opens here.
    @State private var centre: CLLocationCoordinate2D?
    @State private var selectedID: String?
    @State private var followToken = 0
    @State private var panel: PanelStop = .peek
    @GestureState private var panelDrag: CGFloat = 0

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

    private var selected: MosqueResult? {
        guard let selectedID else { return nil }
        return results.first { $0.id == selectedID }
    }

    var body: some View {
        Group {
            if chosenPlace != nil {
                mapPage
            } else {
                VStack(spacing: 14) {
                    WaqarEmptyState(symbol: "location.slash", title: "الموقع غير محدد",
                                    explanation: "اختر مدينتك أولًا من وقار. لن نطلب إذن الموقع تلقائيًا.")
                    Button("اختيار المدينة") { showCityPicker = true }
                        .buttonStyle(.borderedProminent)
                        .tint(P.accent)
                        .accessibilityIdentifier("mosques.changeCity")
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(P.page.ignoresSafeArea())
            }
        }
        .navigationTitle("المساجد القريبة")
        .navigationBarTitleDisplayMode(.inline)
        // The Home art hides its own bar; a pushed discovery screen needs a visible back button.
        .toolbar(.visible, for: .navigationBar)
        // D142: the map runs under a see-through bar; a soft fade keeps the title readable.
        .toolbarBackground(.hidden, for: .navigationBar)
        .task(id: searchKey) { await search() }
        // After the user allows location from «موقعي», search again around the exact position.
        .onChange(of: fix.authorized) { _, allowed in
            if allowed { Task { await search() } }
        }
        .onChange(of: selectedID) { _, id in
            // A chosen mosque shows its card in the panel's first rows.
            if id != nil, panel == .full { withAnimation(.spring(duration: 0.35)) { panel = .peek } }
        }
        .sheet(isPresented: $showCityPicker) {
            NavigationStack { CityPickerView() }
                .environment(\.layoutDirection, .rightToLeft)
        }
    }

    // MARK: Parts

    /// Option «د» (owner, 2026-11-26, D142): the map fills the screen; the title and the city
    /// pill float over it; the list is a panel dragged up from the bottom (peek, half, full).
    private enum PanelStop { case peek, half, full }
    private static let peekHeight: CGFloat = 250

    private var mapPage: some View {
        GeometryReader { geo in
            let top = geo.safeAreaInsets.top
            let total = geo.size.height + top + geo.safeAreaInsets.bottom
            let heights: [PanelStop: CGFloat] = [
                .peek: Self.peekHeight + geo.safeAreaInsets.bottom,
                .half: total * 0.52,
                .full: total - top - 64,
            ]
            let resting = heights[panel] ?? Self.peekHeight
            let panelHeight = min(max(resting - panelDrag, heights[.peek]! - 40), heights[.full]!)
            ZStack(alignment: .bottom) {
                mapLayer(bottomInset: heights[.peek]!, topInset: top + 56)
                    .ignoresSafeArea()
                // Fade under the see-through navigation bar.
                VStack(spacing: 0) {
                    LinearGradient(colors: [P.page, P.page.opacity(0.85), P.page.opacity(0)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: top + 70)
                    Spacer()
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
                VStack(spacing: 0) {
                    cityPill.padding(.top, 6)
                    HStack {
                        Spacer()
                        locateButton
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                    Spacer()
                }
                panelView(height: panelHeight, heights: heights)
                    .ignoresSafeArea(edges: .bottom)
            }
        }
        .background(P.page.ignoresSafeArea())
    }

    private func mapLayer(bottomInset: CGFloat, topInset: CGFloat) -> some View {
        let start = centre ?? chosenPlace.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
            ?? CLLocationCoordinate2D(latitude: 21.4225, longitude: 39.8262)
        return WaqarMosqueMap(mosques: showUnnamed ? results : named, centre: start, selectedID: $selectedID,
                              showsUser: fix.authorized, followToken: followToken, dark: colorScheme == .dark,
                              insets: UIEdgeInsets(top: topInset, left: 0, bottom: bottomInset, right: 0))
    }

    /// «الرياض · تغيير»: which city the search is around, and the way to change it.
    private var cityPill: some View {
        Button { showCityPicker = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "mappin.and.ellipse").foregroundStyle(P.accent)
                Text(chosenPlace?.cityName ?? "المدينة").foregroundStyle(P.ink)
                Text("· تغيير").foregroundStyle(P.muted)
            }
            .font(.subheadline.weight(.bold))
            .padding(.horizontal, 16)
            .frame(minHeight: 38)
            .background(P.card, in: Capsule())
            .shadow(color: P.shadow.opacity(0.16), radius: 8, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("تغيير المدينة، الحالية \(chosenPlace?.cityName ?? "غير محددة")")
        .accessibilityIdentifier("mosques.changeCity")
    }

    private var locateButton: some View {
        Button {
            if fix.authorized { followToken += 1 } else { fix.requestPermission() }
        } label: {
            Image(systemName: fix.authorized ? "location.fill" : "location")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(P.accent)
                .frame(width: 46, height: 46)
                .background(P.card, in: Circle())
                .shadow(color: P.shadow.opacity(0.18), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("موقعي")
        .accessibilityHint(fix.authorized ? "يعيد الخريطة إلى موقعك" : "يطلب إذن الموقع لإظهار مكانك بالضبط")
        .accessibilityIdentifier("mosques.locate")
    }

    private func panelView(height: CGFloat, heights: [PanelStop: CGFloat]) -> some View {
        VStack(spacing: 0) {
            // Handle: drag between the three stops, or tap to step up.
            Capsule()
                .fill(P.track)
                .frame(width: 40, height: 5)
                .padding(.top, 8)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.spring(duration: 0.35)) { panel = panel == .peek ? .half : panel == .half ? .full : .peek }
                }
                .accessibilityElement()
                .accessibilityLabel("قائمة المساجد")
                .accessibilityHint("اضغط لتكبير القائمة أو تصغيرها")
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("mosques.panelHandle")
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let selected {
                        HStack {
                            Text("المسجد المختار").font(.caption.weight(.bold)).foregroundStyle(P.muted)
                            Spacer()
                            Button { selectedID = nil } label: {
                                Image(systemName: "xmark.circle.fill").font(.title3).foregroundStyle(P.muted)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("إلغاء الاختيار")
                        }
                        row(selected).accessibilityIdentifier("mosques.selected")
                    }
                    content
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollDisabled(panel == .peek && panelDrag == 0)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
        .background(P.page, in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24, style: .continuous))
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 14, y: -4)
        .gesture(
            DragGesture(minimumDistance: 8)
                .updating($panelDrag) { value, state, _ in state = value.translation.height }
                .onEnded { value in
                    let current = (heights[panel] ?? 0) - value.predictedEndTranslation.height
                    let nearest = heights.min { abs($0.value - current) < abs($1.value - current) }?.key ?? .peek
                    withAnimation(.spring(duration: 0.35)) { panel = nearest }
                },
            including: panel == .full ? .subviews : .all
        )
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
            Text("المسافة بخط مستقيم من \(originName)، وليست مسافة الطريق.")
                .font(.caption2)
                .foregroundStyle(P.muted)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("mosques.note")
        }
    }

    private var originName: String {
        switch origin {
        case .device: return "موقعك الحالي"
        case .savedPlace: return chosenPlace?.source == .manualCity ? "مركز المدينة المختارة" : "موقع المواقيت المحفوظ"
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
                    Text("الأقرب على بعد \(nearest.distanceText) من \(originName)")
                        .font(.caption)
                        .foregroundStyle(P.muted)
                        .accessibilityIdentifier("mosques.origin")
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
        .overlay {
            if mosque.id == selectedID {
                RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(P.gold, lineWidth: 1.5)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture { selectedID = mosque.id }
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
    /// Public Overpass instances, tried in order: one busy server no longer means no mosques.
    private static let endpoints = [
        "https://overpass-api.de/api/interpreter",
        "https://overpass.private.coffee/api/interpreter",
        "https://overpass.kumi.systems/api/interpreter",
    ].compactMap(URL.init(string:))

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
        // A fresh, precise fix only when iOS already allows location; never a new prompt.
        let here = await fix.currentLocation()
        guard !Task.isCancelled else { return }
        let centre: CLLocation
        if let here {
            centre = here; origin = .device
        } else {
            centre = CLLocation(latitude: place.latitude, longitude: place.longitude); origin = .savedPlace
        }
        self.centre = centre.coordinate
        let around = "(around:\(Int(Self.radius)),\(centre.coordinate.latitude),\(centre.coordinate.longitude))"
        // Tagged Muslim places of worship, mosque buildings, and places of worship whose name says
        // مسجد/جامع but lack a religion tag (common in Saudi data). Universities are filtered later.
        let ql = """
        [out:json][timeout:25];
        (
          nwr["amenity"="place_of_worship"]["religion"~"^(muslim|islam|islamic)$"]\(around);
          nwr["building"="mosque"]\(around);
          nwr["amenity"="place_of_worship"][!"religion"]["name"~"مسجد|جامع|[Mm]osque|[Mm]asjid"]\(around);
        );
        out center tags 600;
        """
        var form = URLComponents()
        form.queryItems = [URLQueryItem(name: "data", value: ql)]
        let body = form.percentEncodedQuery?.data(using: .utf8)
        for endpoint in Self.endpoints {
            var request = URLRequest(url: endpoint, timeoutInterval: 30)
            request.httpMethod = "POST"
            request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
            request.setValue("Waqar iOS (mosque finder)", forHTTPHeaderField: "User-Agent")
            request.httpBody = body
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard !Task.isCancelled else { return }
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { continue }
                let decoded = try JSONDecoder().decode(OverpassResponse.self, from: data)
                let found = decoded.elements.compactMap { MosqueResult($0, origin: centre) }
                    .filter { $0.meters <= Self.radius && !MosqueText.isNotAMosque($0.name) }
                results = MosqueResult.mergingDuplicates(found).sorted { $0.meters < $1.meters }
                return
            } catch {
                guard !Task.isCancelled else { return }
            }
        }
        if results.isEmpty {
            errorMessage = "يحتاج البحث إلى اتصال بالإنترنت. أعد المحاولة عند توفر الاتصال."
        }
    }
}

private enum MosqueOrigin { case device, savedPlace }

/// One precise fix for distances when iOS allows location. It asks for permission only when the
/// user taps «موقعي» (D141). Coordinates stay on the device: they go only into the Overpass query
/// and are never logged or stored.
@MainActor
private final class MosqueFixProvider: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var waiting: CheckedContinuation<CLLocation?, Never>?
    private var generation = 0
    @Published private(set) var authorized = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        authorized = Self.allows(manager.authorizationStatus)
    }

    private static func allows(_ status: CLAuthorizationStatus) -> Bool {
        status == .authorizedWhenInUse || status == .authorizedAlways
    }

    /// From the «موقعي» button only. After a denial iOS will not ask again: open Settings instead.
    func requestPermission() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        default:
            break
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorized = Self.allows(manager.authorizationStatus)
    }

    func currentLocation() async -> CLLocation? {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways: break
        default: return nil
        }
        // A fix from the last two minutes is good enough and costs nothing.
        if let last = manager.location, -last.timestamp.timeIntervalSinceNow < 120,
           (0...100).contains(last.horizontalAccuracy) {
            return last
        }
        finish(nil)
        generation += 1
        let mine = generation
        return await withCheckedContinuation { continuation in
            waiting = continuation
            manager.requestLocation()
            // No fix within 6 s: fall back to the saved place rather than keep the user waiting.
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(6))
                if self?.generation == mine { self?.finish(nil) }
            }
        }
    }

    private func finish(_ location: CLLocation?) {
        waiting?.resume(returning: location)
        waiting = nil
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let best = locations.last { $0.horizontalAccuracy >= 0 && $0.horizontalAccuracy <= 500 }
        finish(best)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(nil)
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
    /// «جامعة» (university) and similar are not mosques even when tagged as places of worship.
    static func isNotAMosque(_ name: String?) -> Bool {
        guard let name else { return false }
        return ["جامعة", "جامعه", "University", "university", "كنيسة", "معبد"].contains { name.contains($0) }
    }

    /// For search: no harakat, alef forms and taa marbuta folded, lower case.
    static func fold(_ s: String) -> String {
        var t = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "ar"))
        for (a, b) in [("أ", "ا"), ("إ", "ا"), ("آ", "ا"), ("ة", "ه"), ("ى", "ي")] { t = t.replacingOccurrences(of: a, with: b) }
        return t
    }
}

/// One mosque from OpenStreetMap; shared with WaqarMosqueMap.
struct MosqueResult: Identifiable {
    let id: String
    /// The Arabic name when tagged, else the local name; nil when the map has none (never invented).
    let name: String?
    let street: String?
    let latitude: Double
    let longitude: Double
    let meters: CLLocationDistance
    /// Degrees from north, clockwise, from the search centre.
    let bearing: Double

    fileprivate init?(_ element: OverpassResponse.Element, origin: CLLocation) {
        guard let lat = element.lat ?? element.center?.lat, let lon = element.lon ?? element.center?.lon else { return nil }
        let tags = element.tags ?? [:]
        let raw = tags["name:ar"] ?? tags["name"] ?? tags["official_name"] ?? tags["alt_name:ar"] ?? tags["alt_name"] ?? tags["name:en"]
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

    /// The same mosque is often both a point and a building outline. Within 60 m, keep one,
    /// preferring the one with a name (then the outline's centre, which is the building).
    static func mergingDuplicates(_ all: [MosqueResult]) -> [MosqueResult] {
        let ordered = all.sorted { a, b in
            if (a.name != nil) != (b.name != nil) { return a.name != nil }
            return a.id < b.id
        }
        var kept: [MosqueResult] = []
        for item in ordered {
            let spot = CLLocation(latitude: item.latitude, longitude: item.longitude)
            let duplicate = kept.contains { other in
                let near = spot.distance(from: CLLocation(latitude: other.latitude, longitude: other.longitude)) < 60
                let sameName = item.name == nil || other.name == nil || MosqueText.fold(item.name!) == MosqueText.fold(other.name!)
                return near && sameName
            }
            if !duplicate { kept.append(item) }
        }
        return kept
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
