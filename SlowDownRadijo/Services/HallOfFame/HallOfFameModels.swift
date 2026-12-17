import Foundation
import SwiftUI

/// Síň slávy (1.7): Posluchač a Diskutující měsíce a roku
/// (`docs/hall-of-fame.md`, `backend/supabase/sql/037_hall_of_fame.sql`).
/// The shapes of the backend's JSON, and the few rules the apps work out
/// themselves (the gap line, which badge goes next to a name).

/// What an award is for. Listening `value`s are seconds, chat ones messages.
enum HofKind: String, Codable, CaseIterable, Identifiable {
    case listenerMonth = "listener_month"
    case chatMonth = "chat_month"
    case listenerYear = "listener_year"
    case chatYear = "chat_year"

    var id: String { rawValue }

    var isListening: Bool { self == .listenerMonth || self == .listenerYear }
    var isYear: Bool { self == .listenerYear || self == .chatYear }

    /// "Posluchač měsíce"
    var title: String {
        switch self {
        case .listenerMonth: L10n.hofListenerOfMonth
        case .chatMonth: L10n.hofChatterOfMonth
        case .listenerYear: L10n.hofListenerOfYear
        case .chatYear: L10n.hofChatterOfYear
        }
    }

    /// The small word inside the hexagon: MĚSÍC, CHAT, ROK.
    var medalKicker: String {
        switch self {
        case .listenerMonth: L10n.hofMedalMonth
        case .chatMonth: L10n.hofMedalChat
        case .listenerYear, .chatYear: L10n.hofMedalYear
        }
    }

    /// "Získá ho Slowrider, který …"
    var about: String {
        switch self {
        case .listenerMonth: L10n.hofAboutListenerMonth
        case .chatMonth: L10n.hofAboutChatMonth
        case .listenerYear: L10n.hofAboutListenerYear
        case .chatYear: L10n.hofAboutChatYear
        }
    }

    /// One badge next to a name: a year's beats a month's, listening beats
    /// the chat. Lower is stronger.
    var badgeRank: Int {
        switch self {
        case .listenerYear: 0
        case .chatYear: 1
        case .listenerMonth: 2
        case .chatMonth: 3
        }
    }

    /// The month's kind with the same subject.
    var monthKind: HofKind { isListening ? .listenerMonth : .chatMonth }
    var yearKind: HofKind { isListening ? .listenerYear : .chatYear }

    /// Gold for listening, the station red for the chat.
    var palette: HofPalette { isListening ? .gold : .red }
}

/// A badge's colours (the hexagon, its inner ring, the text on it).
struct HofPalette: Equatable {
    let fill: Color
    let ring: Color
    let ink: Color
    /// The kicker over a winner's name on the purple card.
    let label: Color

    static let gold = HofPalette(fill: Color(hex: 0xD4A24C), ring: Color(hex: 0xFFE3A3), ink: Color(hex: 0x2A1E06), label: Color(hex: 0xFFE3A3))
    static let red = HofPalette(fill: Color(hex: 0xDB304E), ring: Color(hex: 0xFFB3C0), ink: .white, label: Color(hex: 0xFFC2CD))
    /// Profil: a badge not earned yet.
    static let locked = HofPalette(fill: Color(hex: 0x241C3A), ring: Color(hex: 0x3A3253), ink: Color(hex: 0xA699B8), label: Color(hex: 0xA699B8))
}

/// A month (the first day of it) or a year (1 January), as the backend
/// sends periods: "2026-11-01".
struct HofPeriod: Hashable, Comparable, Codable {
    let year: Int
    let month: Int

    init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    init?(_ text: String) {
        let parts = text.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]) else { return nil }
        year = parts[0]
        month = parts[1]
    }

    init(from decoder: Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        guard let period = HofPeriod(text) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "period \(text)"))
        }
        self = period
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(key)
    }

    /// "2026-11-01"
    var key: String { String(format: "%04d-%02d-01", year, month) }

    static func < (lhs: HofPeriod, rhs: HofPeriod) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month)
    }
}

/// One place in a month or a year. `userID` and `name` are nil when the
/// winner has hidden themselves since (`hofHiddenName`).
struct HofAward: Codable, Equatable, Identifiable {
    let kind: HofKind
    let period: HofPeriod
    let place: Int
    var userID: UUID?
    var name: String?
    let value: Int

    var id: String { "\(kind.rawValue)|\(period.key)|\(place)" }

    enum CodingKeys: String, CodingKey {
        case kind, period, place, value, name
        case userID = "user_id"
    }

    init(kind: HofKind, period: HofPeriod, place: Int, userID: UUID? = nil, name: String? = nil, value: Int) {
        self.kind = kind
        self.period = period
        self.place = place
        self.userID = userID
        self.name = name
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        kind = try c.decode(HofKind.self, forKey: .kind)
        period = try c.decode(HofPeriod.self, forKey: .period)
        place = (try? c.decode(Int.self, forKey: .place)) ?? 1
        userID = try? c.decodeIfPresent(UUID.self, forKey: .userID)
        name = try? c.decodeIfPresent(String.self, forKey: .name)
        value = (try? c.decode(Int.self, forKey: .value)) ?? 0
    }

    var displayName: String { name ?? L10n.hofHiddenName }
}

/// `get_hall_of_fame()`: every award, and every closed month.
struct HallOfFame: Codable, Equatable {
    struct Announced: Codable, Equatable {
        let period: HofPeriod
        let withYear: Bool
        let announcedAt: Date

        enum CodingKeys: String, CodingKey {
            case period
            case withYear = "with_year"
            case announcedAt = "announced_at"
        }

        init(period: HofPeriod, withYear: Bool, announcedAt: Date) {
            self.period = period
            self.withYear = withYear
            self.announcedAt = announcedAt
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            period = try c.decode(HofPeriod.self, forKey: .period)
            withYear = (try? c.decode(Bool.self, forKey: .withYear)) ?? false
            announcedAt = HofDate.decode(c, .announcedAt) ?? .distantPast
        }

        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(period, forKey: .period)
            try c.encode(withYear, forKey: .withYear)
            try c.encode(HofDate.string(announcedAt), forKey: .announcedAt)
        }
    }

    var awards: [HofAward]
    var announced: [Announced]

    var isEmpty: Bool { awards.isEmpty }
}

/// A card in the chat (`hof_recent_announcements()`): one closed month,
/// on 1 January with the year too, and its winners (1st places).
struct HofAnnouncement: Codable, Equatable, Identifiable {
    let period: HofPeriod
    let withYear: Bool
    let announcedAt: Date
    let winners: [HofAward]

    var id: String { period.key }

    enum CodingKeys: String, CodingKey {
        case period, winners
        case withYear = "with_year"
        case announcedAt = "announced_at"
    }

    init(period: HofPeriod, withYear: Bool, announcedAt: Date, winners: [HofAward]) {
        self.period = period
        self.withYear = withYear
        self.announcedAt = announcedAt
        self.winners = winners
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        period = try c.decode(HofPeriod.self, forKey: .period)
        withYear = (try? c.decode(Bool.self, forKey: .withYear)) ?? false
        announcedAt = HofDate.decode(c, .announcedAt) ?? .distantPast
        winners = (try? c.decode([HofAward].self, forKey: .winners)) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(period, forKey: .period)
        try c.encode(withYear, forKey: .withYear)
        try c.encode(HofDate.string(announcedAt), forKey: .announcedAt)
        try c.encode(winners, forKey: .winners)
    }

    func winner(_ kind: HofKind) -> HofAward? {
        winners.first { $0.kind == kind && $0.place == 1 }
    }

    /// The year's winners on 1 January, else the month's.
    var headliners: [HofAward] {
        let year = withYear ? [winner(.listenerYear), winner(.chatYear)].compactMap { $0 } : []
        return year.isEmpty ? [winner(.listenerMonth), winner(.chatMonth)].compactMap { $0 } : year
    }

    /// On 1 January under the year's winners: December's ("A za prosinec").
    var monthRows: [HofAward] {
        guard withYear, headliners.first?.kind.isYear == true else { return [] }
        return [winner(.listenerMonth), winner(.chatMonth)].compactMap { $0 }
    }

    var hasYearHeadline: Bool { headliners.first?.kind.isYear == true }

    /// The viewer's own 1st places in this card, the strongest first.
    func wins(of viewer: UUID?) -> [HofAward] {
        guard let viewer else { return [] }
        return winners.filter { $0.userID == viewer }.sorted { $0.kind.badgeRank < $1.kind.badgeRank }
    }
}

/// `hof_current_badges()`: a title somebody holds now.
struct HofBadge: Codable, Equatable {
    let userID: UUID
    let kind: HofKind
    let period: HofPeriod
    let value: Int

    enum CodingKeys: String, CodingKey {
        case kind, period, value
        case userID = "user_id"
    }
}

/// `hof_user_card(p_user)`: the badge sheet in the chat.
struct HofUserCard: Codable, Equatable {
    struct Win: Codable, Equatable {
        let kind: HofKind
        let period: HofPeriod
        let value: Int
    }

    let userID: UUID
    let name: String?
    let wins: [Win]

    enum CodingKeys: String, CodingKey {
        case name, wins
        case userID = "user_id"
    }
}

/// One race for a title among those who can win it: the listener's value,
/// their place, the leader's and the next place up's values.
struct HofRace: Codable, Equatable {
    let value: Int
    let rank: Int
    var leader: Int?
    var ahead: Int?
}

/// `get_my_hall_of_fame()`.
struct MyHallOfFame: Codable, Equatable {
    struct Award: Codable, Equatable {
        let kind: HofKind
        let period: HofPeriod
        let place: Int
        let value: Int
    }

    struct Races: Codable, Equatable {
        let month: HofPeriod
        let year: HofPeriod
        var listeningMonth: HofRace?
        var listeningYear: HofRace?
        var chatMonth: HofRace?
        var chatYear: HofRace?

        enum CodingKeys: String, CodingKey {
            case month, year
            case listeningMonth = "listening_month"
            case listeningYear = "listening_year"
            case chatMonth = "chat_month"
            case chatYear = "chat_year"
        }

        func month(listening: Bool) -> HofRace? { listening ? listeningMonth : chatMonth }
        func year(listening: Bool) -> HofRace? { listening ? listeningYear : chatYear }
    }

    var hidden: Bool
    var eligible: Bool
    var awards: [Award]
    var race: Races?

    /// 1st places of `kind`, newest first.
    func wins(_ kind: HofKind) -> [Award] {
        awards.filter { $0.kind == kind && $0.place == 1 }.sorted { $0.period > $1.period }
    }
}

// MARK: - Rules

enum HofRules {
    /// "Na 1. místo ti chybí …" only within this share of the leader's value.
    static let leaderShare = 0.10
    /// The chat's counts per month start with December 2026: the first year
    /// with all twelve months (and so a Diskutující roku) is 2027.
    static let firstChatYear = 2027
    /// "NOVĚ" on the newest announcement, the home page's row: this long.
    static let newFor: TimeInterval = 7 * 86_400
    /// The congratulation sheet: awards announced at most this long ago.
    static let congratsWithin: TimeInterval = 45 * 86_400

    /// The gap line: to 1st place within 10 % of the leader, otherwise to
    /// the next place up (`rank - 1`). `nil` at 1st place or with nothing
    /// to compare. Without a `leader` (the Statistiky leaderboard) only the
    /// next place up.
    static func gap(value: Int, rank: Int, leader: Int?, ahead: Int?) -> (place: Int, gap: Int)? {
        guard rank > 1 else { return nil }
        if let leader, leader > value, Double(leader - value) <= leaderShare * Double(leader) {
            return (1, leader - value)
        }
        if let ahead, ahead > value {
            return (max(1, rank - 1), ahead - value)
        }
        if let leader, leader > value {
            return (1, leader - value)
        }
        return nil
    }

    /// One badge per listener: a year's over a month's, listening over the
    /// chat.
    static func badges(_ held: [HofBadge]) -> [UUID: HofKind] {
        var result: [UUID: HofKind] = [:]
        for badge in held {
            if let current = result[badge.userID], current.badgeRank <= badge.kind.badgeRank { continue }
            result[badge.userID] = badge.kind
        }
        return result
    }

    /// Whether a year can have a Diskutující roku.
    static func hasChatYear(_ year: Int) -> Bool { year >= firstChatYear }
}

// MARK: - Formatting

enum HofFormat {
    /// "96 h" (whole hours); under an hour "45 m".
    static func hours(_ seconds: Int) -> String {
        seconds >= 3600 ? "\(StatsFormat.number(seconds / 3600)) h" : StatsFormat.duration(seconds: seconds)
    }

    /// "214 zpráv"
    static func messages(_ count: Int) -> String {
        "\(StatsFormat.number(count)) \(L10n.memberMessages(count))"
    }

    /// A row's value: "96 h" or "214 zpráv".
    static func value(_ kind: HofKind, _ value: Int) -> String {
        kind.isListening ? hours(value) : messages(value)
    }

    /// The card's and the story's value: "96 h s rádiem" or "214 zpráv".
    static func valueLine(_ kind: HofKind, _ value: Int) -> String {
        kind.isListening ? L10n.statsWithRadio(hours(value)) : messages(value)
    }

    /// In a sentence: "96 h s rádiem" or "214 zpráv v chatu".
    static func valueSentence(_ kind: HofKind, _ value: Int) -> String {
        kind.isListening ? L10n.statsWithRadio(hours(value)) : L10n.hofMessagesInChat(messages(value))
    }

    /// A gap in the race: a duration or a number of messages.
    static func gap(listening: Bool, _ amount: Int) -> String {
        listening ? StatsFormat.gapDuration(seconds: amount) : messages(amount)
    }

    /// "Na 1. místo ti chybí 3 h 10 m." or nil at the top.
    static func gapLine(_ race: HofRace, listening: Bool) -> String? {
        HofRules.gap(value: race.value, rank: race.rank, leader: race.leader, ahead: race.ahead)
            .map { L10n.statsGapToPlace($0.place, gap(listening: listening, $0.gap)) }
    }

    /// "Listopad 2026"; a year alone for 1 January: "Rok 2026".
    static func periodTitle(_ period: HofPeriod, year: Bool = false) -> String {
        if year { return capitalized(L10n.hofYearPeriod(period.year)) }
        return "\(capitalized(L10n.hofMonth(period.month, genitive: false))) \(period.year)"
    }

    /// In a sentence: "listopad" or "rok 2026".
    static func periodInSentence(_ kind: HofKind, _ period: HofPeriod) -> String {
        kind.isYear ? L10n.hofYearPeriod(period.year) : L10n.hofMonth(period.month, genitive: false)
    }

    /// "Posluchač listopadu", "Diskutující roku 2026".
    static func title(_ kind: HofKind, _ period: HofPeriod) -> String {
        let genitive = L10n.hofMonth(period.month, genitive: true)
        switch kind {
        case .listenerMonth: return L10n.hofListenerOf(genitive)
        case .chatMonth: return L10n.hofChatterOf(genitive)
        case .listenerYear: return L10n.hofListenerOfYearNumber(period.year)
        case .chatYear: return L10n.hofChatterOfYearNumber(period.year)
        }
    }

    /// The big text in the hexagon: "#1", or the year.
    static func medalNumber(_ kind: HofKind, _ period: HofPeriod?, showYear: Bool) -> String {
        if showYear, kind.isYear, let period { return "\(period.year)" }
        return "#1"
    }

    static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }
}

/// Timestamps as PostgREST sends them ("2026-12-01T06:00:00.123+00:00").
enum HofDate {
    static func decode<K: CodingKey>(_ container: KeyedDecodingContainer<K>, _ key: K) -> Date? {
        if let text = try? container.decodeIfPresent(String.self, forKey: key) {
            return ChatMessage.parseDate(text)
        }
        return nil
    }

    static func string(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }
}
