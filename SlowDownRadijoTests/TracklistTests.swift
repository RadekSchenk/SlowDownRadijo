import XCTest
@testable import SlowDownRadijo

/// Tracklist (1.8): the rows, "Hráli …", the server's JSON and the texts.
/// As `TracklistTest.kt` on Android.
final class TracklistTests: XCTestCase {
    private func date(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }

    private func track(_ artist: String, _ from: String, _ to: String, artwork: String? = nil, title: String = "Song") -> RecognizedTrack {
        RecognizedTrack(showID: "x", startsAt: date("2026-12-21T14:00:00Z"), endsAt: date("2026-12-21T15:00:00Z"), artist: artist, title: title,
                        artworkURL: artwork.flatMap(URL.init), playedAt: date("2026-12-21T14:\(from):00Z"), lastHeardAt: date("2026-12-21T14:\(to):00Z"))
    }

    func testDecodesTheServersRows() throws {
        let json = #"[{"show_id":"a","starts_at":"2026-12-21T14:00:00+00:00","ends_at":"2026-12-21T15:00:00+00:00","artist":"2Pac","title":"Souljah's Revenge","artwork_url":null,"apple_music_url":null,"played_at":"2026-12-21T14:19:05.25+00:00","last_heard_at":"2026-12-21T14:22:02+00:00"}]"#
        let rows = try Tracklist.decoder().decode([RecognizedTrack].self, from: Data(json.utf8))
        XCTAssertEqual(rows.first?.startsAt, date("2026-12-21T14:00:00Z"))
        XCTAssertEqual(rows.first?.appleMusicLink?.absoluteString, "https://music.apple.com/cz/search?term=2Pac%20Souljah's%20Revenge")
    }

    func testGapOnlyFromTenMinutes() {
        let tracks = [track("A", "00", "04"), track("B", "13", "15"), track("C", "25", "28")]
        XCTAssertEqual(Tracklist.rows(tracks), [.song(tracks[0]), .song(tracks[1]), .gap(minutes: 10, after: tracks[1].lastHeardAt), .song(tracks[2])])
        XCTAssertEqual(Tracklist.rows(tracks, newestFirst: true).first, .song(tracks[2]))
    }

    func testLeadArtistsNeedThreeDifferentOnes() {
        XCTAssertNil(Tracklist.leadArtists([track("A", "00", "01"), track("a", "02", "03"), track("B", "04", "05")]))
        XCTAssertEqual(Tracklist.leadArtists([track("C", "06", "07"), track("A", "00", "01"), track("B", "02", "03"), track("D", "08", "09")]), ["A", "B", "C"])
    }

    func testTheHeadersSongLine() {
        let first = track("A", "00", "04"), long = track("B", "05", "10"), blip = track("C", "07", "08")
        let start = date("2026-12-21T14:00:00Z")
        func line(_ tracks: [RecognizedTrack], show: String = "x", at now: Date) -> SongLine? {
            Tracklist.songLine(tracks, showID: show, startsAt: start, at: now)
        }
        XCTAssertNil(line([], at: date("2026-12-21T14:10:00Z")))
        // The song still heard, not the one that started last.
        let playing = line([blip, long, first], at: date("2026-12-21T14:10:30Z"))
        XCTAssertEqual(playing?.song, RecentSong(long))
        XCTAssertEqual(playing?.isPlaying, true)
        XCTAssertEqual(playing?.earlier, [RecentSong(blip), RecentSong(first)])
        // Nothing recognised for a while: the last one stays, as an earlier song.
        let quiet = line([first, long], at: date("2026-12-21T14:20:00Z"))
        XCTAssertEqual(quiet?.song.artist, "B")
        XCTAssertEqual(quiet?.isPlaying, false)
        // The last show's song running into the next one is shown while heard, its others aren't.
        XCTAssertEqual(line([first, long], show: "next", at: date("2026-12-21T14:10:30Z")), SongLine(song: RecentSong(long), isPlaying: true, earlier: []))
    }

    /// 21 Dec 2026: the show changed at 22:00, its first song was confirmed at 22:02.
    func testANewShowWithoutSongsKeepsTheLastShowsLastOne() {
        let next = date("2026-12-21T15:00:00Z")
        func line(_ tracks: [RecognizedTrack], at now: String) -> SongLine? {
            Tracklist.songLine(tracks, showID: "next", startsAt: next, at: date(now))
        }
        let earlier = track("A", "40", "45"), last = track("U", "51", "54")
        // Nothing of the new show yet: the last one, not playing, nothing swiped back to.
        XCTAssertEqual(line([earlier, last], at: "2026-12-21T15:00:30Z"), SongLine(song: RecentSong(last), isPlaying: false, earlier: []))
        // Too old: nothing.
        XCTAssertNil(line([earlier, last], at: "2026-12-21T15:09:00Z"))
        // The new show's first song replaces it, and the last show's songs stay out.
        let firstOfShow = RecognizedTrack(showID: "next", startsAt: next, endsAt: date("2026-12-21T16:00:00Z"), artist: "C.L. Smooth", title: "They Reminisce",
                                          playedAt: date("2026-12-21T15:01:00Z"), lastHeardAt: date("2026-12-21T15:02:17Z"))
        XCTAssertEqual(line([firstOfShow, earlier, last], at: "2026-12-21T15:02:50Z"), SongLine(song: RecentSong(firstOfShow), isPlaying: true, earlier: []))
        XCTAssertEqual(line([firstOfShow, earlier, last], at: "2026-12-21T15:08:00Z"), SongLine(song: RecentSong(firstOfShow), isPlaying: false, earlier: []))
        // A song running over from the last show is playing while it's heard.
        let over = track("O", "58", "59")
        XCTAssertEqual(line([over, last], at: "2026-12-21T15:00:20Z"), SongLine(song: RecentSong(over), isPlaying: true, earlier: []))
    }

    /// `live_listeners` as the server answers (040), with and without play.cz.
    func testLiveListenersAnswer() throws {
        func decode(_ json: String) throws -> LiveListeners.Snapshot { try JSONDecoder().decode(LiveListeners.Snapshot.self, from: Data(json.utf8)) }
        let full = try decode(#"{"total": 9, "ios": 6, "android": 1, "mac": 2, "station": 49, "station_at": "2026-12-21T20:55:00+00:00"}"#)
        XCTAssertEqual(full, .init(total: 9, ios: 6, android: 1, mac: 2, station: 49, stationAt: date("2026-12-21T20:55:00Z")))
        XCTAssertNil(try decode(#"{"total": 0, "ios": 0, "android": 0, "mac": 0, "station": null, "station_at": null}"#).station)
    }

    @MainActor func testAShowOnTwiceCountsOnce() {
        let sunday = ScheduleStore().days.first { $0.weekday == 1 }!.shows
        let best = sunday.filter { $0.id == "the-best-of-slow-down" }
        XCTAssertGreaterThan(best.count, 1)
        XCTAssertEqual(Tracklist.showsCount(best), 1)
        XCTAssertEqual(Tracklist.showsCount(sunday), sunday.count - best.count + 1)
    }

    func testThumbnailIsSmall() {
        let cover = track("A", "00", "01", artwork: "https://is1-ssl.mzstatic.com/image/thumb/Music/v4/a.jpg/600x600bb.jpg")
        XCTAssertEqual(cover.thumbnailURL?.absoluteString, "https://is1-ssl.mzstatic.com/image/thumb/Music/v4/a.jpg/200x200bb.jpg")
    }

    func testTimesAreTheStations() {
        XCTAssertEqual(TracklistTime.text(date("2026-12-21T08:05:00Z")), "9:05")
    }

    func testTexts() {
        let language = LocalizationManager.shared.language
        defer { LocalizationManager.shared.language = language }
        LocalizationManager.shared.language = .cs
        let monday = date("2026-12-21T08:00:00Z")
        XCTAssertEqual(L10n.tracklistDay(monday, now: date("2026-12-21T20:00:00Z")), "Dnes, pondělí 21. prosince")
        XCTAssertEqual(L10n.tracklistDay(monday, now: date("2026-12-22T01:00:00Z")), "Včera, pondělí 21. prosince")
        XCTAssertEqual(L10n.tracklistDay(monday, now: date("2026-12-28T01:00:00Z")), "Pondělí 21. prosince")
        XCTAssertEqual(L10n.tracklistShortDay(monday), "Pondělí 21. 12.")
        XCTAssertEqual(L10n.tracklistMonth(monday), "Prosinec 2026")
        XCTAssertEqual([1, 3, 5].map(L10n.songsCount), ["1 skladba", "3 skladby", "5 skladeb"])
        XCTAssertEqual([1, 3, 5].map(L10n.showsCount), ["1 pořad", "3 pořady", "5 pořadů"])
    }
}
