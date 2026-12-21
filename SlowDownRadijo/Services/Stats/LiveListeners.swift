import SwiftUI

/// How many people listen in the apps right now (1.8), for admins and the
/// superadmin only: the card at the top of Statistiky and the number on the
/// home page. The server counts and checks who asks
/// (backend/supabase/sql/040_live_listeners.sql, `live_listeners`).
///
/// Mirrors `android/.../stats/LiveListeners.kt`.
@MainActor
final class LiveListeners: ObservableObject {
    static let shared = LiveListeners()

    struct Snapshot: Decodable, Equatable {
        let total: Int
        let ios: Int
        let android: Int
        let mac: Int
        /// The whole station with the web and other players (play.cz), and when it was read.
        var station: Int?
        var stationAt: Date?

        enum CodingKeys: String, CodingKey { case total, ios, android, mac, station, stationAt = "station_at" }

        init(total: Int, ios: Int, android: Int, mac: Int, station: Int? = nil, stationAt: Date? = nil) {
            (self.total, self.ios, self.android, self.mac, self.station, self.stationAt) = (total, ios, android, mac, station, stationAt)
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            total = try c.decode(Int.self, forKey: .total)
            ios = try c.decode(Int.self, forKey: .ios)
            android = try c.decode(Int.self, forKey: .android)
            mac = try c.decode(Int.self, forKey: .mac)
            station = try c.decodeIfPresent(Int.self, forKey: .station)
            stationAt = try c.decodeIfPresent(String.self, forKey: .stationAt).flatMap(ContestService.parseDate)
        }
    }

    /// `nil` before the first answer and when the last one is too old.
    @Published private(set) var snapshot: Snapshot?

    private static let refreshGap: TimeInterval = 30
    /// Without an answer for this long the number is no longer "now".
    private static let maxAge: TimeInterval = 180
    private var lastAttempt = Date.distantPast
    private var lastAnswer = Date.distantPast

    private init() {}

    static func canSee(_ me: AccountService.Me?) -> Bool {
        #if DEBUG
        // The store screenshots sign in an admin; listeners never see this.
        if StoreDemo.isOn { return false }
        if UserDefaults.standard.bool(forKey: "liveListenersDemo") { return true }
        #endif
        return me?.isAdmin == true || me?.isSuperadmin == true
    }

    /// Asks every 30 s while the app is on screen, until cancelled.
    func follow() async {
        while !Task.isCancelled {
            // By the scenes, as in `NowPlayingViewModel`: a Mac window beside the active one is still seen.
            if UIApplication.shared.connectedScenes.contains(where: { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive }) {
                await refresh()
            }
            try? await Task.sleep(for: .seconds(Self.refreshGap))
        }
    }

    /// Two places show it: they share one question.
    private func refresh() async {
        guard Date().timeIntervalSince(lastAttempt) > Self.refreshGap / 2 else { return }
        lastAttempt = Date()
        #if DEBUG
        // `-liveListenersDemo YES`: a sample without the server.
        if UserDefaults.standard.bool(forKey: "liveListenersDemo") {
            snapshot = Snapshot(total: 9, ios: 6, android: 1, mac: 2, station: 49, stationAt: AppClock.now)
            return
        }
        #endif
        do {
            snapshot = try await AppSupabase.client.rpc("live_listeners").execute().value
            lastAnswer = Date()
        } catch {
            if Date().timeIntervalSince(lastAnswer) > Self.maxAge { snapshot = nil }
        }
    }
}

private struct FollowsLiveListeners: ViewModifier {
    @ObservedObject private var account = AccountService.shared
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        let canSee = LiveListeners.canSee(account.me)
        // Coming back to the app asks at once.
        content.task(id: "\(canSee)\(scenePhase == .background)") {
            if canSee { await LiveListeners.shared.follow() }
        }
    }
}

extension View {
    /// Keeps `LiveListeners` fresh while this is shown to an admin.
    func followsLiveListeners() -> some View { modifier(FollowsLiveListeners()) }
}
