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

    /// The show's songs from broadcasts that started from `from` until `to`.
    static func tracks(showID: String, from: Date, to: Date) async throws -> [RecognizedTrack] {
        try await get("recognized_tracks", [
            ("select", columns), ("show_id", "eq.\(showID)"), ("starts_at", "gte.\(stamp(from))"), ("starts_at", "lt.\(stamp(to))"),
            ("order", "played_at.asc"), ("limit", "\(pageSize)"),
        ])
    }

    /// The server gives at most this many rows at once.
    static let pageSize = 1000

    /// Which songs the show's broadcasts had, newest broadcasts first.
    static func songs(showID: String, page: Int = 0) async throws -> [TracklistSong] {
        try await get("recognized_tracks", [
            ("select", "starts_at,artist,title"), ("show_id", "eq.\(showID)"), ("order", "starts_at.desc,played_at.desc"),
            ("limit", "\(pageSize)"), ("offset", "\(page * pageSize)"),
        ])
    }

    /// One broadcast's songs, to compare with another's.
    static func songs(showID: String, startsAt: Date) async throws -> [TracklistSong] {
        try await get("recognized_tracks", [
            ("select", "starts_at,artist,title"), ("show_id", "eq.\(showID)"), ("starts_at", "eq.\(stamp(startsAt))"),
        ])
    }

    /// The last songs recognised, whatever the show, for the home page's header.
    static func latest() async throws -> [RecognizedTrack] {
        try await get("recognized_tracks", [
            ("select", columns), ("order", "played_at.desc"), ("limit", "\(Tracklist.headerLimit)"),
        ])
    }

    /// The show's broadcasts with songs, newest first.
    static func broadcasts(showID: String, limit: Int = pageSize, page: Int = 0) async throws -> [TracklistBroadcast] {
        try await get("tracklist_broadcasts", [
            ("select", "starts_at,ends_at,songs"), ("show_id", "eq.\(showID)"), ("order", "starts_at.desc"),
            ("limit", "\(limit)"), ("offset", "\(page * limit)"),
        ])
    }

    private static func stamp(_ date: Date) -> String { ISO8601DateFormatter().string(from: date) }

    private static func get<Row: Decodable>(_ table: String, _ query: [(String, String)]) async throws -> [Row] {
        #if DEBUG
        if StoreDemo.isOn { return StoreDemo.tracklist(Row.self, query) }
        #endif
        return try await Tracklist.decoder().decode([Row].self, from: data(table, query))
    }

    /// `Reruns` as the server has them.
    static func rerunRules() async throws -> Data { try await data("rpc/show_rerun_rules", []) }

    /// `StreamAddresses` as the server has them.
    static func streamAddresses() async throws -> Data { try await data("rpc/stream_addresses", []) }

    private static func data(_ path: String, _ query: [(String, String)]) async throws -> Data {
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        components.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) }
        var request = URLRequest(url: components.url!, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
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

/// A show's Tracklist tab: its days with songs, the chosen day's broadcasts
/// and their songs. A broadcast that only repeats an earlier one belongs to
/// that one's day (`Tracklist.episodes`).
@MainActor
final class ShowTracklistModel: ObservableObject {
    /// Newest first.
    @Published private(set) var episodes: [TracklistEpisode] = []
    /// The chosen day's midnight, in the station's zone.
    @Published private(set) var day: Date?
    /// The broadcast of the day whose songs are listed; the others are closed.
    @Published private(set) var open: Date?
    /// The chosen day's songs; `nil` until loaded.
    @Published private(set) var tracks: [RecognizedTrack]?
    @Published private(set) var failed = false

    /// The days beside the calendar; older ones are only in it.
    static let recentDays = 14
    /// Enough for `recentDays` of The Best of Slow Down, on up to six times a day.
    private static let recentBroadcasts = 100

    private let showID: String
    private let rules: Reruns
    /// The airing to open on, until its day is known.
    private var requested: Date?
    private var broadcasts: [Date: TracklistBroadcast] = [:]
    private var songs: [Date: Set<String>] = [:]
    private var hasAll = false

    /// `broadcast`: the airing to open on, from the home page.
    init(showID: String, broadcast: Date?, rules: Reruns = .shared) {
        self.showID = showID
        self.rules = rules
        requested = broadcast
    }

    /// The days with an episode, newest first.
    var days: [Date] {
        var seen = Set<Date>()
        return episodes.map { Self.day(of: $0.id) }.filter { seen.insert($0).inserted }
    }

    /// The days beside the calendar: the last ones, and the chosen one when it's older.
    var shownDays: [Date] {
        let recent = Array(days.prefix(Self.recentDays))
        guard let day, !recent.contains(day) else { return recent }
        return recent + [day]
    }

    /// The chosen day's broadcasts, newest first.
    var dayEpisodes: [TracklistEpisode] { episodes.filter { Self.day(of: $0.id) == day } }

    func tracks(of episode: TracklistEpisode) -> [RecognizedTrack] {
        (tracks ?? []).filter { $0.startsAt == episode.id }
    }

    static func day(of date: Date) -> Date { ScheduleStore.stationCalendar.startOfDay(for: date) }

    func loadBroadcasts() async {
        guard let loaded = try? await TracklistService.broadcasts(showID: showID, limit: Self.recentBroadcasts) else { return }
        // Without them the repeats are only not put together.
        let heard = rules.repeats(showID) ? (try? await TracklistService.songs(showID: showID)) ?? [] : []
        guard !Task.isCancelled else { return }
        add(loaded, heard)
    }

    /// Everything there is, for the calendar.
    func loadAll() async {
        guard !hasAll else { return }
        var all: [TracklistBroadcast] = []
        var heard: [TracklistSong] = []
        do {
            for page in 0... {
                let rows = try await TracklistService.broadcasts(showID: showID, page: page)
                all += rows
                if rows.count < TracklistService.pageSize { break }
            }
            if rules.repeats(showID) {
                for page in 0... {
                    let rows = try await TracklistService.songs(showID: showID, page: page)
                    heard += rows
                    if rows.count < TracklistService.pageSize { break }
                }
            }
        } catch { return }
        hasAll = true
        add(all, heard)
    }

    private func add(_ loaded: [TracklistBroadcast], _ heard: [TracklistSong]) {
        for broadcast in loaded { broadcasts[broadcast.startsAt] = broadcast }
        for (startsAt, rows) in Dictionary(grouping: heard, by: \.startsAt) {
            songs[startsAt, default: []].formUnion(rows.map { Tracklist.key(artist: $0.artist, title: $0.title) })
        }
        arrange()
    }

    private func arrange() {
        let arranged = Tracklist.episodes(showID: showID, broadcasts: Array(broadcasts.values), songs: songs, rules: rules, now: AppClock.now)
        if arranged != episodes { episodes = arranged }
        if let requested, let episode = episodes.first(where: { $0.id == requested }) ?? episodes.first(where: { $0.reruns.contains(requested) }) {
            show(Self.day(of: episode.id), open: episode.id)
        } else if day == nil || dayEpisodes.isEmpty, let newest = episodes.first {
            show(Self.day(of: newest.id), open: newest.id)
        }
        requested = nil
    }

    private func show(_ newDay: Date, open broadcast: Date?) {
        if newDay != day {
            day = newDay
            tracks = nil
            failed = false
        }
        open = broadcast
    }

    func select(day: Date) {
        guard day != self.day else { return }
        show(day, open: episodes.first { Self.day(of: $0.id) == day }?.id)
    }

    /// Opens a broadcast of the day, or closes the open one.
    func toggle(_ episode: TracklistEpisode) { open = open == episode.id ? nil : episode.id }

    private func loadTracks() async {
        guard let day, let next = ScheduleStore.stationCalendar.date(byAdding: .day, value: 1, to: day) else { return }
        do {
            let loaded = try await TracklistService.tracks(showID: showID, from: day, to: next)
            // Another day may have been chosen meanwhile.
            guard self.day == day else { return }
            tracks = loaded
            failed = false
        } catch {
            guard self.day == day, !Task.isCancelled else { return }
            failed = tracks == nil
        }
    }

    private var isLive: Bool { dayEpisodes.contains { $0.broadcast.isLive(at: AppClock.now) } }

    /// Loads the chosen day and, while one of its broadcasts is on air, keeps it current.
    func follow() async {
        failed = false
        if episodes.isEmpty {
            await loadBroadcasts()
            if episodes.isEmpty, !Task.isCancelled { failed = true }
            // Followed again with the day that is chosen now.
            return
        }
        await loadTracks()
        while !Task.isCancelled, isLive {
            try? await Task.sleep(for: .seconds(30))
            guard !Task.isCancelled else { return }
            await loadBroadcasts()
            await loadTracks()
        }
    }
}
