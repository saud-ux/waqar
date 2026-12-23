import Foundation
import WaqarWords

/// One entry of the bundled offline city list (GeoNames, CC BY 4.0; some Arabic labels from
/// Wikidata, CC0). See docs/content/CITY_DATASET_REPORT.md. Prayer days for a city are always
/// computed in `timeZoneIdentifier`, never in the device's time zone.
public struct WaqarCity: Identifiable, Hashable, Sendable {
    public let id: Int                  // GeoNames ID, stable across dataset refreshes
    public let nameArabic: String       // empty when no verified Arabic name exists
    public let nameEnglish: String
    public let countryCode: String      // ISO 3166-1 alpha-2
    public let countryArabic: String
    public let countryEnglish: String
    public let regionArabic: String
    public let regionEnglish: String
    public let latitude: Double
    public let longitude: Double
    public let timeZoneIdentifier: String
    public let population: Int

    /// D243: also for the control panel's extra places.
    public init(id: Int, nameArabic: String, nameEnglish: String, countryCode: String, countryArabic: String,
                countryEnglish: String, regionArabic: String, regionEnglish: String, latitude: Double, longitude: Double,
                timeZoneIdentifier: String, population: Int) {
        self.id = id
        self.nameArabic = nameArabic
        self.nameEnglish = nameEnglish
        self.countryCode = countryCode
        self.countryArabic = countryArabic
        self.countryEnglish = countryEnglish
        self.regionArabic = regionArabic
        self.regionEnglish = regionEnglish
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneIdentifier = timeZoneIdentifier
        self.population = population
    }

    public var displayName: String { Self.shown(nameArabic, nameEnglish) }
    public var countryDisplayName: String { Self.shown(countryArabic, countryEnglish) }
    public var regionDisplayName: String { Self.shown(regionArabic, regionEnglish) }
    /// The list has Arabic and English names; a language written in Arabic letters reads the Arabic one.
    private static func shown(_ arabic: String, _ english: String) -> String {
        if WaqarWords.isRightToLeft { return arabic.isEmpty ? english : arabic }
        return english.isEmpty ? arabic : english
    }
    public var coordinates: WaqarCoordinates? { WaqarCoordinates(latitude: latitude, longitude: longitude) }
}

/// Search folding for city names. Applies ONLY to search keys; displayed names are never changed.
/// أ/إ/آ/ٱ → ا, ى → ي, ة → ه, ؤ → و, ئ → ي; harakat, tatweel, Latin accents and invisible bidi
/// controls are dropped; Latin letters are lower-cased; punctuation becomes a space.
public enum WaqarSearchNormalizer {
    public static func key(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for scalar in text.decomposedStringWithCanonicalMapping.unicodeScalars {
            if CharacterSet.nonBaseCharacters.contains(scalar) { continue }
            switch scalar.value {
            case 0x0640, 0x061C, 0x200B...0x200F, 0x202A...0x202E, 0x2066...0x2069, 0xFEFF:
                continue
            case 0x0622, 0x0623, 0x0625, 0x0671: out.append("ا")
            case 0x0649, 0x0626: out.append("ي")
            case 0x0629: out.append("ه")
            case 0x0624: out.append("و")
            case 0x002D, 0x0027, 0x2018, 0x2019, 0x002E, 0x002C, 0x060C, 0x0028, 0x0029: out.append(" ")
            default: out.append(scalar)
            }
        }
        return String(out).lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }
}

public enum WaqarCityCatalogError: Error, Equatable {
    case unreadable
    case empty
}

/// The offline city list with an in-memory search index (built once at load).
public struct WaqarCityCatalog: Sendable {
    public let cities: [WaqarCity]
    public let attribution: String
    /// Rows dropped at load because their time zone or coordinates were invalid.
    public let rejectedCount: Int
    private let searchKeys: [[String]]
    /// Region name per city (Arabic without «منطقة», and English without "Region"/"Province"), so
    /// that typing a region such as «الجوف» lists the places in it (D95).
    private let regionKeys: [[String]]
    /// Places reviewed by the owner (dataset source "o", D94/D95): listed before other places of
    /// the same population, so a region's towns come before its unnamed hamlets.
    private let reviewed: Set<Int>
    private let indexByID: [Int: Int]

    private struct File: Decodable {
        let attribution: String
        let zones: [String]
        let countries: [String: [String]]
        let regions: [String: [String]]
        let cities: [Row]
    }

    /// [geonameid, name_ar, name_en, country, region, lat, lon, zone, population, name_ar_source]
    private struct Row: Decodable {
        let id: Int, nameArabic: String, nameEnglish: String, country: String, region: String
        let latitude: Double, longitude: Double, zone: Int, population: Int, source: String
        init(from decoder: Decoder) throws {
            var c = try decoder.unkeyedContainer()
            id = try c.decode(Int.self)
            nameArabic = try c.decode(String.self)
            nameEnglish = try c.decode(String.self)
            country = try c.decode(String.self)
            region = try c.decode(String.self)
            latitude = try c.decode(Double.self)
            longitude = try c.decode(Double.self)
            zone = try c.decode(Int.self)
            population = try c.decode(Int.self)
            source = try c.isAtEnd ? "" : c.decode(String.self)
        }
    }

    public init(data: Data) throws {
        guard let file = try? JSONDecoder().decode(File.self, from: data) else { throw WaqarCityCatalogError.unreadable }
        var cities: [WaqarCity] = []
        var reviewed = Set<Int>()
        var rejected = 0
        for row in file.cities {
            guard file.zones.indices.contains(row.zone),
                  TimeZone(identifier: file.zones[row.zone]) != nil,
                  WaqarCoordinates(latitude: row.latitude, longitude: row.longitude) != nil,
                  !row.nameEnglish.isEmpty else { rejected += 1; continue }
            let country = file.countries[row.country] ?? ["", row.country]
            let region = file.regions[row.region] ?? ["", ""]
            cities.append(WaqarCity(id: row.id, nameArabic: row.nameArabic, nameEnglish: row.nameEnglish,
                                    countryCode: row.country,
                                    countryArabic: country.first ?? "", countryEnglish: country.last ?? row.country,
                                    regionArabic: region.first ?? "", regionEnglish: region.last ?? "",
                                    latitude: row.latitude, longitude: row.longitude,
                                    timeZoneIdentifier: file.zones[row.zone], population: row.population))
            if row.source == "o" { reviewed.insert(row.id) }
        }
        guard !cities.isEmpty else { throw WaqarCityCatalogError.empty }
        self.init(cities: cities, attribution: file.attribution, rejectedCount: rejected, reviewed: reviewed)
    }

    public init(cities: [WaqarCity], attribution: String = "", rejectedCount: Int = 0, reviewed: Set<Int> = []) {
        self.cities = cities
        self.attribution = attribution
        self.rejectedCount = rejectedCount
        self.searchKeys = cities.map { city in
            var keys = [WaqarSearchNormalizer.key(city.nameArabic), WaqarSearchNormalizer.key(city.nameEnglish)]
            // "رياض" should rank like a prefix match of "الرياض": also index the name without the article.
            if let arabic = keys.first, arabic.hasPrefix("ال"), arabic.count > 3 { keys.append(String(arabic.dropFirst(2))) }
            return keys.filter { !$0.isEmpty }
        }
        self.regionKeys = cities.map { city in
            var arabic = WaqarSearchNormalizer.key(city.regionArabic)
            if arabic.hasPrefix("منطقه ") { arabic = String(arabic.dropFirst("منطقه ".count)) }
            var english = WaqarSearchNormalizer.key(city.regionEnglish)
            for suffix in [" region", " province"] where english.hasSuffix(suffix) { english = String(english.dropLast(suffix.count)) }
            return [arabic, english].filter { !$0.isEmpty }
        }
        self.reviewed = reviewed
        var index: [Int: Int] = [:]
        for (i, city) in cities.enumerated() where index[city.id] == nil { index[city.id] = i }
        self.indexByID = index
    }

    public func city(id: Int) -> WaqarCity? { indexByID[id].map { cities[$0] } }

    /// D243: this list with the control panel's extra places after it (an id already listed is skipped).
    public func adding(_ extra: [WaqarCity]) -> WaqarCityCatalog {
        let new = extra.filter { indexByID[$0.id] == nil }
        guard !new.isEmpty else { return self }
        return WaqarCityCatalog(cities: cities + new, attribution: attribution, rejectedCount: rejectedCount, reviewed: reviewed)
    }

    /// Nearest listed place (great-circle distance), used for the offline time-zone fallback.
    public func nearest(to point: WaqarCoordinates) -> (city: WaqarCity, distanceKm: Double)? {
        var best: (city: WaqarCity, distanceKm: Double)?
        for city in cities {
            guard let c = city.coordinates else { continue }
            let km = point.distanceMeters(to: c) / 1000
            if best == nil || km < best!.distanceKm { best = (city, km) }
        }
        return best
    }

    /// Every listed place within `radiusKm`, nearest first (used to detect time-zone borders).
    public func nearby(to point: WaqarCoordinates, withinKm radiusKm: Double) -> [(city: WaqarCity, distanceKm: Double)] {
        var found: [(city: WaqarCity, distanceKm: Double)] = []
        for city in cities {
            guard let c = city.coordinates else { continue }
            let km = point.distanceMeters(to: c) / 1000
            if km <= radiusKm { found.append((city, km)) }
        }
        return found.sorted { $0.distanceKm < $1.distanceKm }
    }

    /// Exact name of a populated place, then exact name or region, then prefix, then word prefix,
    /// then substring; ties by population, then owner-reviewed places, then places with an Arabic
    /// name, then ID.
    public func search(_ query: String, limit: Int = 50) -> [WaqarCity] {
        let q = WaqarSearchNormalizer.key(query)
        guard !q.isEmpty, limit > 0 else { return [] }
        var scored: [(rank: Int, index: Int)] = []
        for (i, keys) in searchKeys.enumerated() {
            var rank = Int.max
            for key in keys {
                // An exact name match of an unpopulated place ranks with the region matches (1),
                // so «الجوف» lists the region's towns before a hamlet of the same name elsewhere.
                if key == q { rank = min(rank, cities[i].population > 0 ? 0 : 1) }
                else if key.hasPrefix(q) { rank = min(rank, 2) }
                else if key.contains(" " + q) { rank = min(rank, 3) }
                else if key.contains(q) { rank = min(rank, 4) }
            }
            // The whole query names the city's region (D95).
            if q.count >= 3, regionKeys[i].contains(q) { rank = min(rank, 1) }
            if rank != Int.max { scored.append((rank, i)) }
        }
        scored.sort { a, b in
            if a.rank != b.rank { return a.rank < b.rank }
            let ca = cities[a.index], cb = cities[b.index]
            if ca.population != cb.population { return ca.population > cb.population }
            let ra = reviewed.contains(ca.id), rb = reviewed.contains(cb.id)
            if ra != rb { return ra }
            let na = !ca.nameArabic.isEmpty, nb = !cb.nameArabic.isEmpty
            if na != nb { return na }
            return ca.id < cb.id
        }
        return scored.prefix(limit).map { cities[$0.index] }
    }
}
