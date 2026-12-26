import AudioToolbox
import CoreLocation
import CoreMotion
import Foundation
import UIKit
import UserNotifications
import WaqarWords

/// The one Umrah of the app (D228), shared by the screen and the phone's readings. Every change is saved
/// at once under `waqar.umrah.progress.v1`, so a closed app loses no round; the counter then asks about
/// the round being walked.
///
/// While a counted step is walked (and in «يعدّ تلقائيًا» or «أكّد كل شوط بضغطة») it reads the precise
/// location every second, the pedometer and the device motion, and feeds the engine twice a second.
/// The updates were started from the open screen with «While Using» permission, and the app keeps them
/// with the phone locked through the `location` background mode (blue pill in the status bar); no
/// «Always» permission is asked. With the app in the background a question, a late start and each round
/// are shown as one local notification that replaces itself, with a vibration.
///
/// D238: the Live Activity on the Lock Screen and in the Dynamic Island is `WaqarUmrahActivity`.
@MainActor
final class WaqarUmrahLive: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
    static let shared = WaqarUmrahLive()

    @Published private(set) var version = 0
    /// The location signal: 0 strong, 1 medium, 2 weak or none.
    @Published private(set) var signal = 0

    private(set) var run: WaqarUmrahRun
    private let defaults = UserDefaults.standard
    private var lastSaved: String?
    private var lastCue = 0
    private let location = CLLocationManager()
    private let pedometer = CMPedometer()
    private let motionManager = CMMotionManager()
    private var feed = WaqarMotionFeed()
    private var fix: WaqarUmrahFix?
    private var lastFixAt = -1e9
    private var lastAccuracy = 99.0
    private var lastLocation: CLLocation?
    private var lastPedometerDistance = 0.0
    private var timer: Timer?
    private var reading = false
    private var startAfterPermission: WaqarCountMode?
    private var sevenTask: Task<Void, Never>?

    /// Seconds for spacing samples; wall time, so no required-reason boot-time API (PrivacyInfo).
    private var now: Double { Date().timeIntervalSince1970 }

    /// The app declares the «location» background mode (D228), so the counting goes on with the phone locked.
    static let mayReadWhileLocked = (Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String])?.contains("location") == true

    override private init() {
        let saved = UserDefaults.standard.string(forKey: WaqarUmrahProgress.storageKey) ?? ""
        run = WaqarUmrahRun(WaqarUmrahProgress(rawValue: saved) ?? WaqarUmrahProgress())
        lastSaved = saved
        super.init()
        run = makeRun(saved)
        location.delegate = self
        location.desiredAccuracy = kCLLocationAccuracyBest
        location.distanceFilter = kCLDistanceFilterNone
        location.activityType = .fitness
        location.pausesLocationUpdatesAutomatically = false
    }

    private func makeRun(_ saved: String) -> WaqarUmrahRun {
        let made = WaqarUmrahRun(WaqarUmrahProgress(rawValue: saved) ?? WaqarUmrahProgress()) { [weak self] progress in
            self?.lastSaved = progress.rawValue
            UserDefaults.standard.set(progress.rawValue, forKey: WaqarUmrahProgress.storageKey)
        }
        lastCue = made.cueSerial
        return made
    }

    /// Reads the saved value again when it was changed outside the run (the More row, a UI test reset).
    func reloadIfChanged() {
        let saved = defaults.string(forKey: WaqarUmrahProgress.storageKey) ?? ""
        guard saved != lastSaved else { return }
        lastSaved = saved
        run = makeRun(saved)
        changed()
    }

    /// Every action goes through here, so the buzz, the saved value and the readings follow it.
    func act(_ action: (WaqarUmrahRun) -> Void) {
        reloadIfChanged()
        action(run)
        after()
    }

    private func after() {
        if run.cueSerial != lastCue {
            lastCue = run.cueSerial
            if let cue = run.cue { feel(cue) }
            if run.cue == .seven {
                let current = ObjectIdentifier(run)
                sevenTask?.cancel()
                sevenTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 2_800_000_000)
                    guard let self, !Task.isCancelled, ObjectIdentifier(self.run) == current else { return }
                    self.act { $0.completeStep() }
                }
            }
        }
        follow()
        changed()
    }

    private func changed() {
        version &+= 1
        // D238: the Lock Screen and the Dynamic Island follow every change («المسار» and «الزر الكبير»).
        WaqarUmrahActivity.shared.follow(run)
    }

    /// D238: «نعم، أنهيته», «لا» and «أنهيت شوطًا» from the Live Activity (`WaqarUmrahAnswerIntent`).
    func answer(_ answer: String) {
        switch answer {
        case "yes": act { $0.yes() }
        case "no": act { $0.no() }
        case "plus": act { $0.plus() }
        default: return
        }
    }

    // MARK: - Starting

    /// «ابدأ العمرة»: asks for the location (and the pedometer) first when the phone will count.
    func start(_ mode: WaqarCountMode) {
        guard mode != .manual else { return act { $0.start(.manual) } }
        switch location.authorizationStatus {
        case .notDetermined:
            startAfterPermission = mode
            location.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            act { $0.start(mode) }
        default:
            // Without the location the rounds are counted by the user's taps.
            act { $0.start(.manual) }
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard let mode = startAfterPermission, manager.authorizationStatus != .notDetermined else { return }
        startAfterPermission = nil
        let allowed = manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways
        act { $0.start(allowed ? mode : .manual) }
    }

    // MARK: - Reading the phone

    /// Starts or stops the readings to match the run. Called after every change and when the screen opens.
    func follow() {
        let allowed = location.authorizationStatus == .authorizedWhenInUse || location.authorizationStatus == .authorizedAlways
        if run.wantsSensors, allowed { startReading() } else { stopReading() }
    }

    private func startReading() {
        guard !reading else { return }
        reading = true
        // The «location» background mode keeps these going with the phone locked; the blue pill shows it.
        // Without that mode in Info.plist, setting this would stop the app, so it is checked first.
        if Self.mayReadWhileLocked {
            location.allowsBackgroundLocationUpdates = true
            location.showsBackgroundLocationIndicator = true
        }
        location.startUpdatingLocation()
        let pedometerOK = CMPedometer.isStepCountingAvailable() && CMPedometer.authorizationStatus() != .denied && CMPedometer.authorizationStatus() != .restricted
        let motionOK = motionManager.isDeviceMotionAvailable
        run.motion = pedometerOK && motionOK
        if pedometerOK {
            lastPedometerDistance = 0
            pedometer.startUpdates(from: Date()) { @Sendable [weak self] data, _ in
                guard let data else { return }
                let distance = data.distance?.doubleValue ?? Double(truncating: data.numberOfSteps) * 0.7
                let pace = data.currentPace?.doubleValue
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    let walked = distance - self.lastPedometerDistance
                    self.lastPedometerDistance = distance
                    self.feed.steps(walked, now: self.now, speed: pace.flatMap { $0 > 0 ? 1 / $0 : nil })
                }
            }
        }
        if motionOK {
            motionManager.deviceMotionUpdateInterval = 1.0 / 50
            motionManager.startDeviceMotionUpdates(using: .xArbitraryZVertical, to: .main) { [weak self] motion, _ in
                guard let self, let motion else { return }
                // The turn around the up axis, whichever way the phone sits; anticlockwise from above is positive.
                let g = motion.gravity, w = motion.rotationRate
                let n = (g.x * g.x + g.y * g.y + g.z * g.z).squareRoot()
                guard n > 0.5 else { return }
                let rate = -(w.x * g.x + w.y * g.y + w.z * g.z) / n
                // Delivered on the main queue (`to: .main`), whether or not the SDK marks the handler @Sendable.
                MainActor.assumeIsolated { self.feed.turned(rate * self.motionManager.deviceMotionUpdateInterval) }
            }
        }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func stopReading() {
        guard reading else { return }
        reading = false
        timer?.invalidate(); timer = nil
        location.stopUpdatingLocation()
        if Self.mayReadWhileLocked { location.allowsBackgroundLocationUpdates = false }
        pedometer.stopUpdates()
        motionManager.stopDeviceMotionUpdates()
        lastLocation = nil
    }

    private func tick() {
        let (step, turn) = feed.take(now: now, dt: 0.5)
        let reading = WaqarUmrahReading(step: step, turn: turn, fix: fix)
        fix = nil
        let level = now - lastFixAt > 10 ? 2 : (lastAccuracy <= 8 ? 0 : lastAccuracy <= 20 ? 1 : 2)
        if level != signal { signal = level }
        run.tick(dt: 0.5, reading: reading)
        after()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        for place in locations where place.horizontalAccuracy >= 0 && place.horizontalAccuracy <= 80 {
            let point = run.saiFrame
                ? WaqarHaram.saiPoint(lat: place.coordinate.latitude, lon: place.coordinate.longitude)
                : WaqarHaram.tawafPoint(lat: place.coordinate.latitude, lon: place.coordinate.longitude)
            fix = WaqarUmrahFix(x: point.x, y: point.y, accuracy: place.horizontalAccuracy)
            lastFixAt = now
            lastAccuracy = place.horizontalAccuracy
            // Without motion readings the steps are the fixes' own movement.
            if !run.motion, let last = lastLocation { feed.steps(place.distance(from: last), now: now) }
            lastLocation = place
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // A gap in the fixes: the engine sees it and asks instead of counting.
    }

    // MARK: - Feeling it

    /// The mockup's buzzes; with the app in the background, also one notification that replaces itself.
    private func feel(_ cue: WaqarUmrahCue) {
        let active = UIApplication.shared.applicationState == .active
        if active {
            let haptic = UINotificationFeedbackGenerator()
            switch cue {
            case .round: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            case .ask, .lateStart, .atSafa: haptic.notificationOccurred(.warning)
            case .seven: haptic.notificationOccurred(.success)
            }
            return
        }
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        let content = UNMutableNotificationContent()
        switch cue {
        case .ask:
            content.title = WaqarUmrahWords.question(run)
            content.body = WaqarUmrahWords.questionDetail(run)
        case .lateStart:
            content.title = WaqarUmrahWords.lateTitle
            content.body = WaqarUmrahWords.lateDetail
        case .round, .seven:
            content.title = "\(run.progress.step.shortName) · \(WaqarUmrahWords.roundLine(run))"
            content.body = WaqarUmrahWords.headline(run)
        case .atSafa:
            content.title = tr("وصلت الصفا؟")
            content.body = tr("نبدأ عدّ السعي")
        }
        content.interruptionLevel = cue == .round ? .passive : .active
        let request = UNNotificationRequest(identifier: "waqar.umrah.progress", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
