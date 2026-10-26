// iOS CoreLocation adapter. Call only after presenting the home UI and an explicit user choice.
// NEVER log exact coordinates; honor manual city override and denial.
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
    public var onAuthorization: ((CLAuthorizationStatus) -> Void)?
    private var userSelectedAlways = false
    private var escalationRequested = false

    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer // city-level suffices for prayer calculation
    }

    public func selectedWhenInUse() {
        userSelectedAlways = false
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        else if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            refreshOnAppOpen()
        }
    }

    public func selectedAlways() {
        userSelectedAlways = true
        // iOS may show a two-step prompt and can decline escalation.
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        else if manager.authorizationStatus == .authorizedWhenInUse && !escalationRequested {
            escalationRequested = true
            manager.requestAlwaysAuthorization()
        }
        else if manager.authorizationStatus == .authorizedAlways { manager.startMonitoringSignificantLocationChanges() }
    }

    public func refreshOnAppOpen() {
        guard manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse else { return }
        manager.requestLocation()
    }

    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        onAuthorization?(manager.authorizationStatus)
        if manager.authorizationStatus == .authorizedAlways {
            manager.startMonitoringSignificantLocationChanges()
        } else {
            manager.stopMonitoringSignificantLocationChanges()
            if manager.authorizationStatus == .authorizedWhenInUse && userSelectedAlways && !escalationRequested {
                escalationRequested = true
                manager.requestAlwaysAuthorization()
            }
        }
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let newest = locations.last else { return }
        let event: WaqarLocationEvent = UIApplication.shared.applicationState == .active ? .openedApp : .significantChangeBackground
        onLocation?(newest, event)
    }

    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Do not clear the user's last known valid city; offer manual city selection.
    }
}
