import Combine
import Foundation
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
            .sink { [weak self] isOn in self?.playingChanged(isOn) }
            .store(in: &cancellables)
        AccountService.shared.$state
            .map { _ in () }
            .sink { [weak self] in self?.update() }
            .store(in: &cancellables)

        let center = NotificationCenter.default
        center.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in self?.isActive = true; self?.update() }
            .store(in: &cancellables)
        center.publisher(for: UIApplication.didEnterBackgroundNotification)
            .sink { [weak self] _ in self?.isActive = false; self?.update() }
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
        update()
        track()
    }

    // MARK: - The channel

    private func update() {
        let userID = Self.signedInUserID
        let wanted = userID != nil && (isActive || isPlayingHere)
        if wanted, let userID {
            if channelUserID != userID { connect(userID: userID) }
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
        connectTask = Task { [weak self] in
            do {
                try await channel.subscribeWithError()
            } catch {
                guard let self, self.channel === channel else { return }
                self.channel = nil
                self.channelUserID = nil
                self.connectTask = nil
                return
            }
            guard let self, self.channel === channel else { return }
            self.connectTask = nil
            self.track()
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

    private func takeOverReceived(from id: String, since: Double) {
        guard id != deviceID, isPlayingHere, let mine = playingSince, since > mine else { return }
        player?.pause(reason: .otherDevice)
    }

    private func disconnect() {
        takeOverTask?.cancel()
        takeOverTask = nil
        announcedSince = nil
        connectTask?.cancel()
        connectTask = nil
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
        if let since, since != announcedSince {
            announcedSince = since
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
        let latest = others.values
            .map(\.device)
            .filter { $0.playingSince != nil }
            .max { ($0.playingSince ?? 0) < ($1.playingSince ?? 0) }
        if otherPlaying != latest { otherPlaying = latest }

        // One account, one device: whoever started last plays.
        if let latest, let since = latest.playingSince, isPlayingHere,
           let mine = playingSince, since > mine {
            player?.pause(reason: .otherDevice)
        }
    }
}
