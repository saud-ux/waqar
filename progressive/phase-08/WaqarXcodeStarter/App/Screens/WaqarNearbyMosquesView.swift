import SwiftUI
import MapKit
import CoreLocation
import WaqarPrayerCore
import WaqarPresentationCore

/// A REAL MapKit local search, centred on the place the user already selected for prayer times.
/// Never requests a second location permission or invents mosque names, distances or hours.
/// This feature needs network for Apple Maps search; prayer times and Quran stay offline.
///
/// One Apple Maps search returns at most about 25 places, so a single «مسجد» search missed most
/// mosques in a city (owner, 2026-11-24, D91). The area within 10 km is now searched as five parts
/// (centre and four quarters) with four words («مسجد», «جامع», «mosque», «masjid»), all at once,
/// and every mosque found is merged, de-duplicated and listed nearest first.
struct WaqarNearbyMosquesView: View {
    @EnvironmentObject private var session: WaqarSession
    @State private var results: [MosqueResult] = []
    @State private var loading = false
    @State private var errorMessage: String?
    @State private var camera: MapCameraPosition = .automatic
    @State private var showCityPicker = false

    private var chosenPlace: WaqarResolvedPlace? { session.place }
    private var searchKey: String {
        guard let place = chosenPlace else { return "no-place" }
        return "\(place.latitude),\(place.longitude)"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "building.columns.fill")
                        .font(.title2)
                        .foregroundStyle(WaqarPalette.forest)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("المساجد القريبة")
                            .font(.title2.bold())
                            .foregroundStyle(WaqarPalette.ink)
                        Text(chosenPlace?.cityName ?? "حدّد مدينتك لعرض المساجد")
                            .font(.footnote)
                            .foregroundStyle(WaqarPalette.muted)
                    }
                    Spacer()
                    Button {
                        showCityPicker = true
                    } label: {
                        Label("تغيير المدينة", systemImage: "location")
                            .font(.caption.bold())
                    }
                    .accessibilityIdentifier("mosques.changeCity")
                }
                .padding(.top, 12)

                if let place = chosenPlace {
                    Map(position: $camera) {
                        ForEach(results) { mosque in
                            Marker(mosque.name, coordinate: mosque.coordinate)
                                .tint(WaqarPalette.forest)
                        }
                    }
                    .frame(height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: 22))
                    .accessibilityIdentifier("mosques.map")
                    .overlay(RoundedRectangle(cornerRadius: 22)
                        .stroke(WaqarPalette.sage.opacity(0.2)))

                    Text(place.source == .manualCity
                         ? "البحث حول مركز المدينة المختارة، وليس موقعك الحالي."
                         : "النتائج حول موقع المواقيت المحفوظ. قد يختلف موقعك الحالي.")
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)

                    if loading && results.isEmpty {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("جاري البحث عن مساجد في خرائط Apple…")
                                .foregroundStyle(WaqarPalette.muted)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(22)
                    } else if let errorMessage {
                        WaqarEmptyState(symbol: "wifi.exclamationmark", title: "تعذّر البحث",
                                        explanation: errorMessage)
                        Button("إعادة المحاولة") { Task { await search() } }
                            .buttonStyle(.borderedProminent)
                            .tint(WaqarPalette.forest)
                    } else if results.isEmpty {
                        WaqarEmptyState(symbol: "mappin.slash", title: "لا توجد نتائج في هذه المنطقة",
                                        explanation: "جرّب تغيير المدينة أو إعادة البحث. لا نعرض مساجد غير متحقّق منها.")
                    } else {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                WaqarSectionTitle(title: "المساجد في المنطقة")
                                Text("\(WaqarArabic.digits(results.count)) \(results.count == 1 ? "مسجد" : results.count == 2 ? "مسجدان" : (3...10).contains(results.count) ? "مساجد" : "مسجدًا") ضمن ١٠ كم، الأقرب أولًا")
                                    .font(.caption)
                                    .foregroundStyle(WaqarPalette.muted)
                                    .accessibilityIdentifier("mosques.count")
                            }
                            Spacer()
                            if loading {
                                // More of the area's searches are still arriving.
                                ProgressView()
                                    .accessibilityLabel("جاري البحث عن مساجد أخرى")
                            } else {
                                Button {
                                    Task { await search() }
                                } label: {
                                    Image(systemName: "arrow.clockwise")
                                }
                                .accessibilityLabel("تحديث نتائج المساجد")
                            }
                        }
                        LazyVStack(spacing: 12) {
                            ForEach(results) { mosque in
                                mosqueCard(mosque)
                            }
                        }
                        Text("المسافات تقديرية بخط مستقيم، وليست مسافة أو مدة الطريق، وبيانات الأماكن قد تتغير.")
                            .font(.caption2)
                            .foregroundStyle(WaqarPalette.muted)
                    }
                } else {
                    WaqarEmptyState(symbol: "location.slash", title: "الموقع غير محدد",
                                    explanation: "اختر مدينتك أولًا من وقار. لن نطلب إذن الموقع تلقائيًا.")
                    Button("اختيار المدينة") { showCityPicker = true }
                        .buttonStyle(.borderedProminent)
                        .tint(WaqarPalette.forest)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(WaqarPalette.ivory.ignoresSafeArea())
        .navigationTitle("المساجد القريبة")
        .navigationBarTitleDisplayMode(.inline)
        // The Home art hides its own bar; a pushed discovery screen needs a visible back button.
        .toolbar(.visible, for: .navigationBar)
        .task(id: searchKey) { await search() }
        .sheet(isPresented: $showCityPicker) {
            NavigationStack { CityPickerView() }
                .environment(\.layoutDirection, .rightToLeft)
        }
    }

    private func mosqueCard(_ mosque: MosqueResult) -> some View {
        WaqarSurface(padding: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "building.columns")
                    .font(.title3)
                    .foregroundStyle(WaqarPalette.forest)
                    .frame(width: 36, height: 36)
                    .background(WaqarPalette.sageSoft, in: RoundedRectangle(cornerRadius: 11))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(mosque.name)
                        .font(.headline)
                        .foregroundStyle(WaqarPalette.ink)
                    if let address = mosque.address, !address.isEmpty {
                        Text(address)
                            .font(.caption)
                            .foregroundStyle(WaqarPalette.muted)
                            .lineLimit(2)
                    }
                    Text(mosque.distanceDescription)
                        .font(.caption)
                        .foregroundStyle(WaqarPalette.muted)
                    Button {
                        mosque.mapItem.openInMaps(launchOptions: [
                            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking
                        ])
                    } label: {
                        Label("الاتجاهات", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                            .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityIdentifier("mosques.directions")
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityIdentifier("mosques.result")
    }

    private static let radius: CLLocationDistance = 10_000
    private static let maxResults = 80

    @MainActor
    private func search() async {
        guard let place = chosenPlace else {
            results = []
            errorMessage = nil
            loading = false
            return
        }
        let center = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
        // About 10 km around the centre; longitude degrees shrink away from the equator.
        let lonScale = max(0.2, cos(place.latitude * .pi / 180))
        camera = .region(MKCoordinateRegion(center: center,
                                            span: MKCoordinateSpan(latitudeDelta: 0.12, longitudeDelta: 0.12 / lonScale)))
        loading = true
        errorMessage = nil
        results = []
        defer { loading = false }

        // The centre and four quarters, each searched with every word.
        let offsets: [(lat: Double, lon: Double)] = [(0, 0), (0.045, 0.045), (0.045, -0.045), (-0.045, 0.045), (-0.045, -0.045)]
        var jobs: [(query: String, region: MKCoordinateRegion)] = []
        for query in MosqueNameFilter.queries {
            for offset in offsets {
                let part = CLLocationCoordinate2D(latitude: center.latitude + offset.lat,
                                                  longitude: center.longitude + offset.lon / lonScale)
                jobs.append((query, MKCoordinateRegion(center: part,
                                                       span: MKCoordinateSpan(latitudeDelta: 0.07, longitudeDelta: 0.07 / lonScale))))
            }
        }

        let origin = CLLocation(latitude: place.latitude, longitude: place.longitude)
        var byKey: [String: MosqueResult] = [:]
        var failures = 0
        await withTaskGroup(of: (items: [MKMapItem], failed: Bool).self) { group in
            for job in jobs {
                group.addTask {
                    let request = MKLocalSearch.Request()
                    request.naturalLanguageQuery = job.query
                    request.region = job.region
                    request.resultTypes = .pointOfInterest
                    do {
                        let items = try await MKLocalSearch(request: request).start().mapItems
                        return (items.filter { MosqueNameFilter.accepts($0, query: job.query) }, false)
                    } catch {
                        // «No places found» is an answer, not a failure.
                        let notFound = (error as? MKError)?.code == .placemarkNotFound
                        return ([], !notFound)
                    }
                }
            }
            for await batch in group {
                guard !Task.isCancelled else { return }
                if batch.failed { failures += 1 }
                for item in batch.items {
                    guard let name = item.name, !name.trimmingCharacters(in: .whitespaces).isEmpty,
                          let position = item.placemark.location else { continue }
                    let meters = origin.distance(from: position)
                    // The search region is a hint; never present faraway places as nearby.
                    guard meters <= Self.radius else { continue }
                    // The same mosque from several searches: same name within about 50 m.
                    let folded = name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                    let key = "\(folded)|\(Int((position.coordinate.latitude * 2000).rounded()))|\(Int((position.coordinate.longitude * 2000).rounded()))"
                    guard byKey[key] == nil else { continue }
                    byKey[key] = MosqueResult(id: key, name: name, mapItem: item, meters: meters,
                                              address: item.placemark.title)
                }
                // Show what has arrived so far, nearest first.
                results = Array(byKey.values.sorted { $0.meters < $1.meters }.prefix(Self.maxResults))
            }
        }
        guard !Task.isCancelled else { return }
        if results.isEmpty && failures == jobs.count {
            errorMessage = "يحتاج البحث إلى اتصال بالإنترنت وخدمة خرائط Apple. أعد المحاولة عند توفر الاتصال."
        }
    }
}

/// Which Apple Maps results count as mosques. Not tied to the main actor: the area's searches run in
/// parallel and filter their own results.
private enum MosqueNameFilter {
    /// Words Apple Maps knows mosques by, in Arabic and English.
    static let queries = ["مسجد", "جامع", "mosque", "masjid"]
    /// Searches whose results are kept as they are; the other words must also appear in the name.
    static let broadQueries: Set<String> = ["مسجد", "mosque"]
    static let mosqueWords = ["مسجد", "جامع", "مصلى", "mosque", "masjid", "masjed", "jami", "musalla"]
    /// «جامع» also matches «جامعة» (university); those and other look-alikes are dropped.
    static let notMosqueWords = ["جامعة", "university", "college", "كلية"]

    static func accepts(_ item: MKMapItem, query: String) -> Bool {
        guard let name = item.name?.lowercased() else { return false }
        if notMosqueWords.contains(where: { name.contains($0) }) { return false }
        return broadQueries.contains(query) || mosqueWords.contains(where: { name.contains($0) })
    }
}

private struct MosqueResult: Identifiable {
    let id: String
    let name: String
    let mapItem: MKMapItem
    let meters: CLLocationDistance
    let address: String?
    var coordinate: CLLocationCoordinate2D { mapItem.placemark.coordinate }

    var distanceDescription: String {
        let distance = meters < 1000
            ? "\(Int(meters.rounded())) متر تقريبًا"
            : String(format: "%.1f كم تقريبًا", meters / 1000)
        return distance
    }
}
