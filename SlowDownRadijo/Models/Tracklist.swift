import Foundation

/// A song recognised in the broadcast (1.8): `tools/tracklist` listens to
/// the stream on a Mac and writes what ShazamKit recognises into
/// `recognized_tracks` (`backend/supabase/sql/039_tracklist.sql`).
struct RecognizedTrack: Decodable, Identifiable, Hashable {
    let showID: String
    /// The broadcast it was played in: when that show started and ended.
    let startsAt: Date
    let endsAt: Date
    let artist: String
    let title: String
    var artworkURL: URL?
    var appleMusicURL: URL?
    let playedAt: Date
    let lastHeardAt: Date

    var id: String { "\(playedAt.timeIntervalSince1970)|\(artist)|\(title)" }

    enum CodingKeys: String, CodingKey {
        case showID = "show_id", startsAt = "starts_at", endsAt = "ends_at", artist, title
        case artworkURL = "artwork_url", appleMusicURL = "apple_music_url"
        case playedAt = "played_at", lastHeardAt = "last_heard_at"
    }

    /// The song in Apple Music, or a search for it. Apple asks for the link
    /// wherever songs recognised by ShazamKit are listed.
    var appleMusicLink: URL? {
        Tracklist.appleMusicLink(appleMusicURL, artist: artist, title: title)
    }

    /// The cover at the size of a list row; the stored address is for 600 px.
    var thumbnailURL: URL? {
        Tracklist.thumbnail(artworkURL)
    }
}

/// One airing of a show that has recognised songs.
struct TracklistBroadcast: Decodable, Identifiable, Hashable {
    let startsAt: Date
    let endsAt: Date
    let songs: Int

    var id: Date { startsAt }

    enum CodingKeys: String, CodingKey {
        case startsAt = "starts_at", endsAt = "ends_at", songs
    }

    func isLive(at now: Date) -> Bool { startsAt <= now && now < endsAt }
}

/// What the screens show from the songs; as `Tracklist.kt` on Android.
enum Tracklist {
    static func appleMusicLink(_ url: URL?, artist: String, title: String) -> URL? {
        if let url { return url }
        var components = URLComponents(string: "https://music.apple.com/cz/search")!
        components.queryItems = [URLQueryItem(name: "term", value: "\(artist) \(title)")]
        return components.url
    }

    static func thumbnail(_ artwork: URL?) -> URL? {
        guard let artwork else { return nil }
        let small = artwork.absoluteString.replacingOccurrences(of: #"/\d+x\d+"#, with: "/200x200", options: .regularExpression)
        return URL(string: small) ?? artwork
    }

    /// Silence between two songs from which the list says so.
    static let gapMinutes = 10

    enum Row: Identifiable, Hashable {
        case song(RecognizedTrack)
        case gap(minutes: Int, after: Date)

        var id: String {
            switch self {
            case .song(let track): return track.id
            case .gap(_, let after): return "gap|\(after.timeIntervalSince1970)"
            }
        }
    }

    /// The songs in the order played (newest first while the show is on
    /// air), with a row where nothing was recognised for a while.
    static func rows(_ tracks: [RecognizedTrack], newestFirst: Bool = false) -> [Row] {
        let sorted = tracks.sorted { $0.playedAt < $1.playedAt }
        var rows: [Row] = []
        for (index, track) in sorted.enumerated() {
            if index > 0 {
                let silence = Int(track.playedAt.timeIntervalSince(sorted[index - 1].lastHeardAt) / 60)
                if silence >= gapMinutes { rows.append(.gap(minutes: silence, after: sorted[index - 1].lastHeardAt)) }
            }
            rows.append(.song(track))
        }
        return newestFirst ? rows.reversed() : rows
    }

    /// How many shows, not broadcasts: The Best of Slow Down is on several
    /// times a day.
    static func showsCount(_ broadcasts: [Show]) -> Int { Set(broadcasts.map(\.id)).count }

    /// The first three different artists for "Hráli A, B, C a další"; `nil`
    /// when there are fewer and the show keeps its description.
    static func leadArtists(_ tracks: [RecognizedTrack]) -> [String]? {
        var seen = Set<String>()
        let artists = tracks.sorted { $0.playedAt < $1.playedAt }.map(\.artist)
            .filter { seen.insert($0.lowercased()).inserted }
        return artists.count >= 3 ? Array(artists.prefix(3)) : nil
    }

    /// Up to three different covers, in the order played.
    static func covers(_ tracks: [RecognizedTrack]) -> [URL] {
        var seen = Set<URL>()
        return Array(tracks.sorted { $0.playedAt < $1.playedAt }.compactMap(\.thumbnailURL)
            .filter { seen.insert($0).inserted }.prefix(3))
    }

    /// How many songs the home page's header reads: the one playing and ten before.
    static let headerLimit = 11

    /// How long a new show without a song of its own yet shows the last
    /// show's last one ("před 6 min"): a song is confirmed by a second
    /// match, so the first one of a show can take a few minutes, but one
    /// heard long ago (the Mac listener stopped) is no longer worth showing.
    static let carryOverLimit: TimeInterval = 15 * 60

    /// The header's song line from the last songs recognised: the one
    /// playing (even one the last show began and that runs into this one),
    /// or else the show's last one (a mix has stretches ShazamKit doesn't
    /// know), and the show's ones before it, newest first. A show with no
    /// song yet shows the last show's last one for `carryOverLimit`, as an
    /// earlier song; it never becomes one of this show's songs.
    static func songLine(_ tracks: [RecognizedTrack], showID: String, startsAt: Date, at now: Date) -> SongLine? {
        let newestFirst = tracks.sorted { $0.playedAt > $1.playedAt }
        // Two at once in a mix: the one heard last.
        let playing = newestFirst.filter { isPlaying($0, at: now) }.max { $0.lastHeardAt < $1.lastHeardAt }
        let ofShow = newestFirst.filter { $0.showID == showID && $0.startsAt == startsAt }
        guard let current = playing ?? ofShow.first else {
            guard let last = newestFirst.filter({ $0.startsAt < startsAt }).max(by: { $0.lastHeardAt < $1.lastHeardAt }),
                  now.timeIntervalSince(last.lastHeardAt) < carryOverLimit else { return nil }
            return SongLine(song: RecentSong(last), isPlaying: false, earlier: [])
        }
        return SongLine(
            song: RecentSong(current), isPlaying: playing != nil,
            earlier: ofShow.filter { $0.id != current.id }.prefix(headerLimit - 1).map { RecentSong($0) }
        )
    }

    /// Whether the song is what's playing: heard within the last minute and
    /// a half (it is listened to every 16 s and read here every 40 s).
    static func isPlaying(_ track: RecognizedTrack, at now: Date) -> Bool {
        now.timeIntervalSince(track.lastHeardAt) < 90
    }

    static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            let formatter = ISO8601DateFormatter()
            if let date = formatter.date(from: text) { return date }
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: text) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "date \(text)"))
        }
        return decoder
    }
}
