import Combine
import Foundation

/// D242 (owner, 2026-12-23): what the owner publishes on the control panel shows in an open app at once. While
/// the app is in the foreground it keeps one Supabase Realtime socket (public key only, nothing about the person
/// is sent); a change names its table, and the app reads that table again the normal way a second later (more
/// changes often follow one «انشر»). The pages redraw in place: nothing is rebuilt, so no one loses their page.
/// In the background the socket is closed; a dropped one is opened again after 2, 4, 8 … up to 60 seconds.
@MainActor
final class WaqarLive: ObservableObject {
    static let shared = WaqarLive()

    /// Bumped when the owner's Home photos changed on the phone (D223), so Home reads them again.
    @Published private(set) var homePhotos = 0
    /// Bumped when the share backgrounds changed on the phone (D186), so «بطاقات للمشاركة» reads them again.
    @Published private(set) var shareBackgrounds = 0

    private let urlSession = URLSession(configuration: .default)
    private var socket: URLSessionWebSocketTask?
    private var receiving: Task<Void, Never>?
    private var heartbeat: Task<Void, Never>?
    private var reconnect: Task<Void, Never>?
    private var waiting: [String: Task<Void, Never>] = [:]
    /// Each socket has its own number, so what an old one says late is ignored.
    private var generation = 0
    private var isForeground = false
    private var retryDelay: TimeInterval = 2
    private var heartbeatRef = 1
    private var joinedBefore = false

    /// UI tests run with `-waqar.uitest.*` launch arguments; they never reach the network.
    private var isUITest: Bool {
        UserDefaults.standard.string(forKey: "waqar.uitest.resetPrayerSettings") != nil
            || UserDefaults.standard.string(forKey: WaqarFeedbackService.uiTestKey) != nil
    }

    /// The app is in the foreground: listen (again, at once, if a retry was waiting).
    func start() {
        isForeground = true
        guard socket == nil else { return }
        reconnect?.cancel()
        reconnect = nil
        retryDelay = 2
        connect()
    }

    /// The app went to the background: close the socket and forget what was waiting.
    func stop() {
        isForeground = false
        reconnect?.cancel()
        reconnect = nil
        for task in waiting.values { task.cancel() }
        waiting = [:]
        close()
    }

    private func connect() {
        guard isForeground, socket == nil, !isUITest, let url = WaqarLiveFrames.socketURL() else { return }
        generation += 1
        let current = generation
        let next = urlSession.webSocketTask(with: url)
        // A change to app_config carries the whole row, the owner's words included (up to 256 KB).
        next.maximumMessageSize = 4 * 1024 * 1024
        socket = next
        next.resume()
        receiving = Task { [weak self] in
            // Only this socket's first join counts; a later reply on the channel is not a new join.
            var joinedHere = false
            do {
                try await next.send(.string(WaqarLiveFrames.join()))
                while !Task.isCancelled {
                    let message = try await next.receive()
                    guard let self, self.generation == current else { return }
                    let frame: WaqarLiveFrames.Frame
                    switch message {
                    case .string(let text): frame = WaqarLiveFrames.read(Data(text.utf8))
                    case .data(let data): frame = WaqarLiveFrames.read(data)
                    @unknown default: frame = .other
                    }
                    if frame == .joined {
                        guard !joinedHere else { continue }
                        joinedHere = true
                    }
                    self.handle(frame)
                }
            } catch {
                guard let self, self.generation == current else { return }
                self.dropped()
            }
        }
        heartbeat = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 25_000_000_000)
                guard !Task.isCancelled, let self, self.generation == current else { return }
                self.heartbeatRef += 1
                try? await next.send(.string(WaqarLiveFrames.heartbeat(ref: self.heartbeatRef)))
            }
        }
    }

    private func handle(_ frame: WaqarLiveFrames.Frame) {
        switch frame {
        case .joined:
            retryDelay = 2
            // Changes made while the socket was closed were not heard: read the photos again (the settings are
            // read on every return to the app already).
            if joinedBefore {
                Task { await panelRefresh(force: false) }
                for table in [WaqarLiveFrames.homeBackgrounds, WaqarLiveFrames.shareBackgrounds] { soon(table) }
            }
            joinedBefore = true
        case .refused:
            dropped()
        case .changed(let table):
            soon(table)
        case .other:
            break
        }
    }

    /// One second after the last change of a table, read it again.
    private func soon(_ table: String) {
        waiting[table]?.cancel()
        waiting[table] = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            await self?.readAgain(table)
        }
    }

    private func readAgain(_ table: String) async {
        waiting[table] = nil
        switch table {
        case WaqarLiveFrames.appConfig:
            // D240's reader, without its pause. WaqarApp passes on the words and the sound list.
            await panelRefresh(force: true)
        case WaqarLiveFrames.homeBackgrounds:
            if await WaqarRemoteHomePhotos.refresh() { homePhotos += 1 }
        case WaqarLiveFrames.shareBackgrounds:
            if await WaqarRemoteBackgrounds.refresh() {
                WaqarShareTemplates.reloadRemote()
                shareBackgrounds += 1
            }
        default:
            break
        }
    }

    private func panelRefresh(force: Bool) async {
        await WaqarPanel.shared.refresh(force: force)
    }

    private func dropped() {
        close()
        guard isForeground, reconnect == nil else { return }
        let delay = retryDelay
        retryDelay = min(retryDelay * 2, 60)
        reconnect = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            self.reconnect = nil
            self.connect()
        }
    }

    private func close() {
        generation += 1
        receiving?.cancel()
        receiving = nil
        heartbeat?.cancel()
        heartbeat = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
    }
}
