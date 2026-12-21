import Foundation

/// Reads the recognised songs from Supabase's REST API: public to read,
/// like `RemoteHistoryService`; only the listening Mac can write.
enum TracklistService {
    private static let baseURL = URL(string: "https://toqoqrshyutyezoyxvlj.supabase.co/rest/v1/")!
    private static let anonKey = "sb_publishable_KjKHzi03xlmnhNAnxD87oQ_6p-Qb1Su"
    private static let columns = "show_id,starts_at,ends_at,artist,title,artwork_url,apple_music_url,played_at,last_heard_at"

    /// Everything recognised in broadcasts that started since `date`.
    static func tracks(since date: Date) async throws -> [RecognizedTrack] {
        try await get("recognized_tracks", [
            ("select", columns), ("starts_at", "gte.\(stamp(date))"), ("order", "played_at.asc"), ("limit", "1000"),
        ])
    }

    /// One broadcast's songs.
    static func tracks(showID: String, startsAt: Date) async throws -> [RecognizedTrack] {
        try await get("recognized_tracks", [
            ("select", columns), ("show_id", "eq.\(showID)"), ("starts_at", "eq.\(stamp(startsAt))"), ("order", "played_at.asc"),
        ])
    }

    /// The last songs recognised, whatever the show, for the home page's header.
    static func latest() async throws -> [RecognizedTrack] {
        try await get("recognized_tracks", [
            ("select", columns), ("order", "played_at.desc"), ("limit", "\(Tracklist.headerLimit)"),
        ])
    }

    /// The show's broadcasts with songs, newest first.
    static func broadcasts(showID: String) async throws -> [TracklistBroadcast] {
        try await get("tracklist_broadcasts", [
            ("select", "starts_at,ends_at,songs"), ("show_id", "eq.\(showID)"), ("order", "starts_at.desc"), ("limit", "60"),
        ])
    }

    private static func stamp(_ date: Date) -> String { ISO8601DateFormatter().string(from: date) }

    private static func get<Row: Decodable>(_ table: String, _ query: [(String, String)]) async throws -> [Row] {
        #if DEBUG
        if StoreDemo.isOn { return [] }
        #endif
        var components = URLComponents(url: baseURL.appendingPathComponent(table), resolvingAgainstBaseURL: false)!
        components.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) }
        var request = URLRequest(url: components.url!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try Tracklist.decoder().decode([Row].self, from: data)
    }
}

/// Today's songs for the home page's "Co dnes hrálo".
@MainActor
final class TodayTracklists: ObservableObject {
    @Published private(set) var tracks: [RecognizedTrack] = []
    private var loadedAt = Date.distantPast

    /// At most once a minute; on failure what was loaded stays.
    func refresh() async {
        guard Date().timeIntervalSince(loadedAt) > 60 else { return }
        let midnight = ScheduleStore.stationCalendar.startOfDay(for: AppClock.now)
        guard let loaded = try? await TracklistService.tracks(since: midnight) else { return }
        loadedAt = Date()
        if loaded != tracks { tracks = loaded }
    }

    func tracks(showID: String, startsAt: Date?) -> [RecognizedTrack] {
        guard let startsAt else { return [] }
        return tracks.filter { $0.showID == showID && $0.startsAt == startsAt }
    }
}

/// A show's Tracklist tab: its broadcasts and the chosen one's songs.
@MainActor
final class ShowTracklistModel: ObservableObject {
    @Published private(set) var broadcasts: [TracklistBroadcast] = []
    @Published private(set) var selected: Date?
    /// The chosen broadcast's songs; `nil` until loaded.
    @Published private(set) var tracks: [RecognizedTrack]?
    @Published private(set) var failed = false

    private let showID: String

    /// `broadcast`: the airing to open on, from the home page.
    init(showID: String, broadcast: Date?) {
        self.showID = showID
        selected = broadcast
    }

    var selectedBroadcast: TracklistBroadcast? { broadcasts.first { $0.startsAt == selected } }

    func loadBroadcasts() async {
        guard let loaded = try? await TracklistService.broadcasts(showID: showID) else { return }
        broadcasts = loaded
        if selected == nil { selected = loaded.first?.startsAt }
    }

    func select(_ broadcast: TracklistBroadcast) {
        guard broadcast.startsAt != selected else { return }
        selected = broadcast.startsAt
        tracks = nil
        failed = false
    }

    func loadTracks() async {
        guard let startsAt = selected else { return }
        do {
            let loaded = try await TracklistService.tracks(showID: showID, startsAt: startsAt)
            // Another broadcast may have been chosen meanwhile.
            guard selected == startsAt else { return }
            tracks = loaded
            failed = false
        } catch {
            guard selected == startsAt, !Task.isCancelled else { return }
            failed = tracks == nil
        }
    }

    /// Loads the chosen broadcast and, while it's on air, keeps it current.
    func follow() async {
        failed = false
        if broadcasts.isEmpty { await loadBroadcasts() }
        await loadTracks()
        while !Task.isCancelled, selectedBroadcast?.isLive(at: AppClock.now) == true {
            try? await Task.sleep(for: .seconds(30))
            guard !Task.isCancelled else { return }
            await loadBroadcasts()
            await loadTracks()
        }
    }
}
