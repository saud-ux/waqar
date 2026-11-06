import SwiftUI
import MapKit
import CoreLocation
import WaqarPrayerCore

/// A REAL MapKit local search, centred on the place the user already selected for prayer times.
/// Never requests a second location permission or invents mosque names, distances or hours.
/// This feature needs network for Apple Maps search; prayer times and Quran stay offline.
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

                    if loading {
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
                            WaqarSectionTitle(title: "المساجد في المنطقة")
                            Spacer()
                            Button {
                                Task { await search() }
                            } label: {
                                Image(systemName: "arrow.clockwise")
                            }
                            .accessibilityLabel("تحديث نتائج المساجد")
                        }
                        ForEach(results) { mosque in
                            mosqueCard(mosque)
                        }
                        Text("المسافات تقديرية بخط مستقيم، وليست مسافة أو مدة الطريق. بيانات الأماكن من خرائط Apple وقد تتغير.")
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

    @MainActor
    private func search() async {
        guard let place = chosenPlace else {
            results = []
            errorMessage = nil
            loading = false
            return
        }
        let center = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
        let region = MKCoordinateRegion(center: center,
                                        span: MKCoordinateSpan(latitudeDelta: 0.065, longitudeDelta: 0.065))
        camera = .region(region)
        loading = true
        errorMessage = nil
        results = []
        defer { loading = false }

        do {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = "مسجد"
            request.region = region
            request.resultTypes = .pointOfInterest
            var items = try await MKLocalSearch(request: request).start().mapItems
            // MapKit's Arabic search terms can return no data outside Arabic locales.
            // An English fallback improves worldwide coverage without inventing places.
            if items.isEmpty, !Task.isCancelled {
                request.naturalLanguageQuery = "mosque"
                items = try await MKLocalSearch(request: request).start().mapItems
            }
            guard !Task.isCancelled else { return }
            let origin = CLLocation(latitude: place.latitude, longitude: place.longitude)
            var unique = Set<String>()
            results = items.compactMap { item -> MosqueResult? in
                guard let name = item.name, !name.trimmingCharacters(in: .whitespaces).isEmpty,
                      let position = item.placemark.location else { return nil }
                let key = "\(name.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current))|\(Int(position.coordinate.latitude * 10000))|\(Int(position.coordinate.longitude * 10000))"
                guard unique.insert(key).inserted else { return nil }
                let meters = origin.distance(from: position)
                // The search region is a hint; avoid presenting faraway results as nearby.
                guard meters <= 12_000 else { return nil }
                return MosqueResult(id: key, name: name, mapItem: item, meters: meters,
                                    address: item.placemark.title)
            }
            .sorted { $0.meters < $1.meters }
            .prefix(20)
            .map { $0 }
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = "يحتاج البحث إلى اتصال بالإنترنت وخدمة خرائط Apple. أعد المحاولة عند توفر الاتصال."
        }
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
