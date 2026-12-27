import Foundation

/// Whether an airing is the first one of its episode or a repeat (1.8).
enum Airing: Equatable {
    case premiere, rerun
}

/// Which of the week's slots repeat which (1.8), from the
/// server (044_show_reruns.sql), so that a change needs no new version;
/// until it answers, from `reruns.json`. The web's programme doesn't say; the slots were found by comparing the songs
/// of the broadcasts (`recognized_tracks`). Shows that never repeat aren't
/// in the file and have no label. As `Reruns.kt` on Android, which reads
/// the same file.
struct Reruns: Codable, Equatable {
    struct Slot: Codable, Hashable {
        /// Sunday-first 1...7, as in `schedule.json`.
        let weekday: Int
        let start: String

        /// Minutes from midnight: the web writes "6:00", the file "06:00".
        var minutes: Int? {
            let parts = start.split(separator: ":").compactMap { Int($0) }
            return parts.count == 2 ? parts[0] * 60 + parts[1] : nil
        }

        func isSame(as other: Slot) -> Bool { weekday == other.weekday && minutes == other.minutes }
    }

    struct Rule: Codable, Equatable {
        let show: String
        let premiere: Slot
        let reruns: [Slot]
    }

    let rules: [Rule]

    /// The rules in use: the server's last ones, else the bundled ones.
    static var shared: Reruns { state.withLock { $0.rules } }

    private struct State {
        var rules: Reruns
        var fetchedAt = Date.distantPast
    }

    private static let state = LockedValue(State(rules: cacheURL.flatMap { try? Data(contentsOf: $0) }.flatMap(parse) ?? bundled))

    private static var cacheURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("reruns-web.json")
    }

    /// `nil` for an answer that can't be the rules; an empty list is one too.
    static func parse(_ data: Data) -> Reruns? {
        guard let reruns = try? JSONDecoder().decode(Reruns.self, from: data), !reruns.rules.isEmpty else { return nil }
        return reruns
    }

    /// Asks the server, at most as often as the programme is asked for.
    /// True when the rules changed; on failure they stay as they were.
    static func refresh() async -> Bool {
        let isDue = state.withLock { state -> Bool in
            guard Date().timeIntervalSince(state.fetchedAt) > ScheduleStore.refreshInterval else { return false }
            state.fetchedAt = Date()
            return true
        }
        guard isDue else { return false }
        guard let data = try? await TracklistService.rerunRules(), let fetched = parse(data) else {
            // Offline: tried again in a minute, not in a quarter of an hour.
            state.withLock { $0.fetchedAt = Date().addingTimeInterval(60 - ScheduleStore.refreshInterval) }
            return false
        }
        if let cacheURL { try? data.write(to: cacheURL, options: .atomic) }
        return state.withLock { state in
            guard state.rules != fetched else { return false }
            state.rules = fetched
            return true
        }
    }

    /// `reruns.json`: the rules shipped with the app.
    static let bundled: Reruns = {
        guard let url = Bundle.main.url(forResource: "reruns", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let reruns = try? JSONDecoder().decode(Reruns.self, from: data) else {
            assertionFailure("reruns.json missing or broken")
            return Reruns(rules: [])
        }
        return reruns
    }()

    func repeats(_ showID: String) -> Bool { rules.contains { $0.show == showID } }

    func airing(of show: Show, weekday: Int) -> Airing? {
        airing(showID: show.id, slot: Slot(weekday: weekday, start: show.start))
    }

    func airing(showID: String, slot: Slot) -> Airing? {
        for rule in rules where rule.show == showID {
            if rule.premiere.isSame(as: slot) { return .premiere }
            if rule.reruns.contains(where: { $0.isSame(as: slot) }) { return .rerun }
        }
        return nil
    }

    func airing(showID: String, startsAt: Date) -> Airing? {
        airing(showID: showID, slot: Self.slot(of: startsAt))
    }

    /// When the episode repeated at `startsAt` was first on; `nil` when that
    /// slot isn't a rerun.
    func premiere(showID: String, startsAt: Date) -> Date? {
        let slot = Self.slot(of: startsAt)
        guard let rule = rules.first(where: { $0.show == showID && $0.reruns.contains { $0.isSame(as: slot) } }) else { return nil }
        return Self.nearest(rule.premiere, to: startsAt, direction: -1)
    }

    /// When the episode first on at `startsAt` is repeated.
    func reruns(showID: String, startsAt: Date) -> [Date] {
        let slot = Self.slot(of: startsAt)
        guard let rule = rules.first(where: { $0.show == showID && $0.premiere.isSame(as: slot) }) else { return [] }
        return rule.reruns.compactMap { Self.nearest($0, to: startsAt, direction: 1) }.sorted()
    }

    private static func slot(of date: Date) -> Slot {
        let parts = ScheduleStore.stationCalendar.dateComponents([.weekday, .hour, .minute], from: date)
        return Slot(weekday: parts.weekday ?? 0, start: "\(parts.hour ?? 0):\(parts.minute ?? 0)")
    }

    /// The closest `slot` before (-1) or after (1) `date`, within a week.
    private static func nearest(_ slot: Slot, to date: Date, direction: Int) -> Date? {
        guard let minutes = slot.minutes else { return nil }
        let calendar = ScheduleStore.stationCalendar
        let midnight = calendar.startOfDay(for: date)
        for days in 0...7 {
            guard let day = calendar.date(byAdding: .day, value: days * direction, to: midnight),
                  calendar.component(.weekday, from: day) == slot.weekday,
                  let found = calendar.date(byAdding: .minute, value: minutes, to: day) else { continue }
            if direction < 0 ? found < date : found > date { return found }
        }
        return nil
    }
}
