import Foundation

/// One attempt to recognise what's on air, one line of the log.
struct Sample: Codable, Equatable {
    enum Status: String, Codable { case match, noMatch, error }
    var at: Date
    var status: Status
    var artist: String?
    var title: String?
    var isrc: String?
    var artworkURL: URL?
    var appleMusicURL: URL?
    /// How far into the song the sample was, in seconds.
    var offset: Double?
    var error: String?

    var key: String? {
        guard status == .match, let artist, let title else { return nil }
        return Self.normalized(artist) + "|" + Self.normalized(title)
    }

    static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased().filter { $0.isLetter || $0.isNumber }
    }
}

struct PlayedSong: Equatable {
    var artist: String
    var title: String
    var start: Date
    var lastHeard: Date
    var matches: Int
    var isrc: String?
    var artworkURL: URL?
    var appleMusicURL: URL?
}

enum Tracklist {
    /// The same song again within this time is the same play: talking over
    /// a song or a blend can hide it for a while.
    static let sameSongGap: TimeInterval = 150

    /// Turns samples into songs. A song needs two matches: a single one is
    /// often a sampled record or a wrong guess.
    static func songs(from samples: [Sample]) -> [PlayedSong] {
        var plays: [(key: String, song: PlayedSong)] = []
        for sample in samples.sorted(by: { $0.at < $1.at }) {
            guard let key = sample.key, let artist = sample.artist, let title = sample.title else { continue }
            if let index = plays.lastIndex(where: { $0.key == key }),
               sample.at.timeIntervalSince(plays[index].song.lastHeard) <= sameSongGap {
                plays[index].song.lastHeard = sample.at
                plays[index].song.matches += 1
                plays[index].song.artworkURL = plays[index].song.artworkURL ?? sample.artworkURL
                plays[index].song.appleMusicURL = plays[index].song.appleMusicURL ?? sample.appleMusicURL
            } else {
                plays.append((key, PlayedSong(artist: artist, title: title, start: sample.at,
                                              lastHeard: sample.at, matches: 1, isrc: sample.isrc,
                                              artworkURL: sample.artworkURL, appleMusicURL: sample.appleMusicURL)))
            }
        }
        return plays.map(\.song).filter { $0.matches >= 2 }
    }
}

/// One airing of a show: its slot in the programme on a given day.
struct Broadcast: Equatable {
    var show: Show
    var start: Date
    var end: Date

    /// The show on air at `date` in `days`, in Prague time.
    static func at(_ date: Date, in days: [ScheduleDay]) -> Broadcast? {
        let calendar = ScheduleStore.stationCalendar
        let midnight = calendar.startOfDay(for: date)
        func moment(_ time: String, endOfDay: Bool = false) -> Date? {
            let parts = time.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { return nil }
            if endOfDay, parts[0] % 24 == 0, parts[1] == 0 { return calendar.date(byAdding: .day, value: 1, to: midnight) }
            // By the clock, not by adding hours: days with a time change have 23 or 25.
            return calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: midnight)
        }
        let weekday = calendar.component(.weekday, from: date)
        for show in days.first(where: { $0.weekday == weekday })?.shows ?? [] {
            guard let start = moment(show.start), let end = moment(show.end, endOfDay: true) else { continue }
            if date >= start, date < end { return Broadcast(show: show, start: start, end: end) }
        }
        return nil
    }
}

/// A row of `recognized_tracks` (backend/supabase/sql/039_tracklist.sql).
struct TrackRow: Encodable, Equatable {
    var show_id: String
    var show_name: String
    var starts_at: Date
    var ends_at: Date
    var artist: String
    var title: String
    var isrc: String?
    var artwork_url: URL?
    var apple_music_url: URL?
    var played_at: Date
    var last_heard_at: Date
    var matches: Int

    /// A song belongs to the show it started in, also when it runs over
    /// into the next one.
    init?(_ song: PlayedSong, days: [ScheduleDay]) {
        guard let broadcast = Broadcast.at(song.start, in: days) else { return nil }
        show_id = broadcast.show.id
        show_name = broadcast.show.name
        starts_at = broadcast.start
        ends_at = broadcast.end
        artist = String(song.artist.prefix(300))
        title = String(song.title.prefix(300))
        isrc = song.isrc
        artwork_url = song.artworkURL.flatMap { $0.scheme == "https" ? $0 : nil }
        apple_music_url = song.appleMusicURL.flatMap { $0.scheme == "https" ? $0 : nil }
        played_at = song.start
        last_heard_at = song.lastHeard
        matches = song.matches
    }
}
