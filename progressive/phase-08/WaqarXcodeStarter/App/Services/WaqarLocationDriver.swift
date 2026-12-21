// iOS CoreLocation adapter. Called only after the user's explicit choice (Home is shown first).
// NEVER logs coordinates. City-level accuracy only; no continuous GPS.
import Foundation
import CoreLocation
import UIKit
import WaqarPrayerCore

// CLLocationManager calls its delegate on the run loop of the thread that created it. This
// driver creates its manager on the main actor, so callbacks arrive on the main thread;
// `@preconcurrency` lets the main-actor methods satisfy the delegate protocol and adds a
// runtime main-actor check instead of silently racing.
@MainActor
public final class WaqarLocationDriver: NSObject, @preconcurrency CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    public var onLocation: ((CLLocation, WaqarLocationEvent) -> Void)?
    public var onAuthorization: ((WaqarLocationAuthorization) -> Void)?
    /// A transient failure. The caller keeps its last valid place (never clears it).
    public var onError: (() -> Void)?
    private var userSelectedAlways = false
    private var escalationRequested = false
    /// false while a manual city is selected: no fixes are requested and travel monitoring stops.
    public var automaticMode = true {
        didSet {
            if automaticMode { resumeTravelUpdatesIfAllowed() } else { stopTravelUpdates() }
        }
    }

    /// The user's own choice in «الموقع» (D222). iOS keeps its «Always» permission after the switch is
    /// turned off, so the app itself stops the travel updates.
    public var travelUpdatesWanted = true {
        didSet {
            if travelUpdatesWanted { resumeTravelUpdatesIfAllowed() } else { stopTravelUpdates() }
        }
    }

    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer // city-level suffices for prayer calculation
        manager.pausesLocationUpdatesAutomatically = true
    }

    public var authorization: WaqarLocationAuthorization { Self.map(manager.authorizationStatus) }

    public nonisolated static func map(_ status: CLAuthorizationStatus) -> WaqarLocationAuthorization {
        switch status {
        case .notDetermined: return .notDetermined
        case .authorizedWhenInUse: return .whenInUse
        case .authorizedAlways: return .always
        case .restricted: return .restricted
        case .denied: return .denied
        @unknown default: return .denied
        }
    }

    /// "تحديد الموقع أثناء الاستخدام". Prompts only when iOS has never asked; after a denial the UI
    /// offers iOS Settings instead of prompting again.
    public func selectedWhenInUse() {
        userSelectedAlways = false
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways: refreshOnAppOpen()
        default: break
        }
    }

    /// "السماح بالتحديثات أثناء السفر". iOS grants Always in stages (While Using first) and may
    /// decline the upgrade; the app never promises immediate background updates.
    public func selectedAlways() {
        userSelectedAlways = true
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse where !escalationRequested:
            escalationRequested = true
            manager.requestAlwaysAuthorization()
        case .authorizedWhenInUse:
            refreshOnAppOpen()
        case .authorizedAlways:
            resumeTravelUpdatesIfAllowed()
            refreshOnAppOpen()
        default:
            break
        }
    }

    /// One city-level fix (no continuous updates). Ignored without permission.
    public func refreshOnAppOpen() {
        guard automaticMode, manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse else { return }
        manager.requestLocation()
    }

    /// Manual city selected: stop background monitoring until the user returns to automatic.
    public func stopTravelUpdates() {
        manager.stopMonitoringSignificantLocationChanges()
    }

    public func resumeTravelUpdatesIfAllowed() {
        if automaticMode, travelUpdatesWanted, manager.authorizationStatus == .authorizedAlways { manager.startMonitoringSignificantLocationChanges() }
    }

    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        onAuthorization?(Self.map(manager.authorizationStatus))
        switch manager.authorizationStatus {
        case .authorizedAlways:
            resumeTravelUpdatesIfAllowed()
            refreshOnAppOpen()
        case .authorizedWhenInUse:
            manager.stopMonitoringSignificantLocationChanges()
            if userSelectedAlways && !escalationRequested {
                escalationRequested = true
                manager.requestAlwaysAuthorization()
            }
            refreshOnAppOpen()
        default:
            manager.stopMonitoringSignificantLocationChanges()
        }
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let newest = locations.last else { return }
        let event: WaqarLocationEvent = UIApplication.shared.applicationState == .active ? .openedApp : .significantChangeBackground
        onLocation?(newest, event)
    }

    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Keep the user's last valid city; the UI offers manual selection.
        onError?()
    }
}
