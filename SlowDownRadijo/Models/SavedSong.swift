import Foundation

/// A song the listener saved with the heart (1.8). The same JSON on the
/// device and from the server (`042_saved_songs.sql`). As `SavedSong.kt`
/// on Android.
struct SavedSong: Codable, Hashable, Identifiable {
    let artist: String
    let title: String
    var artworkURL: URL?
    var appleMusicURL: URL?
    /// Where it was heard; the name as it was then, the show may end.
    var showID: String?
    var showName: String?
    var playedAt: Date?
    var savedAt = Date()

    enum CodingKeys: String, CodingKey {
        case artist, title
        case artworkURL = "artwork_url", appleMusicURL = "apple_music_url"
        case showID = "show_id", showName = "show_name"
        case playedAt = "played_at", savedAt = "saved_at"
    }

    var id: String { key }
    var key: String { Self.key(artist: artist, title: title) }

    /// Songs have no id of their own anywhere: the same artist and title
    /// is the same song, as on the server.
    static func key(artist: String, title: String) -> String {
        "\(artist.trimmingCharacters(in: .whitespacesAndNewlines))|\(title.trimmingCharacters(in: .whitespacesAndNewlines))".lowercased()
    }

    var thumbnailURL: URL? { Tracklist.thumbnail(artworkURL) }
}

extension SavedSong {
    init(_ track: RecognizedTrack, showName: String?) {
        self.init(artist: track.artist, title: track.title, artworkURL: track.artworkURL, appleMusicURL: track.appleMusicURL,
                  showID: track.showID, showName: showName, playedAt: track.playedAt)
    }
}
