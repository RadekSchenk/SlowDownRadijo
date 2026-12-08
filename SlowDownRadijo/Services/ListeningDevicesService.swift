import Combine
import Foundation
import OSLog
import Supabase
import UIKit

/// "Hraje na tvém Macu · Pustit tady" (1.6, docs/android.md parity table):
/// the listener's devices with the same account (iPhone, iPad, Mac,
/// Android) see each other, and one account plays on one device at a time.
///
/// Each device joins the private Realtime channel `listening:<user id>`
/// (035_listening_devices.sql) and shows itself with Presence: what it is
/// and, while the radio plays, since when. Nothing is stored anywhere.
/// When a device sees another one that started playing after it did, it
/// pauses (`StopReason.otherDevice`). Presence alone carries this, so a
/// device that joins late, or missed a moment, still ends up right.
///
/// Joined while the app is in front or the radio plays (a playing app keeps
/// running in the background); signed-in accounts only: an anonymous user
/// is one device anyway.
///
/// The channel has to stay joined for hours on a phone that plays in the
/// background, so: when it drops (no network, or the access token ran out:
/// the SDK refreshes the session only while the app is in front) it joins
/// again with a fresh session, and while the radio plays in the background
/// the session keeps refreshing. `log stream --predicate 'category ==
/// "listening"'` shows what happens.
@MainActor
final class ListeningDevicesService: ObservableObject {
    static let shared = ListeningDevicesService()

    /// What a device shows of itself. The same JSON on Android.
    struct Device: Codable, Equatable {
        /// Random, kept on the device (`listening.deviceID`).
        let deviceID: String
        /// iphone, ipad, mac, android_phone, android_tablet.
        let kind: String
        /// When the radio started here (seconds since 1970), nil when quiet.
        let playingSince: Double?

        enum CodingKeys: String, CodingKey {
            case deviceID = "device_id"
            case kind
            case playingSince = "playing_since"
        }
    }

    /// Another device of the account that plays now (the latest to start).
    @Published private(set) var otherPlaying: Device?

    let deviceID: String
    let kind: String

    private var player: RadioPlayerService?
    private var channel: RealtimeChannelV2?
    private var channelUserID: UUID?
    private var presenceTask: Task<Void, Never>?
    /// The other devices by presence key, with the server's ref of the
    /// entry: an update arrives as a new entry plus the old one leaving,
    /// and only the old one may be removed.
    private var others: [String: (ref: String, device: Device)] = [:]
    private var takeOverTask: Task<Void, Never>?
    /// The start last announced with `take_over`.
    private var announcedSince: Double?
    private var playingSince: Double?
    private var isActive = true
    private var cancellables: Set<AnyCancellable> = []
    private var connectTask: Task<Void, Never>?
    private var statusTask: Task<Void, Never>?
    private var retryTask: Task<Void, Never>?
    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "SlowDownRadijo", category: "listening")

    private init() {
        let key = "listening.deviceID"
        if let saved = UserDefaults.standard.string(forKey: key) {
            deviceID = saved
        } else {
            deviceID = UUID().uuidString.lowercased()
            UserDefaults.standard.set(deviceID, forKey: key)
        }
        if Platform.isMac {
            kind = "mac"
        } else {
            kind = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        }
    }

    func start(player: RadioPlayerService) {
        guard self.player == nil else { return }
        #if DEBUG
        if StoreDemo.isOn { return }
        #endif
        self.player = player
        player.isPlayingElsewhere = { [weak self] in self?.otherPlaying != nil }
        isActive = UIApplication.shared.applicationState != .background

        player.playRequests
            .sink { [weak self] trigger in self?.playRequested(trigger) }
            .store(in: &cancellables)
        player.$state
            .map { $0 == .playing || $0 == .connecting }
            .removeDuplicates()
            // After the new state is stored (`@Published` sends it before),
            // so what this device tells the others is already the new one.
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isOn in self?.playingChanged(isOn) }
            .store(in: &cancellables)
        // `@Published` sends the new value before storing it: look at the
        // account once it is stored, or a device that signs in at launch
        // (while the radio already plays) never joins.
        AccountService.shared.$state
            .map { _ in () }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.update() }
            .store(in: &cancellables)

        let center = NotificationCenter.default
        center.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in self?.isActive = true; self?.update() }
            .store(in: &cancellables)
        center.publisher(for: UIApplication.didEnterBackgroundNotification)
            .sink { [weak self] _ in
                guard let self else { return }
                self.isActive = false
                self.update()
                self.keepSessionFresh()
            }
            .store(in: &cancellables)
        update()
    }

    // MARK: - The radio here

    private var isPlayingHere: Bool {
        guard let state = player?.state else { return false }
        return state == .playing || state == .connecting
    }

    /// Sent just before the player starts: the new start time is in place
    /// when `playingChanged` shows it to the other devices.
    private func playRequested(_ trigger: RadioPlayerService.PlayTrigger) {
        if let other = otherPlaying {
            Analytics.shared.track(.playbackHandoff(from: other.kind, to: kind, source: trigger == .handoff ? "banner" : "play"))
        }
        playingSince = Date().timeIntervalSince1970
        // Already connecting (a second press): no state change follows.
        if isPlayingHere { track() }
    }

    private func playingChanged(_ isOn: Bool) {
        if !isOn { playingSince = nil }
        // Reconnects don't go through `play`: still the same start.
        if isOn, playingSince == nil { playingSince = Date().timeIntervalSince1970 }
        log.info("radio here \(isOn ? "on" : "off", privacy: .public) since \(self.playingSince ?? 0, privacy: .public)")
        update()
        track()
        keepSessionFresh()
    }

    /// The SDK refreshes the session only while the app is in front; a phone
    /// that plays with the screen locked would lose the channel when the
    /// access token runs out (an hour). While it plays, keep refreshing.
    private func keepSessionFresh() {
        guard !isActive, isPlayingHere, Self.signedInUserID != nil else { return }
        Task { await AppSupabase.client.auth.startAutoRefresh() }
    }

    // MARK: - The channel

    private func update() {
        let userID = Self.signedInUserID
        let wanted = userID != nil && (isActive || isPlayingHere)
        if wanted, let userID {
            if channelUserID != userID {
                connect(userID: userID)
            } else if isActive, let channel, connectTask == nil, channel.status != .subscribed {
                // Back in front with a channel that dropped meanwhile.
                log.info("channel \(String(describing: channel.status), privacy: .public) on return, joining again")
                connect(userID: userID)
            }
        } else if channel != nil || connectTask != nil {
            disconnect()
        }
    }

    /// A permanent account (not the anonymous stats user).
    private static var signedInUserID: UUID? {
        guard case .signedIn = AccountService.shared.state,
              let user = AppSupabase.client.auth.currentUser,
              !user.isAnonymous else { return nil }
        return user.id
    }

    private func connect(userID: UUID) {
        disconnect()
        channelUserID = userID
        let deviceID = deviceID
        let channel = AppSupabase.client.channel("listening:\(userID.uuidString.lowercased())") {
            $0.isPrivate = true
            $0.presence.key = deviceID
        }
        self.channel = channel
        let changes = channel.presenceChange()
        let takeOvers = channel.broadcastStream(event: "take_over")
        log.info("joining as \(self.kind, privacy: .public) \(deviceID, privacy: .public)")
        connectTask = Task { [weak self] in
            // A fresh session first: an expired access token can't join a
            // private channel (the SDK refreshes it here if it ran out).
            _ = try? await AppSupabase.client.auth.session
            do {
                try await channel.subscribeWithError()
            } catch {
                guard let self, self.channel === channel else { return }
                self.log.error("join failed: \(String(describing: error), privacy: .public)")
                self.connectTask = nil
                self.channelDropped(channel)
                return
            }
            guard let self, self.channel === channel else { return }
            self.log.info("joined")
            self.connectTask = nil
            self.track()
            self.watchStatus(of: channel)
        }
        presenceTask = Task { [weak self] in
            for await action in changes {
                self?.apply(action)
            }
        }
        // The quick way: a device that starts says so straight away, so the
        // one playing goes quiet even before Presence catches up.
        takeOverTask = Task { [weak self] in
            for await message in takeOvers {
                guard let payload = message["payload"]?.objectValue,
                      let id = payload["device_id"]?.stringValue,
                      let since = payload["playing_since"]?.doubleValue else { continue }
                self?.takeOverReceived(from: id, since: since)
            }
        }
    }

    /// A joined channel that leaves on its own (the server closed it, the
    /// socket dropped and could not rejoin) is joined again.
    private func watchStatus(of channel: RealtimeChannelV2) {
        statusTask?.cancel()
        let changes = channel.statusChange
        statusTask = Task { [weak self] in
            for await status in changes where status == .unsubscribed {
                guard let self, self.channel === channel else { return }
                self.log.error("channel dropped")
                self.channelDropped(channel)
                return
            }
        }
    }

    /// Forget the channel and, after a pause, join again if still wanted.
    private func channelDropped(_ channel: RealtimeChannelV2) {
        guard self.channel === channel else { return }
        disconnect()
        retryTask?.cancel()
        retryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            self?.update()
        }
    }

    private func takeOverReceived(from id: String, since: Double) {
        log.info("take_over from \(id, privacy: .public) since \(since, privacy: .public), mine \(self.playingSince ?? 0, privacy: .public)")
        guard id != deviceID, isPlayingHere, let mine = playingSince, since > mine else { return }
        log.info("pausing: another device started later")
        player?.pause(reason: .otherDevice)
    }

    private func disconnect() {
        takeOverTask?.cancel()
        takeOverTask = nil
        announcedSince = nil
        connectTask?.cancel()
        connectTask = nil
        statusTask?.cancel()
        statusTask = nil
        presenceTask?.cancel()
        presenceTask = nil
        others = [:]
        otherPlaying = nil
        channelUserID = nil
        if let channel {
            self.channel = nil
            Task { await channel.unsubscribe() }
        }
    }

    private func track() {
        guard let channel, connectTask == nil else { return }
        let since = isPlayingHere ? playingSince : nil
        let me = Device(deviceID: deviceID, kind: kind, playingSince: since)
        Task { try? await channel.track(me) }
        log.info("tracking since \(since ?? 0, privacy: .public)")
        if let since, since != announcedSince {
            announcedSince = since
            log.info("announcing take_over")
            let message: JSONObject = ["device_id": .string(deviceID), "playing_since": .double(since)]
            Task { await channel.broadcast(event: "take_over", message: message) }
        }
    }

    private func apply(_ action: any PresenceAction) {
        for (key, presence) in action.leaves where others[key]?.ref == presence.ref {
            others[key] = nil
        }
        for (key, presence) in action.joins where key != deviceID {
            if let device = try? presence.decodeState(as: Device.self) {
                others[key] = (presence.ref, device)
            }
        }
        for (key, value) in others {
            log.info("other \(key, privacy: .public) \(value.device.kind, privacy: .public) since \(value.device.playingSince ?? 0, privacy: .public)")
        }
        let latest = others.values
            .map(\.device)
            .filter { $0.playingSince != nil }
            .max { ($0.playingSince ?? 0) < ($1.playingSince ?? 0) }
        if otherPlaying != latest { otherPlaying = latest }

        // One account, one device: whoever started last plays.
        if let latest, let since = latest.playingSince, isPlayingHere,
           let mine = playingSince, since > mine {
            log.info("pausing: \(latest.kind, privacy: .public) started later")
            player?.pause(reason: .otherDevice)
        }
    }
}
