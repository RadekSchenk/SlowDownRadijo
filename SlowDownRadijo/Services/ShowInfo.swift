import Foundation

/// The texts behind the show detail and host profile (1.5), from
/// `hosts.json`: written for the app from slowdownradijo.cz and edited to
/// the same length and tone. Times come from the programme, not from here.
/// Android reads the same file (`ShowInfo.kt`).
struct ShowInfo: Decodable {
    struct Localized: Decodable, Hashable {
        let cs: String
        let en: String

        var text: String { L10n.isEnglish ? en : cs }
    }

    struct Link: Decodable, Hashable, Identifiable {
        /// instagram, youtube, mixcloud, soundcloud
        let kind: String
        let url: URL
        var id: URL { url }

        var title: String {
            switch kind {
            case "instagram": return "Instagram"
            case "youtube": return "YouTube"
            case "mixcloud": return "Mixcloud"
            case "soundcloud": return "SoundCloud"
            default: return url.host ?? kind
            }
        }
    }

    struct Host: Decodable, Hashable, Identifiable {
        let id: String
        let name: String
        /// A bundled `Host…` imageset; `nil` shows the initials.
        let imageName: String?
        let role: Localized
        let bio: Localized?
        let links: [Link]

        var initials: String {
            let words = name.replacingOccurrences(of: "DJ ", with: "").split(separator: " ")
            return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
        }
    }

    struct ShowText: Decodable {
        let id: String
        let hostIds: [String]
        let about: Localized?
    }

    let hosts: [Host]
    let shows: [ShowText]

    static let shared: ShowInfo = {
        guard let url = Bundle.main.url(forResource: "hosts", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let info = try? JSONDecoder().decode(ShowInfo.self, from: data) else {
            return ShowInfo(hosts: [], shows: [])
        }
        return info
    }()

    func host(id: String) -> Host? { hosts.first { $0.id == id } }

    /// The show's own text; the programme's short summary when it has none.
    func about(for show: Show) -> String? {
        shows.first { $0.id == show.id }?.about?.text ?? show.localizedSummary
    }

    func hosts(for show: Show) -> [Host] {
        (shows.first { $0.id == show.id }?.hostIds ?? []).compactMap(host(id:))
    }

    /// The host's shows, once each, in the order of the week.
    func shows(of host: Host, in days: [ScheduleDay]) -> [Show] {
        let ids = Set(shows.filter { $0.hostIds.contains(host.id) }.map(\.id))
        var seen = Set<String>()
        return ShowSlots.mondayFirst(days).flatMap(\.shows).filter { ids.contains($0.id) && seen.insert($0.id).inserted }
    }
}

/// When a show is on during the week: "Po–Pá 7:00–9:00", "Út, Čt 15:00–16:00".
enum ShowSlots {
    struct Slot: Equatable {
        let weekdays: [Int]
        let start: String
        let end: String
    }

    /// Monday first, as the week is read in Czech.
    static let weekOrder = [2, 3, 4, 5, 6, 7, 1]

    static func mondayFirst(_ days: [ScheduleDay]) -> [ScheduleDay] {
        weekOrder.compactMap { weekday in days.first { $0.weekday == weekday } }
    }

    /// The show's times, the same time on several days in one slot. More than
    /// four different times (The Best of Slow Down) reads as "every day".
    static func slots(for showID: String, in days: [ScheduleDay]) -> [Slot] {
        var order: [String] = []
        var byTime: [String: (start: String, end: String, weekdays: [Int])] = [:]
        for day in mondayFirst(days) {
            for show in day.shows where show.id == showID {
                let key = "\(show.start)-\(show.end)"
                if byTime[key] == nil {
                    order.append(key)
                    byTime[key] = (show.start, show.end, [])
                }
                if byTime[key]?.weekdays.contains(day.weekday) == false {
                    byTime[key]?.weekdays.append(day.weekday)
                }
            }
        }
        return order.compactMap { byTime[$0] }.map { Slot(weekdays: $0.weekdays, start: $0.start, end: $0.end) }
    }

    /// "Po–Pá", "Út, Čt", "So".
    static func daysLabel(_ weekdays: [Int]) -> String {
        let positions = weekdays.compactMap { weekOrder.firstIndex(of: $0) }.sorted()
        var parts: [String] = []
        var index = 0
        while index < positions.count {
            var end = index
            while end + 1 < positions.count, positions[end + 1] == positions[end] + 1 { end += 1 }
            let first = L10n.shortDayName(weekday: weekOrder[positions[index]])
            let last = L10n.shortDayName(weekday: weekOrder[positions[end]])
            switch end - index {
            case 0: parts.append(first)
            case 1: parts.append(first); parts.append(last)
            default: parts.append("\(first)–\(last)")
            }
            index = end + 1
        }
        return parts.joined(separator: ", ")
    }

    /// "7:00–9:00" (no leading zero, as the rest of the app's times).
    static func timeLabel(_ slot: Slot) -> String {
        "\(trim(slot.start))–\(trim(slot.end))"
    }

    static func trim(_ time: String) -> String {
        time.hasPrefix("0") && time.count == 5 ? String(time.dropFirst()) : time
    }

    /// When it's next on: "dnes 20:00", "zítra 7:00", "St 7:00"; `nil`
    /// while it's on air (or not on in the coming week).
    static func nextAiring(for showID: String, in days: [ScheduleDay], now: Date = AppClock.now,
                           calendar: Calendar = ScheduleStore.stationCalendar) -> String? {
        let today = calendar.startOfDay(for: now)
        for offset in 0..<8 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let weekday = calendar.component(.weekday, from: date)
            guard let day = days.first(where: { $0.weekday == weekday }) else { continue }
            for show in day.shows where show.id == showID {
                guard let start = minutes(show.start) else { continue }
                let startDate = date.addingTimeInterval(TimeInterval(start * 60))
                if startDate <= now { continue }
                let dayText: String
                switch offset {
                case 0: dayText = L10n.showToday
                case 1: dayText = L10n.showTomorrow
                default: dayText = L10n.shortDayName(weekday: weekday)
                }
                return "\(dayText) \(trim(show.start))"
            }
        }
        return nil
    }

    private static func minutes(_ time: String) -> Int? {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        return parts[0] * 60 + parts[1]
    }
}
