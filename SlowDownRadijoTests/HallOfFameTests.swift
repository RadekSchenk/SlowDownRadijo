import XCTest
@testable import SlowDownRadijo

/// Síň slávy (1.7): the gap line, the badge next to a name, the backend's
/// JSON and the chat timeline with the cards.
final class HallOfFameTests: XCTestCase {
    private let a = UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!
    private let b = UUID(uuidString: "00000000-0000-0000-0000-00000000000B")!

    // MARK: - Gap

    func testGapAtFirstPlaceIsNil() {
        XCTAssertNil(HofRules.gap(value: 100, rank: 1, leader: 90, ahead: nil))
    }

    func testGapWithinTenPercentOfLeaderGoesToFirst() {
        // Leader 100, me 91: 9 % behind → "Na 1. místo ti chybí 9".
        let gap = HofRules.gap(value: 91, rank: 3, leader: 100, ahead: 95)
        XCTAssertEqual(gap?.place, 1)
        XCTAssertEqual(gap?.gap, 9)
    }

    func testGapExactlyTenPercentGoesToFirst() {
        let gap = HofRules.gap(value: 90, rank: 2, leader: 100, ahead: 100)
        XCTAssertEqual(gap?.place, 1)
        XCTAssertEqual(gap?.gap, 10)
    }

    func testGapFurtherBehindGoesToNextPlaceUp() {
        // Leader 1012, me 412 at #7, #6 has 430 → "Na 6. místo ti chybí 18".
        let gap = HofRules.gap(value: 412, rank: 7, leader: 1012, ahead: 430)
        XCTAssertEqual(gap?.place, 6)
        XCTAssertEqual(gap?.gap, 18)
    }

    func testGapWithoutLeaderUsesNextPlaceUp() {
        // The Statistiky leaderboard doesn't know the leader.
        let gap = HofRules.gap(value: 520, rank: 4, leader: nil, ahead: 550)
        XCTAssertEqual(gap?.place, 3)
        XCTAssertEqual(gap?.gap, 30)
    }

    func testGapWithNothingToCompare() {
        XCTAssertNil(HofRules.gap(value: 10, rank: 2, leader: nil, ahead: nil))
    }

    // MARK: - Badges

    func testOneBadgePerListenerYearBeatsMonth() {
        let badges = HofRules.badges([
            HofBadge(userID: a, kind: .listenerMonth, period: HofPeriod(year: 2026, month: 12), value: 1),
            HofBadge(userID: a, kind: .chatYear, period: HofPeriod(year: 2027, month: 1), value: 1),
        ])
        XCTAssertEqual(badges[a], .chatYear)
    }

    func testListeningBeatsChat() {
        let badges = HofRules.badges([
            HofBadge(userID: a, kind: .chatMonth, period: HofPeriod(year: 2026, month: 11), value: 1),
            HofBadge(userID: a, kind: .listenerMonth, period: HofPeriod(year: 2026, month: 11), value: 1),
            HofBadge(userID: b, kind: .chatMonth, period: HofPeriod(year: 2026, month: 11), value: 1),
        ])
        XCTAssertEqual(badges[a], .listenerMonth)
        XCTAssertEqual(badges[b], .chatMonth)
    }

    func testListenerYearIsStrongest() {
        let badges = HofRules.badges([
            HofBadge(userID: a, kind: .listenerYear, period: HofPeriod(year: 2026, month: 1), value: 1),
            HofBadge(userID: a, kind: .chatYear, period: HofPeriod(year: 2026, month: 1), value: 1),
            HofBadge(userID: a, kind: .listenerMonth, period: HofPeriod(year: 2026, month: 12), value: 1),
        ])
        XCTAssertEqual(badges[a], .listenerYear)
    }

    // MARK: - JSON

    func testDecodesHallOfFame() throws {
        let json = """
        {"awards":[{"kind":"listener_month","period":"2026-11-01","place":1,"user_id":"00000000-0000-0000-0000-00000000000a","name":"jazzova_sova","value":345600},
                   {"kind":"chat_month","period":"2026-11-01","place":1,"user_id":null,"name":null,"value":214}],
         "announced":[{"period":"2026-11-01","with_year":false,"announced_at":"2026-12-01T06:00:00.123+00:00"}]}
        """
        let hall = try JSONDecoder().decode(HallOfFame.self, from: Data(json.utf8))
        XCTAssertEqual(hall.awards.count, 2)
        XCTAssertEqual(hall.awards[0].kind, .listenerMonth)
        XCTAssertEqual(hall.awards[0].period, HofPeriod(year: 2026, month: 11))
        XCTAssertEqual(hall.awards[0].userID, a)
        XCTAssertNil(hall.awards[1].name)
        XCTAssertEqual(hall.awards[1].displayName, L10n.hofHiddenName)
        XCTAssertEqual(hall.announced.first?.withYear, false)
        XCTAssertNotEqual(hall.announced.first?.announcedAt, .distantPast)
    }

    func testDecodesMyHallOfFameWithNullRaces() throws {
        let json = """
        {"hidden":false,"eligible":true,
         "awards":[{"kind":"listener_month","period":"2026-11-01","place":1,"value":345600},
                   {"kind":"listener_month","period":"2026-10-01","place":2,"value":300000}],
         "race":{"month":"2026-12-01","year":"2026-01-01",
                 "listening_month":{"value":136800,"rank":2,"leader":148200,"ahead":148200},
                 "listening_year":null,"chat_month":{"value":4,"rank":5,"leader":null,"ahead":9},"chat_year":null}}
        """
        let mine = try JSONDecoder().decode(MyHallOfFame.self, from: Data(json.utf8))
        XCTAssertEqual(mine.wins(.listenerMonth).count, 1)
        XCTAssertEqual(mine.race?.month, HofPeriod(year: 2026, month: 12))
        XCTAssertEqual(mine.race?.listeningMonth?.rank, 2)
        XCTAssertNil(mine.race?.listeningYear)
        XCTAssertNil(mine.race?.chatMonth?.leader)
    }

    func testCachedAnnouncementRoundTrips() throws {
        let card = HofAnnouncement(period: HofPeriod(year: 2026, month: 12), withYear: true,
                                   announcedAt: Date(timeIntervalSince1970: 1_798_700_000), winners: [
                                       HofAward(kind: .listenerYear, period: HofPeriod(year: 2026, month: 1), place: 1, userID: a, name: "Petra K.", value: 1),
                                       HofAward(kind: .listenerMonth, period: HofPeriod(year: 2026, month: 12), place: 1, userID: b, name: "x", value: 1),
                                   ])
        let data = try JSONEncoder().encode([card])
        let back = try JSONDecoder().decode([HofAnnouncement].self, from: data)
        XCTAssertEqual(back.first?.period, card.period)
        XCTAssertEqual(back.first?.announcedAt.timeIntervalSince1970 ?? 0, card.announcedAt.timeIntervalSince1970, accuracy: 0.01)
        // 1 January: the year leads, December follows.
        XCTAssertEqual(back.first?.headliners.map(\.kind), [.listenerYear])
        XCTAssertEqual(back.first?.monthRows.map(\.kind), [.listenerMonth])
        XCTAssertEqual(back.first?.wins(of: b).first?.kind, .listenerMonth)
    }

    // MARK: - Chat timeline

    func testCardIsMergedByAnnouncedAt() {
        let base = Date(timeIntervalSince1970: 1_796_000_000)
        let before = ChatMessage(id: 1, userID: a, authorName: "a", body: "Dobrou", createdAt: base)
        let after = ChatMessage(id: 2, userID: b, authorName: "b", body: "Gratulace", createdAt: base.addingTimeInterval(120))
        let card = HofAnnouncement(period: HofPeriod(year: 2026, month: 11), withYear: false,
                                   announcedAt: base.addingTimeInterval(60), winners: [])
        let rows = ChatTimeline.rows(messages: [before, after], announcements: [card], now: base) { _, _, _ in nil }
        let kinds = rows.compactMap { row -> String? in
            switch row {
            case .message(let m): return "m\(m.id)"
            case .announcement: return "card"
            default: return nil
            }
        }
        XCTAssertEqual(kinds, ["m1", "card", "m2"])
    }

    func testCardAfterAllMessagesComesLast() {
        let base = Date(timeIntervalSince1970: 1_796_000_000)
        let message = ChatMessage(id: 1, userID: a, authorName: "a", body: "Ahoj", createdAt: base)
        let card = HofAnnouncement(period: HofPeriod(year: 2026, month: 11), withYear: false,
                                   announcedAt: base.addingTimeInterval(60), winners: [])
        let rows = ChatTimeline.rows(messages: [message], announcements: [card], now: base) { _, _, _ in nil }
        guard case .announcement = rows.last else { return XCTFail("card not last") }
    }

    // MARK: - Formatting

    func testPeriodParsing() {
        XCTAssertEqual(HofPeriod("2026-11-01"), HofPeriod(year: 2026, month: 11))
        XCTAssertNil(HofPeriod("2026-13-01"))
        XCTAssertTrue(HofPeriod(year: 2026, month: 12) < HofPeriod(year: 2027, month: 1))
    }

    func testHoursAreWhole() {
        XCTAssertEqual(HofFormat.hours(96 * 3600 + 1800), "96 h")
    }

    func testChatYearOnlyFromFirstFullYear() {
        XCTAssertFalse(HofRules.hasChatYear(2026))
        XCTAssertTrue(HofRules.hasChatYear(2027))
    }
}

/// Statistiky's leaderboard (1.7): Týden · Měsíc · Rok · Celkem.
final class StatsPeriodTests: XCTestCase {
    func testYearSitsBetweenMonthAndAll() {
        XCTAssertEqual(StatsPeriod.allCases, [.week, .month, .year, .all])
    }

    func testOlderSnapshotWithoutYearStillDecodes() throws {
        let json = #"{"week":{"seconds":1},"month":{"seconds":2},"all":{"seconds":3}}"#
        let periods = try JSONDecoder().decode(StatsSnapshot.Periods.self, from: Data(json.utf8))
        XCTAssertNil(periods.year)
    }

    func testGapDurationNeverShowsDays() {
        XCTAssertEqual(StatsFormat.gapDuration(seconds: 1_800), "30 m")
        XCTAssertEqual(StatsFormat.gapDuration(seconds: 1_801), "31 m")
        XCTAssertEqual(StatsFormat.gapDuration(seconds: 11_400), "3 h 10 m")
        XCTAssertEqual(StatsFormat.gapDuration(seconds: 10_800), "3 h")
        XCTAssertEqual(StatsFormat.gapDuration(seconds: 64_800), "18 h")
        XCTAssertEqual(StatsFormat.gapDuration(seconds: 180_000), "50 h")
    }
}
