import Foundation

/// One row of `chat_messages` (`backend/supabase/sql/020_chat.sql`), as
/// PostgREST and Realtime send it.
struct ChatMessage: Identifiable, Equatable, Decodable {
    enum Role: String, Decodable {
        case listener, supporter, dj, admin
    }

    let id: Int64
    /// `nil` once the author deleted their account.
    let userID: UUID?
    /// The author's current name; `nil` for a deleted account.
    let authorName: String?
    let role: Role
    /// `nil` once a moderator deleted the message.
    let body: String?
    let showID: String?
    let showTitle: String?
    let createdAt: Date
    let deletedAt: Date?
    let pinnedAt: Date?
    /// The message this one answers (1.4), with its quote as the server keeps
    /// it (`030_chat_replies.sql`); `nil` for an ordinary message.
    let replyTo: ChatQuote?
    /// When the author last changed the text (1.7, `036_chat_edits.sql`);
    /// the apps show "upraveno" next to the time.
    let editedAt: Date?

    var isDeleted: Bool { deletedAt != nil || body == nil }
    var isReply: Bool { replyTo != nil }
    var isEdited: Bool { editedAt != nil && !isDeleted }

    /// How long after sending the author can still change a message (the
    /// server checks the same, `edit_expired`).
    static let editWindow: TimeInterval = 15 * 60

    /// The viewer wrote it, it's still there and it's under 15 minutes old.
    func canEdit(viewer: UUID?, now: Date = AppClock.now) -> Bool {
        guard let viewer, userID == viewer, !isDeleted else { return false }
        return now.timeIntervalSince(createdAt) < Self.editWindow
    }

    enum CodingKeys: String, CodingKey {
        case id
        case userID = "user_id"
        case authorName = "author_name"
        case role = "author_role"
        case body
        case showID = "show_id"
        case showTitle = "show_title"
        case createdAt = "created_at"
        case deletedAt = "deleted_at"
        case pinnedAt = "pinned_at"
        case replyToID = "reply_to_id"
        case replyToUserID = "reply_to_user_id"
        case replyToAuthor = "reply_to_author"
        case replyToRole = "reply_to_role"
        case replyToBody = "reply_to_body"
        case editedAt = "edited_at"
    }

    init(id: Int64, userID: UUID?, authorName: String?, role: Role = .listener, body: String?,
         showID: String? = nil, showTitle: String? = nil, createdAt: Date,
         deletedAt: Date? = nil, pinnedAt: Date? = nil, replyTo: ChatQuote? = nil, editedAt: Date? = nil) {
        self.id = id
        self.userID = userID
        self.authorName = authorName
        self.role = role
        self.body = body
        self.showID = showID
        self.showTitle = showTitle
        self.createdAt = createdAt
        self.deletedAt = deletedAt
        self.pinnedAt = pinnedAt
        self.replyTo = replyTo
        self.editedAt = editedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int64.self, forKey: .id)
        userID = try c.decodeIfPresent(UUID.self, forKey: .userID)
        authorName = try c.decodeIfPresent(String.self, forKey: .authorName)
        role = (try? c.decode(Role.self, forKey: .role)) ?? .listener
        body = try c.decodeIfPresent(String.self, forKey: .body)
        showID = try c.decodeIfPresent(String.self, forKey: .showID)
        showTitle = try c.decodeIfPresent(String.self, forKey: .showTitle)
        // Timestamps come as text from both PostgREST and Realtime, in
        // slightly different shapes ("…T07:04:00.123+00:00", "… 07:04:00+00").
        func date(_ key: CodingKeys) -> Date? {
            (try? c.decodeIfPresent(String.self, forKey: key)).flatMap { $0 }.flatMap(ChatMessage.parseDate)
        }
        createdAt = date(.createdAt) ?? AppClock.now
        deletedAt = date(.deletedAt)
        pinnedAt = date(.pinnedAt)
        editedAt = date(.editedAt)
        if let replyID = try? c.decodeIfPresent(Int64.self, forKey: .replyToID) {
            replyTo = ChatQuote(
                id: replyID,
                userID: try? c.decodeIfPresent(UUID.self, forKey: .replyToUserID),
                authorName: try? c.decodeIfPresent(String.self, forKey: .replyToAuthor),
                role: (try? c.decodeIfPresent(Role.self, forKey: .replyToRole)) ?? .listener,
                body: try? c.decodeIfPresent(String.self, forKey: .replyToBody)
            )
        } else {
            replyTo = nil
        }
    }

    static func parseDate(_ text: String) -> Date? {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: text) { return date }
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: text) { return date }
        return AccountError.parseDate(text.replacingOccurrences(of: "T", with: " "))
    }

    /// The message is a single emoji ("🔥") — those can merge into "🔥 ×4".
    /// An emoji sent as a reply stays on its own, with its quote.
    var singleEmoji: String? {
        guard let body, !isDeleted, !isReply else { return nil }
        let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count == 1, let character = text.first, character.isChatEmoji else { return nil }
        return text
    }
}

/// The message a reply answers, as the reply carries it: the author, their
/// role and the first 140 characters. No body = "Původní zpráva už tu není"
/// (deleted by a moderator, or gone after 90 days).
struct ChatQuote: Equatable {
    let id: Int64
    let userID: UUID?
    let authorName: String?
    let role: ChatMessage.Role
    let body: String?

    init(id: Int64, userID: UUID?, authorName: String?, role: ChatMessage.Role, body: String?) {
        self.id = id
        self.userID = userID
        self.authorName = authorName
        self.role = role
        self.body = body
    }

    init(_ message: ChatMessage) {
        self.init(id: message.id, userID: message.userID, authorName: message.authorName,
                  role: message.role, body: message.body)
    }

    /// What the quote line shows to `viewer` (Figma "Chat/Citace").
    enum Display: Equatable {
        /// "karolina.pivnivila · Výsadba nové chmelnice…"
        case message(name: String, role: ChatMessage.Role, body: String)
        /// "Ty · Tenhle groove jede 🔥" — a reply to the viewer.
        case mine(body: String)
        /// "Původní zpráva už tu není"
        case unavailable
    }

    func display(viewer: UUID?, hidden: Set<UUID> = []) -> Display {
        guard let body = body?.trimmingCharacters(in: .whitespacesAndNewlines), !body.isEmpty else { return .unavailable }
        if let userID, hidden.contains(userID) { return .unavailable }
        let line = body.split(whereSeparator: \.isNewline).joined(separator: " ")
        if let userID, userID == viewer { return .mine(body: line) }
        return .message(name: authorName ?? L10n.deletedAccount, role: role, body: line)
    }

    /// The reply answers the viewer's own message.
    func isTo(_ viewer: UUID?) -> Bool {
        guard let viewer, let userID, body != nil else { return false }
        return userID == viewer
    }
}

extension Character {
    var isChatEmoji: Bool {
        guard let first = unicodeScalars.first else { return false }
        return first.properties.isEmojiPresentation
            || (first.properties.isEmoji && unicodeScalars.count > 1)
    }
}

/// A message the listener sent that the server hasn't confirmed yet
/// (Figma K: "odesílám…", "Neodesláno · Zkusit znovu").
struct OutgoingChatMessage: Identifiable, Equatable {
    enum Status: Equatable { case sending, failed }

    let id: UUID
    let body: String
    let createdAt: Date
    var status: Status
    /// The message it answers, if any.
    var replyTo: ChatQuote? = nil
}

/// What the chat stream draws, worked out from the messages
/// (`docs/chat-concept.md`, "Pravidla předělů"):
///
/// * A divider only before the first message of a day or a show — days and
///   shows nobody wrote in never appear. "Dnes · 07:00 Morning Coffee" when
///   the day changes, "22:00 Noční linka" for the next show that day.
/// * The same emoji sent in a row, each within 60 s of the last, merges into
///   one "🔥 ×4 · nela, marty a 2 další".
/// * Listeners the reader hid are left out.
/// * Síň slávy's cards (1.7) are not messages: they are merged in by when
///   they were announced, with the same dividers.
enum ChatTimeline {
    enum Row: Identifiable, Equatable {
        case divider(id: String, text: String)
        case message(ChatMessage)
        /// `time`: when the last of the run was sent.
        case emoji(id: String, emoji: String, count: Int, names: [String], time: Date)
        case outgoing(OutgoingChatMessage)
        /// Síň slávy's winners (1.7).
        case announcement(HofAnnouncement)

        var id: String {
            switch self {
            case .divider(let id, _): return "d-\(id)"
            case .message(let message): return "m-\(message.id)"
            case .emoji(let id, _, _, _, _): return "e-\(id)"
            case .outgoing(let message): return "o-\(message.id)"
            case .announcement(let announcement): return Self.announcementID(announcement.id)
            }
        }

        static func announcementID(_ key: String) -> String { "h-\(key)" }
    }

    /// Names the show for a divider: its start ("07:00") and title.
    struct ShowLabel {
        var start: String?
        var title: String
    }

    static let emojiMergeWindow: TimeInterval = 60

    static var isCzech: Bool { LocalizationManager.shared.language == .cs }

    static func rows(
        messages: [ChatMessage],
        outgoing: [OutgoingChatMessage] = [],
        outgoingShow: (id: String?, title: String?) = (nil, nil),
        hidden: Set<UUID> = [],
        announcements: [HofAnnouncement] = [],
        showAt: (Date) -> String? = { _ in nil },
        now: Date = AppClock.now,
        calendar: Calendar = ScheduleStore.stationCalendar,
        showLabel: (_ showID: String?, _ title: String?, _ at: Date) -> ShowLabel?
    ) -> [Row] {
        var rows: [Row] = []
        var lastKey: (day: Date, show: String)?
        var group: (first: ChatMessage, last: ChatMessage, emoji: String, count: Int, names: [String])?

        func flushGroup() {
            guard let g = group else { return }
            if g.count == 1 {
                rows.append(.message(g.first))
            } else {
                rows.append(.emoji(id: "\(g.first.id)", emoji: g.emoji, count: g.count, names: g.names, time: g.last.createdAt))
            }
            group = nil
        }

        func divide(at date: Date, showID: String?, title: String?, id: String) {
            let day = calendar.startOfDay(for: date)
            let show = showID ?? ""
            if let last = lastKey, last.day == day, last.show == show { return }
            flushGroup()
            let dayChanged = lastKey?.day != day
            lastKey = (day, show)
            var parts: [String] = []
            if dayChanged { parts.append(dividerDayLabel(day, now: now, calendar: calendar)) }
            if let label = showLabel(showID, title, date) {
                parts.append([label.start, label.title].compactMap { $0 }.joined(separator: " "))
            } else if showID == nil {
                parts.append(L10n.chatNoShow)
            }
            if !parts.isEmpty {
                rows.append(.divider(id: id, text: parts.joined(separator: " · ")))
            }
        }

        var cards = announcements.sorted { $0.announcedAt < $1.announcedAt }[...]
        func announce(upTo date: Date?) {
            while let card = cards.first, date.map({ card.announcedAt <= $0 }) ?? true {
                cards = cards.dropFirst()
                divide(at: card.announcedAt, showID: showAt(card.announcedAt), title: nil, id: "h-\(card.id)")
                flushGroup()
                rows.append(.announcement(card))
            }
        }

        for message in messages where message.userID.map({ !hidden.contains($0) }) ?? true {
            announce(upTo: message.createdAt)
            divide(at: message.createdAt, showID: message.showID, title: message.showTitle, id: "\(message.id)")

            if let emoji = message.singleEmoji {
                if var g = group, g.emoji == emoji,
                   message.createdAt.timeIntervalSince(g.last.createdAt) <= emojiMergeWindow {
                    g.last = message
                    g.count += 1
                    let name = message.authorName ?? L10n.deletedAccount
                    if !g.names.contains(name) { g.names.append(name) }
                    group = g
                    continue
                }
                flushGroup()
                group = (message, message, emoji, 1, [message.authorName ?? L10n.deletedAccount])
                continue
            }
            flushGroup()
            rows.append(.message(message))
        }
        flushGroup()
        announce(upTo: nil)

        for message in outgoing {
            divide(at: message.createdAt, showID: outgoingShow.id, title: outgoingShow.title, id: message.id.uuidString)
            rows.append(.outgoing(message))
        }
        return rows
    }

    /// A line of the home page ticker: a message, or the last of a run of
    /// the same emoji ("🔥 ×4").
    struct HomeLine: Identifiable, Equatable {
        let message: ChatMessage
        var count = 1
        var id: Int64 { message.id }
    }

    /// The home page's lines: the same emoji in a row (within 60 s) is one line.
    static func homeLines(_ messages: [ChatMessage]) -> [HomeLine] {
        var lines: [HomeLine] = []
        for message in messages {
            if let emoji = message.singleEmoji, let last = lines.last, last.message.singleEmoji == emoji,
               message.createdAt.timeIntervalSince(last.message.createdAt) <= emojiMergeWindow {
                lines[lines.count - 1] = HomeLine(message: message, count: last.count + 1)
            } else {
                lines.append(HomeLine(message: message))
            }
        }
        return lines
    }

    /// "Dnes", "Včera", "Po 10. 11."
    static func dayLabel(_ day: Date, now: Date, calendar: Calendar) -> String {
        let today = calendar.startOfDay(for: now)
        if day == today { return L10n.chatToday }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today), day == yesterday {
            return L10n.chatYesterday
        }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: ChatTimeline.isCzech ? "cs_CZ" : "en_GB")
        formatter.setLocalizedDateFormatFromTemplate(ChatTimeline.isCzech ? "EEEEEE d M" : "EEE d MMM")
        let text = formatter.string(from: day)
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    /// A day divider (1.5): today and yesterday carry their date too
    /// ("Dnes, 2. 12.", "Včera, 1. 12."); older days are "Po 30. 11." already.
    static func dividerDayLabel(_ day: Date, now: Date, calendar: Calendar) -> String {
        let label = dayLabel(day, now: now, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)
        guard day == today || day == yesterday else { return label }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        if ChatTimeline.isCzech {
            formatter.dateFormat = "d. M."
        } else {
            formatter.locale = Locale(identifier: "en_GB")
            formatter.dateFormat = "d MMM"
        }
        return label + ", " + formatter.string(from: day)
    }

    /// "12:45": the time next to a message's author (1.5), station time.
    static func timeLabel(_ date: Date, calendar: Calendar = ScheduleStore.stationCalendar) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "H:mm"
        return formatter.string(from: date)
    }

    /// "nela, marty a 2 další"
    static func names(_ names: [String]) -> String {
        if names.count <= 2 { return names.joined(separator: ChatTimeline.isCzech ? " a " : " and ") }
        return L10n.chatNamesAndMore(names.prefix(2).joined(separator: ", "), names.count - 2)
    }

    /// "Včera 23:41 · Noční linka" — the time line in a message's menu.
    static func timeLine(for message: ChatMessage, now: Date = AppClock.now, calendar: Calendar = ScheduleStore.stationCalendar) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: ChatTimeline.isCzech ? "cs_CZ" : "en_GB")
        formatter.dateFormat = "H:mm"
        var text = dayLabel(calendar.startOfDay(for: message.createdAt), now: now, calendar: calendar)
            + " " + formatter.string(from: message.createdAt)
        if let title = message.showTitle { text += " · " + title }
        if message.isEdited { text += " · " + L10n.chatEdited }
        return text
    }
}
