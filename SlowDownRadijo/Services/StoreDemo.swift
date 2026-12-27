import Foundation

#if DEBUG
/// Store screenshots (`AppStoreScreenshotTests`, `-storeDemo YES`): the
/// app as a listener sees it on Monday 16 Nov 2026 at 7:40 in Prague, with
/// Morning Coffee on air, a lively chat, a signed-in Slowrider and a few
/// weeks of listening. Nothing is loaded from or sent to the server for
/// the chat, the account or the stats. Debug builds only.
@MainActor
enum StoreDemo {
    nonisolated static var isOn: Bool { UserDefaults.standard.bool(forKey: "storeDemo") }

    private static var english: Bool { LocalizationManager.shared.language == .en }

    static func apply(stats: ListeningStatsStore) {
        guard isOn else { return }
        AccountService.shared.applyDemo(me: me)
        ChatService.shared.preview(messages: messages, pinned: pinned, lastSeenID: Int64(messages.count), reactions: reactions)
        stats.applyDemo(snapshot: snapshot, publicStats: PublicStats(available: true, communitySeconds: 1_238_424 * 3600, rankedListeners: 1284))
    }

    // MARK: Profil

    static var me: AccountService.Me {
        var me = AccountService.Me(userID: UUID(uuidString: "00000000-0000-0000-0000-00000000A001")!, nickname: "cevapcicidisko")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Prague")!
        me.registeredAt = calendar.date(from: DateComponents(year: 2026, month: 9, day: 14, hour: 12))
        me.chatMessagesCount = 48
        me.voiceMessagesCount = 3
        // `-contestDemo admin`: the contest admin pages in Profil.
        if UserDefaults.standard.string(forKey: "contestDemo") == "admin" { me.isAdmin = true }
        return me
    }

    // MARK: Chat (Morning Coffee, Monday morning)

    private static let morningCoffee = "morning-coffee-s-dj-pufaz"
    private static let pufaz = UUID(uuidString: "00000000-0000-0000-0000-00000000D001")!

    private static func message(_ id: Int64, _ name: String, _ body: String, minutesAgo: Double, role: ChatMessage.Role = .listener, user: UUID? = nil, pinned: Bool = false, replyTo: ChatMessage? = nil) -> ChatMessage {
        let at = AppClock.now.addingTimeInterval(-minutesAgo * 60)
        return ChatMessage(
            id: id,
            userID: user ?? UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", id))!,
            authorName: name,
            role: role,
            body: body,
            showID: morningCoffee,
            showTitle: "Morning Coffee",
            createdAt: at,
            deletedAt: nil,
            pinnedAt: pinned ? at : nil,
            replyTo: replyTo.map(ChatQuote.init)
        )
    }

    static var pinned: ChatMessage {
        message(1, "DJ Pufaz", english ? "Good morning! What are you listening to over coffee? ☕" : "Dobré ráno! Co dnes posloucháte u kafe? ☕",
                minutesAgo: 38, role: .dj, user: pufaz, pinned: true)
    }

    static var messages: [ChatMessage] {
        let e = english
        let mine = message(3, "cevapcicidisko", e ? "That intro woke me up better than an espresso" : "Ten úvod mě probudil líp než espresso", minutesAgo: 10, user: me.userID)
        return [
            pinned,
            message(2, "kafe_s_mlekem", e ? "Good morning from tram number 9 🚋" : "Dobré ráno z tramvaje číslo 9 🚋", minutesAgo: 12),
            mine,
            message(4, "DJ Pufaz", e ? "Thanks! Something by Khruangbin is coming up, stay tuned 🙌" : "Díky! Za chvíli přijde něco od Khruangbin, vydržte 🙌", minutesAgo: 9, role: .dj, user: pufaz, replyTo: mine),
            message(5, "jana_z_letne", e ? "Hello to the whole office in Smíchov ☀️" : "Pozdrav celé kanceláři na Smíchově ☀️", minutesAgo: 7),
            message(6, "nela", "🔥", minutesAgo: 5.0),
            message(7, "marty", "🔥", minutesAgo: 4.8),
            message(8, "ondra_b", "🔥", minutesAgo: 4.7),
            message(9, "kafe_s_mlekem", "🔥", minutesAgo: 4.6),
            message(10, "groove_petr", e ? "Could I ask for something by Erykah Badu? 🙏" : "Můžu poprosit o něco od Erykah Badu? 🙏", minutesAgo: 2),
        ]
    }

    private static var reactions: [Int64: [UUID: String]] {
        func from(_ emoji: [String], mine: String? = nil) -> [UUID: String] {
            var all = Dictionary(uniqueKeysWithValues: emoji.map { (UUID(), $0) })
            if let mine { all[me.userID] = mine }
            return all
        }
        return [
            2: from(["👍", "👍", "😂"]),
            3: from(["😂", "😂", "😂", "👏"]),
            4: from(["🔥", "🔥", "🔥", "🔥", "🙌", "🙌"], mine: "🔥"),
            5: from(["☕️", "❤️", "❤️"]),
            10: from(["👍", "👍", "👍", "👍", "👍", "❤️"], mine: "👍"),
        ]
    }

    // MARK: Tracklist (Beat Brunch, songs it really played; no covers, which
    // aren't the station's to use in the store)

    nonisolated private static let brunch = "beat-brunch-s-jaro-cossiga"
    /// Seconds from the start, artist, title.
    nonisolated private static let brunchSongs: [(Int, String, String)] = [
        (25, "Jorge Ben Jor", "Taj Mahal"), (262, "Toro y Moi", "Rose Quartz"), (529, "FKJ", "Go Back Home"),
        (772, "Omasta", "Morrow"), (1013, "Stevie Wonder", "My Cherie Amour"), (1197, "The Isley Brothers", "Work to Do"),
        (1391, "Al Green", "Let's Stay Together"), (1604, "Us3", "Cantaloop (Flip Fantasia)"), (1880, "Bobby Womack & Peace", "Across 110th Street"),
        (2110, "Dwele", "A.N.G.E.L. (Reprise)"), (2372, "St Germain", "Sure Thing"), (2760, "Roy Ayers", "Funk in the Hole"),
        (3022, "Jill Scott", "A Long Walk"), (3301, "Ronnie Foster", "Mystic Brew"), (3480, "A Tribe Called Quest", "Electric Relaxation"),
    ]

    /// 9:00 in Prague on that day of November 2026.
    nonisolated private static func brunchStart(_ day: Int) -> Date {
        ISO8601DateFormatter().date(from: String(format: "2026-11-%02dT08:00:00Z", day))!
    }

    /// What `TracklistService` would load: the last two weeks of Beat Brunch.
    nonisolated static func tracklist<Row>(_ row: Row.Type, _ query: [(String, String)]) -> [Row] {
        guard query.contains(where: { $0 == ("show_id", "eq.\(brunch)") }) else { return [] }
        let days = [13, 12, 11, 10, 9, 6, 5, 4, 3, 2]
        if row == TracklistBroadcast.self {
            let all = days.map { TracklistBroadcast(startsAt: brunchStart($0), endsAt: brunchStart($0).addingTimeInterval(3 * 3600), songs: brunchSongs.count) }
            return all as? [Row] ?? []
        }
        guard row == RecognizedTrack.self else { return [] }
        let from = query.first { $0.0 == "starts_at" && $0.1.hasPrefix("gte.") }.flatMap { ISO8601DateFormatter().date(from: String($0.1.dropFirst(4))) } ?? .distantPast
        let to = query.first { $0.0 == "starts_at" && $0.1.hasPrefix("lt.") }.flatMap { ISO8601DateFormatter().date(from: String($0.1.dropFirst(3))) } ?? .distantFuture
        let tracks = days.map(brunchStart).filter { from <= $0 && $0 < to }.flatMap { start in
            brunchSongs.map { offset, artist, title in
                RecognizedTrack(showID: brunch, startsAt: start, endsAt: start.addingTimeInterval(3 * 3600), artist: artist, title: title,
                                playedAt: start.addingTimeInterval(TimeInterval(offset)), lastHeardAt: start.addingTimeInterval(TimeInterval(offset + 170)))
            }
        }
        return tracks as? [Row] ?? []
    }

    static var savedSongs: [SavedSong] {
        [2, 4, 7].map { index in
            let (offset, artist, title) = brunchSongs[index]
            let played = brunchStart(13).addingTimeInterval(TimeInterval(offset))
            return SavedSong(artist: artist, title: title, showID: brunch, showName: "Beat Brunch", playedAt: played, savedAt: played)
        }
    }

    // MARK: Statistiky

    static var snapshot: StatsSnapshot {
        let today = AppClock.now
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Prague")!
        // The last seven days, oldest first: Tuesday … Monday morning.
        let minutes = [60, 95, 40, 120, 75, 150, 40]
        var daily: [StatsSnapshot.Row] = []
        for (index, value) in minutes.enumerated() {
            let date = calendar.date(byAdding: .day, value: index - 6, to: today)!
            daily.append(.init(day: ListeningTracker.dayString(for: date), showId: index == 6 ? morningCoffee : "beat-brunch-s-jaro-cossiga", seconds: value * 60))
        }
        let shows: [StatsSnapshot.ShowTotal] = [
            .init(showId: morningCoffee, seconds: 32 * 3600),
            .init(showId: "beat-brunch-s-jaro-cossiga", seconds: 21 * 3600),
            .init(showId: "diggin-time-s-dj-magic", seconds: 14 * 3600),
            .init(showId: "weekend-aftertaste-s-cube-positive", seconds: 9 * 3600),
            .init(showId: "africa-incorporated-s-chuck-diesal", seconds: 6 * 3600),
        ]
        return StatsSnapshot(
            available: true,
            totalSeconds: 310_440,
            communitySeconds: 1_238_424 * 3600,
            rankedListeners: 1284,
            rank: 12,
            daily: daily,
            shows: shows,
            aheadSeconds: 310_440 + 88 * 60,
            behindSeconds: 310_440 - 5 * 3600 - 32 * 60,
            listeningDays: 41,
            periods: .init(
                week: .init(seconds: 8 * 3600 + 40 * 60, previousSeconds: 7 * 3600 + 20 * 60, rank: 4, ranked: 412, open: true,
                            aheadSeconds: 9 * 3600 + 10 * 60, behindSeconds: 7 * 3600 + 55 * 60),
                month: .init(seconds: 33 * 3600 + 5 * 60, previousSeconds: 30 * 3600, rank: 9, ranked: 1020, open: true,
                             aheadSeconds: 34 * 3600, behindSeconds: 31 * 3600),
                year: .init(seconds: 80 * 3600, rank: 14, ranked: 1180, open: true,
                            aheadSeconds: 84 * 3600, behindSeconds: 77 * 3600),
                all: .init(seconds: 310_440, rank: 12, ranked: 1284, open: true,
                           aheadSeconds: 310_440 + 88 * 60, behindSeconds: 310_440 - 5 * 3600 - 32 * 60)
            ),
            lastWeek: .init(seconds: 12 * 3600 + 15 * 60, rank: 3),
            streakDays: 6,
            streakThrough: ListeningTracker.dayString(for: AppClock.now)
        )
    }
}
#endif
