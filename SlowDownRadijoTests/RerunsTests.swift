import XCTest
@testable import SlowDownRadijo

/// Premiéra / Repríza (1.8) and the Tracklist tab's days. As `RerunsTest.kt` on Android.
final class RerunsTests: XCTestCase {
    private let africa = "africa-incorporated-s-chuck-diesal"
    private func date(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }
    private func broadcast(_ start: String, hours: Double = 1) -> TracklistBroadcast {
        TracklistBroadcast(startsAt: date(start), endsAt: date(start).addingTimeInterval(hours * 3600), songs: 4)
    }

    // Thu 24 Dec 2026 15:00 in Prague, repeated Fri 6:00 and Sun 10:00.
    private let thursday = "2026-12-24T14:00:00Z", friday = "2026-12-25T05:00:00Z", sunday = "2026-12-27T09:00:00Z"
    private let songs: Set<String> = ["a|1", "b|2", "c|3", "d|4"]

    func testTheWeeksSlots() {
        let rules = Reruns.bundled
        XCTAssertEqual(rules.airing(showID: africa, startsAt: date(thursday)), .premiere)
        XCTAssertEqual(rules.airing(showID: africa, startsAt: date(sunday)), .rerun)
        XCTAssertEqual(rules.airing(showID: africa, slot: .init(weekday: 1, start: "10:00")), .rerun)
        XCTAssertEqual(rules.airing(showID: africa, slot: .init(weekday: 6, start: "6:00")), .rerun)
        XCTAssertNil(rules.airing(showID: africa, slot: .init(weekday: 4, start: "10:00")))
        XCTAssertNil(rules.airing(showID: "morning-coffee-s-dj-pufaz", slot: .init(weekday: 2, start: "07:00")))
        XCTAssertFalse(rules.repeats("the-best-of-slow-down"))
        XCTAssertEqual(rules.premiere(showID: africa, startsAt: date(sunday)), date(thursday))
        XCTAssertNil(rules.premiere(showID: africa, startsAt: date(thursday)))
        XCTAssertEqual(rules.reruns(showID: africa, startsAt: date(thursday)), [date(friday), date(sunday)])
        // Over the week's end.
        let aftertaste = "weekend-aftertaste-s-cube-positive"
        XCTAssertEqual(rules.premiere(showID: aftertaste, startsAt: date("2026-12-28T21:00:00Z")), date("2026-12-27T19:00:00Z"))
        XCTAssertEqual(rules.reruns(showID: aftertaste, startsAt: date("2026-12-27T19:00:00Z")), [date("2026-12-28T21:00:00Z")])
        // The same day.
        XCTAssertEqual(rules.premiere(showID: "show-podle-majkla", startsAt: date("2026-12-23T15:00:00Z")), date("2026-12-23T12:00:00Z"))
    }

    /// What `show_rerun_rules()` answers (044_show_reruns.sql).
    func testTheServersRules() throws {
        let answer = #"{"rules": [{"show": "x", "premiere": {"start": "20:00", "weekday": 1}, "reruns": [{"start": "22:00", "weekday": 2}]}]}"#
        let rules = try XCTUnwrap(Reruns.parse(Data(answer.utf8)))
        XCTAssertEqual(rules.airing(showID: "x", slot: .init(weekday: 2, start: "22:00")), .rerun)
        // Never takes the labels away by mistake.
        XCTAssertNil(Reruns.parse(Data(#"{"rules": []}"#.utf8)))
        XCTAssertNil(Reruns.parse(Data(#"{"message": "not found"}"#.utf8)))
    }

    func testRepeatsJoinTheirPremiere() {
        let list = Tracklist.episodes(
            showID: africa, broadcasts: [broadcast(friday), broadcast(thursday)],
            songs: [date(thursday): songs, date(friday): ["a|1", "b|2", "c|3"]], rules: .bundled, now: date("2026-12-25T10:00:00Z")
        )
        XCTAssertEqual(list.map(\.id), [date(thursday)])
        XCTAssertEqual(list.first?.airing, .premiere)
        // The one that was on, and the one still to come.
        XCTAssertEqual(list.first?.reruns, [date(friday), date(sunday)])
    }

    func testADifferentEpisodeInARerunsPlaceIsNotHidden() {
        let list = Tracklist.episodes(
            showID: africa, broadcasts: [broadcast(friday), broadcast(thursday)],
            songs: [date(thursday): songs, date(friday): ["x|1", "y|2", "z|3", "a|1"]], rules: .bundled, now: date("2026-12-28T10:00:00Z")
        )
        XCTAssertEqual(list.map(\.id), [date(friday), date(thursday)])
        XCTAssertNil(list.first?.airing)
        XCTAssertEqual(list.last?.reruns, [])
    }

    func testARerunWithoutItsPremiereStays() {
        let list = Tracklist.episodes(showID: africa, broadcasts: [broadcast(friday)], songs: [date(friday): songs], rules: .bundled, now: date("2026-12-28T10:00:00Z"))
        XCTAssertEqual(list.map(\.airing), [.rerun])
    }

    func testARerunOnAirStaysOpen() {
        let list = Tracklist.episodes(
            showID: africa, broadcasts: [broadcast(friday), broadcast(thursday)],
            songs: [date(thursday): songs, date(friday): ["a|1", "b|2", "c|3"]], rules: .bundled, now: date("2026-12-25T05:30:00Z")
        )
        XCTAssertEqual(list.map(\.id), [date(friday), date(thursday)])
        XCTAssertEqual(list.first?.airing, .rerun)
        XCTAssertEqual(list.first?.rerunOf, date(thursday))
    }

    func testAShowThatNeverRepeatsIsNotCompared() {
        let list = Tracklist.episodes(
            showID: "the-best-of-slow-down", broadcasts: [broadcast(friday), broadcast(thursday)],
            songs: [date(thursday): songs, date(friday): songs], rules: .bundled, now: date("2026-12-28T10:00:00Z")
        )
        XCTAssertEqual(list.count, 2)
        XCTAssertEqual(list.compactMap(\.airing), [])
    }

    func testHoursAreMarkedInLongBroadcasts() {
        func tracks(_ count: Int) -> [RecognizedTrack] {
            (0..<count).map {
                let at = date(thursday).addingTimeInterval(Double($0) * 240)
                return RecognizedTrack(showID: "x", startsAt: date(thursday), endsAt: date("2026-12-24T20:00:00Z"), artist: "A", title: "\($0)", playedAt: at, lastHeardAt: at.addingTimeInterval(200))
            }
        }
        func hours(_ rows: [Tracklist.Row]) -> [Int] { rows.compactMap { if case .hour(let hour, _) = $0 { return hour } else { return nil } } }
        XCTAssertEqual(hours(Tracklist.rows(tracks(25))), [])
        XCTAssertEqual(hours(Tracklist.rows(tracks(40))), [15, 16, 17])
        XCTAssertEqual(hours(Tracklist.rows(tracks(40), newestFirst: true)), [17, 16, 15])
    }

    func testTheCalendar() {
        let december = date("2026-11-30T23:00:00Z")
        XCTAssertEqual(TracklistCalendar.months(from: date("2026-10-15T10:00:00Z"), to: date(sunday)).count, 3)
        XCTAssertEqual(TracklistCalendar.months(from: nil, to: date(sunday)), [december])
        // 1 Dec 2026 is a Tuesday.
        let cells = TracklistCalendar.cells(of: december)
        XCTAssertEqual(cells.count, 32)
        XCTAssertNil(cells[0])
        XCTAssertEqual(cells[1], december)
    }

    func testTexts() {
        let language = LocalizationManager.shared.language
        defer { LocalizationManager.shared.language = language }
        LocalizationManager.shared.language = .cs
        XCTAssertEqual(L10n.airingRerunFrom(date(thursday), now: date(sunday)), "ze čtvrtka 24. 12.")
        XCTAssertEqual(L10n.airingRerunFrom(date(thursday), now: date(thursday)), "z dnešních 15:00")
        XCTAssertEqual(L10n.airingTime(date(friday), from: date(thursday)), "Pá 6:00")
        XCTAssertEqual(L10n.airingTime(date(thursday), from: date(thursday)), "15:00")
        LocalizationManager.shared.language = .en
        XCTAssertEqual(L10n.airingRerunFrom(date(thursday), now: date(sunday)), "from Thursday, Dec 24")
    }
}
