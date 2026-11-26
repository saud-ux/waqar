import SwiftUI
import UIKit
import CoreLocation
import MapLibre

/// The nearby-mosques map (owner, 2026-11-26, D141): MapLibre Native with OpenFreeMap vector
/// tiles (OpenStreetMap data, no API key, no Apple Maps). One pin per mosque from the same
/// Overpass results as the list; the blue dot is the phone's own position, shown only when iOS
/// already allows location (or after the user taps «موقعي»). Tapping a pin selects that mosque;
/// the SwiftUI screen shows its card. The map's own attribution button stays visible (ODbL).
struct WaqarMosqueMap: UIViewRepresentable {
    let mosques: [MosqueResult]
    /// Where the search was made from: the map opens here.
    let centre: CLLocationCoordinate2D
    @Binding var selectedID: String?
    /// true only when iOS already allows location: MapLibre would otherwise ask for it itself.
    let showsUser: Bool
    /// Changes when the user taps «موقعي»: the map follows the blue dot again.
    let followToken: Int
    let dark: Bool
    /// The parts of the map covered by the floating title (top) and the list panel (bottom):
    /// centring and the MapLibre logo/attribution stay inside the visible part (D142).
    var insets: UIEdgeInsets = .zero

    static let lightStyle = URL(string: "https://tiles.openfreemap.org/styles/positron")!
    static let darkStyle = URL(string: "https://tiles.openfreemap.org/styles/dark")!

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MLNMapView {
        let map = MLNMapView(frame: .zero, styleURL: dark ? Self.darkStyle : Self.lightStyle)
        map.delegate = context.coordinator
        map.automaticallyAdjustsContentInset = false
        // North stays up: there is no room for a compass between the title and the panel.
        map.allowsRotating = false
        map.allowsTilting = false
        map.compassView.compassVisibility = .hidden
        map.showsUserHeadingIndicator = true
        map.contentInset = insets
        map.setCenter(centre, zoomLevel: 14, animated: false)
        map.showsUserLocation = showsUser
        map.accessibilityIdentifier = "mosques.map"
        context.coordinator.dark = dark
        context.coordinator.centre = centre
        context.coordinator.followToken = followToken
        context.coordinator.insets = insets
        context.coordinator.sync(map, mosques: mosques)
        return map
    }

    func updateUIView(_ map: MLNMapView, context: Context) {
        let c = context.coordinator
        c.parent = self
        if c.dark != dark {
            c.dark = dark
            c.styleFailed = false
            map.styleURL = dark ? Self.darkStyle : Self.lightStyle
            // Pin images are per theme: re-add the pins so they take the new colours.
            map.removeAnnotations(Array(c.pins.values))
            c.pins = [:]
            c.selectedID = nil
        }
        if map.showsUserLocation != showsUser { map.showsUserLocation = showsUser }
        if c.insets != insets {
            c.insets = insets
            map.contentInset = insets
        }
        // Logo and «i» sit just above the panel's resting edge (ODbL credit stays visible).
        let above = CGPoint(x: 10, y: max(8, insets.bottom - map.safeAreaInsets.bottom + 8))
        if map.logoViewMargins != above {
            map.logoViewMargins = above
            map.attributionButtonMargins = above
        }
        if c.centre.latitude != centre.latitude || c.centre.longitude != centre.longitude {
            c.centre = centre
            map.setCenter(centre, zoomLevel: max(map.zoomLevel, 13.5), animated: true)
        }
        c.sync(map, mosques: mosques)
        if c.followToken != followToken {
            c.followToken = followToken
            if let here = map.userLocation?.location?.coordinate, CLLocationCoordinate2DIsValid(here) {
                map.setCenter(here, zoomLevel: max(map.zoomLevel, 15), animated: true)
            }
            map.userTrackingMode = .follow
        }
        if c.selectedID != selectedID {
            c.selectedID = selectedID
            if let id = selectedID, let pin = c.pins[id] {
                map.selectAnnotation(pin, animated: false, completionHandler: nil)
                map.setCenter(pin.coordinate, zoomLevel: max(map.zoomLevel, 15), animated: true)
            } else {
                map.selectedAnnotations.forEach { map.deselectAnnotation($0, animated: false) }
            }
        }
    }

    final class MosquePin: MLNPointAnnotation {
        var mosqueID = ""
        var named = true
    }

    final class Coordinator: NSObject, MLNMapViewDelegate {
        var parent: WaqarMosqueMap
        var pins: [String: MosquePin] = [:]
        var dark = false
        var styleFailed = false
        var centre = CLLocationCoordinate2D()
        var followToken = 0
        var selectedID: String?
        var insets: UIEdgeInsets = .zero

        init(_ parent: WaqarMosqueMap) { self.parent = parent }

        /// Adds and removes pins so they match the list exactly (no full reload when unchanged).
        func sync(_ map: MLNMapView, mosques: [MosqueResult]) {
            let wanted = Dictionary(uniqueKeysWithValues: mosques.map { ($0.id, $0) })
            let gone = pins.keys.filter { wanted[$0] == nil }
            if !gone.isEmpty {
                map.removeAnnotations(gone.compactMap { pins[$0] })
                gone.forEach { pins[$0] = nil }
            }
            let added: [MosquePin] = mosques.filter { pins[$0.id] == nil }.map { mosque in
                let pin = MosquePin()
                pin.mosqueID = mosque.id
                pin.named = mosque.name != nil
                pin.coordinate = CLLocationCoordinate2D(latitude: mosque.latitude, longitude: mosque.longitude)
                pin.title = mosque.name ?? "مسجد بلا اسم في الخريطة"
                pin.subtitle = mosque.distanceText
                pins[mosque.id] = pin
                return pin
            }
            if !added.isEmpty { map.addAnnotations(added) }
        }

        // The card is SwiftUI's; MapLibre's own callout stays hidden.
        func mapView(_ mapView: MLNMapView, annotationCanShowCallout annotation: MLNAnnotation) -> Bool { false }

        func mapView(_ mapView: MLNMapView, imageFor annotation: MLNAnnotation) -> MLNAnnotationImage? {
            guard let pin = annotation as? MosquePin else { return nil }
            let key = "mosque-\(pin.named ? "named" : "unnamed")-\(dark ? "dark" : "light")"
            if let reused = mapView.dequeueReusableAnnotationImage(withIdentifier: key) { return reused }
            return MLNAnnotationImage(image: Self.pinImage(named: pin.named, dark: dark), reuseIdentifier: key)
        }

        func mapView(_ mapView: MLNMapView, didSelect annotation: MLNAnnotation) {
            guard let pin = annotation as? MosquePin else { return }
            selectedID = pin.mosqueID
            DispatchQueue.main.async { self.parent.selectedID = pin.mosqueID }
        }

        func mapView(_ mapView: MLNMapView, didDeselect annotation: MLNAnnotation) {
            guard let pin = annotation as? MosquePin, selectedID == pin.mosqueID else { return }
            selectedID = nil
            DispatchQueue.main.async {
                if self.parent.selectedID == pin.mosqueID { self.parent.selectedID = nil }
            }
        }

        /// If the dark style is unavailable, fall back to the light one rather than a blank map.
        func mapViewDidFailLoadingMap(_ mapView: MLNMapView, withError error: Error) {
            guard dark, !styleFailed else { return }
            styleFailed = true
            mapView.styleURL = WaqarMosqueMap.lightStyle
        }

        /// A round pin: forest green (gold at night) with a white dome; unnamed ones are paler.
        static func pinImage(named: Bool, dark: Bool) -> UIImage {
            // Twice the pin's height, pin in the top half: MapLibre centres the image on the
            // mosque, so the tip (y = 36) lands exactly on it.
            let size = CGSize(width: 34, height: 72)
            let fill = dark ? UIColor(red: 0.85, green: 0.71, blue: 0.43, alpha: 1)
                            : UIColor(red: 0.145, green: 0.302, blue: 0.196, alpha: 1)
            let glyph = dark ? UIColor(red: 0.10, green: 0.08, blue: 0.03, alpha: 1) : UIColor.white
            let image = UIGraphicsImageRenderer(size: size).image { _ in
                let circle = CGRect(x: 3, y: 1, width: 28, height: 28)
                let tip = UIBezierPath()
                tip.move(to: CGPoint(x: 11, y: 25))
                tip.addLine(to: CGPoint(x: 17, y: 36))
                tip.addLine(to: CGPoint(x: 23, y: 25))
                tip.close()
                fill.withAlphaComponent(named ? 1 : 0.55).setFill()
                tip.fill()
                let disc = UIBezierPath(ovalIn: circle)
                disc.fill()
                UIColor.white.withAlphaComponent(0.9).setStroke()
                disc.lineWidth = 2
                disc.stroke()
                let config = UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
                if let symbol = UIImage(systemName: "moon.stars.fill", withConfiguration: config)?
                    .withTintColor(glyph, renderingMode: .alwaysOriginal) {
                    let s = symbol.size
                    symbol.draw(in: CGRect(x: circle.midX - s.width / 2, y: circle.midY - s.height / 2,
                                           width: s.width, height: s.height))
                }
            }
            return image
        }
    }
}
