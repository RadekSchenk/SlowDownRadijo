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
        if let appleMusicURL { return appleMusicURL }
        var components = URLComponents(string: "https://music.apple.com/cz/search")!
        components.queryItems = [URLQueryItem(name: "term", value: "\(artist) \(title)")]
        return components.url
    }

    /// The cover at the size of a list row; the stored address is for 600 px.
    var thumbnailURL: URL? {
        guard let artworkURL else { return nil }
        let small = artworkURL.absoluteString.replacingOccurrences(of: #"/\d+x\d+"#, with: "/200x200", options: .regularExpression)
        return URL(string: small) ?? artworkURL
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

    /// Whether the song is what's playing: heard within the last minute or so.
    static func isPlaying(_ track: RecognizedTrack, at now: Date) -> Bool {
        now.timeIntervalSince(track.lastHeardAt) < 75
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
