import SwiftUI

/// How a role shows in the chat (Figma "Chat/Zpráva"): only the name's
/// colour changes — listener `mutedText`, supporter `gold` + ★, DJ and
/// admin `liveRed` (DJ also with its "DJ" tag).
enum ChatStyle {
    static func nameColor(_ role: ChatMessage.Role) -> Color {
        switch role {
        case .listener: return Theme.mutedText
        case .supporter: return Theme.gold
        case .dj, .admin: return Theme.liveRed
        }
    }

    static func name(_ message: ChatMessage) -> String {
        message.authorName ?? L10n.deletedAccount
    }

    /// The curved line from a quote to the replier's name.
    static let spine = Theme.chatThread

    static let quickEmoji = ["🔥", "❤️", "😂", "🎵", "👏", "💜", "🎧"]

    static let pickerEmoji = [
        "😀", "😂", "🥲", "😍", "😎", "🤩", "🥳", "😴",
        "🤔", "😮", "😢", "😡", "🙏", "👏", "🙌", "👋",
        "👍", "👎", "💪", "🤘", "✌️", "🫶", "❤️", "💜",
        "🔥", "✨", "🎵", "🎶", "🎧", "🎙️", "📻", "💿",
        "☕️", "🍺", "🍷", "🌙", "☀️", "🌧️", "🌊", "🌿",
    ]
}

/// "Moderátor" next to a host's name.
struct ChatHostTag: View {
    @ObservedObject private var loc = LocalizationManager.shared

    var body: some View {
        Text(L10n.chatHostBadge)
            .font(Theme.Typography.Copy.captionStrong)
            .foregroundStyle(Theme.liveText)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Theme.liveRed.opacity(0.16), in: RoundedRectangle(cornerRadius: Theme.Radius.badge, style: .continuous))
    }
}

/// The author line of a message in the chat sheet.
struct ChatAuthorLine: View {
    let name: String
    let role: ChatMessage.Role
    /// When it was sent (1.5); `nil` while it's still on its way.
    var time: Date? = nil
    /// Síň slávy (1.7): the title the author holds now, and its sheet.
    var badge: HofKind? = nil
    var onBadgeTap: (() -> Void)? = nil
    /// "· upraveno" after the time (1.7).
    var edited = false

    var body: some View {
        HStack(spacing: 6) {
            Text(name)
                .font(Theme.Typography.Copy.labelStrong)
                .foregroundStyle(ChatStyle.nameColor(role))
                .lineLimit(1)
            if role == .supporter {
                Text("★")
                    .font(Theme.Typography.Copy.labelStrong)
                    .foregroundStyle(Theme.gold)
            }
            if let badge {
                HofNameBadge(kind: badge) { onBadgeTap?() }
            }
            if role == .dj {
                ChatHostTag()
            }
            if let time {
                Text(ChatTimeline.timeLabel(time))
                    .font(Theme.Typography.Copy.caption)
                    .foregroundStyle(Theme.subtleText)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            if edited {
                Text((time == nil ? "" : "· ") + L10n.chatEdited)
                    .font(Theme.Typography.Copy.caption)
                    .foregroundStyle(Theme.subtleText)
                    .lineLimit(1)
            }
        }
    }
}

/// One message in the chat sheet: the name and the time (1.5) above the
/// text. A reply has its quote above the name (Figma "Chat/Zpráva s
/// odpovědí").
struct ChatMessageRow: View {
    let message: ChatMessage
    var quote: ChatQuote.Display? = nil
    var onQuoteTap: (() -> Void)? = nil
    /// The reactions under it (1.5).
    var reactions: [ChatService.ReactionCount] = []
    var onReact: ((String) -> Void)? = nil
    var onReactionsHold: (() -> Void)? = nil
    /// Síň slávy (1.7): the author's badge.
    var badge: HofKind? = nil
    var onBadgeTap: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            if let quote {
                ChatQuoteLine(display: quote, onTap: onQuoteTap)
                    .padding(.bottom, -2)
            }
            ChatAuthorLine(name: ChatStyle.name(message), role: message.role, time: message.createdAt,
                           badge: badge, onBadgeTap: onBadgeTap, edited: message.isEdited)
            if message.isDeleted {
                Text(L10n.chatDeletedByModerator)
                    .font(Theme.Typography.Copy.reading.italic())
                    .foregroundStyle(Theme.subtleText)
            } else {
                Text(message.body ?? "")
                    .font(Theme.Typography.Copy.reading)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.disabled)
                if !reactions.isEmpty {
                    ChatReactionChips(counts: reactions, onTap: onReact, onHold: onReactionsHold)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// The quote above a reply (Figma "Chat/Citace", variant A): one line,
/// "karolina.pivnivila · Výsadba nové chmelnice…", and a thin curved line
/// that runs from it down to the replier's name. Tapping it jumps to the
/// original.
struct ChatQuoteLine: View {
    let display: ChatQuote.Display
    var onTap: (() -> Void)? = nil

    var body: some View {
        Button { onTap?() } label: {
            HStack(alignment: .bottom, spacing: Theme.Spacing.xs) {
                ChatSpine()
                    .stroke(ChatStyle.spine, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .frame(width: 26, height: 14)
                text
                    .font(Theme.Typography.Copy.label)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.bottom, -3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(onTap == nil || display == .unavailable)
        .accessibilityLabel(accessibilityText)
    }

    private var text: Text {
        let bold = Theme.Typography.Copy.labelStrong
        switch display {
        case .message(let name, let role, let body):
            var head = Text(name).font(bold).foregroundColor(ChatStyle.nameColor(role))
            if role == .supporter { head = head + Text(" ★").font(bold).foregroundColor(Theme.gold) }
            return head + Text(" · " + body).foregroundColor(Theme.subtleText)
        case .mine(let body):
            return Text(L10n.chatQuoteYou).font(bold).foregroundColor(Theme.textPrimary)
                + Text(" · " + body).foregroundColor(Theme.subtleText)
        case .unavailable:
            return Text(L10n.chatQuoteUnavailable).foregroundColor(Theme.subtleText)
        }
    }

    private var accessibilityText: String {
        switch display {
        case .message(let name, _, let body): return "\(L10n.chatReplyTo(name)): \(body)"
        case .mine(let body): return "\(L10n.chatReplyToYou): \(body)"
        case .unavailable: return L10n.chatQuoteUnavailable
        }
    }
}

/// ╭── from the quote, bending down towards the name below.
struct ChatSpine: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 26, sy = rect.height / 14
        var path = Path()
        path.move(to: CGPoint(x: 5 * sx, y: 14 * sy))
        path.addLine(to: CGPoint(x: 5 * sx, y: 9.5 * sy))
        path.addCurve(to: CGPoint(x: 10 * sx, y: 5 * sy),
                      control1: CGPoint(x: 5 * sx, y: 6.5 * sy),
                      control2: CGPoint(x: 7 * sx, y: 5 * sy))
        path.addLine(to: CGPoint(x: 24 * sx, y: 5 * sy))
        return path
    }
}

/// "🔥 ×4  nela, marty a 2 další"
struct ChatEmojiGroupRow: View {
    let emoji: String
    let count: Int
    let names: [String]
    var time: Date? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.sm) {
            Text(emoji)
                .font(.system(size: 20))
            Text("×\(count)")
                .font(Theme.Typography.Copy.labelStrong)
                .foregroundStyle(Theme.textPrimary)
            Text(ChatTimeline.names(names))
                .font(Theme.Typography.Copy.label)
                .foregroundStyle(Theme.mutedText)
                .lineLimit(1)
            if let time {
                Text(ChatTimeline.timeLabel(time))
                    .font(Theme.Typography.Copy.caption)
                    .foregroundStyle(Theme.subtleText)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// "—— Dnes · 07:00 Morning Coffee ——"
struct ChatDividerRow: View {
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            line
            Text(text)
                .font(Theme.Typography.Copy.label)
                .foregroundStyle(Theme.subtleText)
                .lineLimit(1)
                .layoutPriority(1)
            line
        }
        .padding(.vertical, 2)
        .accessibilityAddTraits(.isHeader)
    }

    private var line: some View {
        Rectangle()
            .fill(Theme.subtleText.opacity(0.3))
            .frame(height: 1)
            .frame(minWidth: 12)
    }
}

/// The listener's own message before the server confirmed it.
struct ChatOutgoingRow: View {
    let message: OutgoingChatMessage
    let name: String
    let role: ChatMessage.Role
    var quote: ChatQuote.Display? = nil
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            if let quote {
                ChatQuoteLine(display: quote)
                    .padding(.bottom, -2)
            }
            ChatAuthorLine(name: name, role: role)
            Text(message.body)
                .font(Theme.Typography.Copy.reading)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            switch message.status {
            case .sending:
                Text(L10n.chatSending)
                    .font(Theme.Typography.Copy.label)
                    .foregroundStyle(Theme.subtleText)
            case .failed:
                Button(action: onRetry) {
                    Text("\(L10n.chatNotSent) · \(L10n.chatRetry)")
                        .font(Theme.Typography.Copy.labelBold)
                        .foregroundStyle(Theme.liveText)
                }
                .buttonStyle(.plain)
            }
        }
        .opacity(message.status == .sending ? 0.6 : 1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Reactions (1.5)

/// The chips under a message: "❤️ 2  🔥 5", the listener's own one tinted.
/// Tapping a chip adds that reaction (or takes it back); holding one lists
/// who reacted. More kinds than fit are behind "+3" (1.8), which lists them too.
struct ChatReactionChips: View {
    let counts: [ChatService.ReactionCount]
    var onTap: ((String) -> Void)? = nil
    var onHold: (() -> Void)? = nil

    var body: some View {
        let chips = ChatService.reactionChips(counts)
        HStack(spacing: 6) {
            ForEach(chips.shown) { reaction in
                chip(reaction)
            }
            if chips.more > 0 {
                Button { onHold?() } label: {
                    Text("+\(chips.more)")
                        .font(Theme.Typography.Copy.captionStrong)
                        .monospacedDigit()
                        .foregroundStyle(Theme.mutedText)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .frame(height: 26)
                        .background(Theme.statsCardRaised, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(L10n.chatReactionsTitle), +\(chips.more)")
            }
        }
        .padding(.top, 2)
    }

    private func chip(_ reaction: ChatService.ReactionCount) -> some View {
        HStack(spacing: Theme.Spacing.xs) {
            Text(reaction.emoji)
                .font(.system(size: 14))
            Text("\(reaction.count)")
                .font(Theme.Typography.Copy.captionStrong)
                .monospacedDigit()
                .foregroundStyle(reaction.isMine ? Theme.textPrimary : Theme.mutedText)
        }
        .padding(.horizontal, Theme.Spacing.sm)
        .frame(height: 26)
        .background(
            reaction.isMine ? Theme.liveRed.opacity(0.22) : Theme.statsCardRaised,
            in: Capsule()
        )
        .overlay(Capsule().strokeBorder(reaction.isMine ? Theme.liveRed.opacity(0.7) : .clear, lineWidth: 1))
        .contentShape(Capsule())
        .onTapGesture { onTap?(reaction.emoji) }
        .onLongPressGesture(minimumDuration: 0.35) { onHold?() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.chatReactionCount(reaction.emoji, reaction.count)
                            + (reaction.isMine ? ", " + L10n.chatReactionMine : ""))
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(reaction.isMine ? .isSelected : [])
        .accessibilityAction { onTap?(reaction.emoji) }
        .accessibilityAction(named: L10n.chatReactionsTitle) { onHold?() }
    }
}

/// The reactions at the top of a message's menu, the listener's own one
/// circled: six at hand, the rest unfolded by "+" (1.8).
struct ChatReactionStrip: View {
    let mine: String?
    let onPick: (String) -> Void

    @State private var showsAll = false

    var body: some View {
        let row = ChatService.reactionRow(mine: mine)
        VStack(spacing: Theme.Spacing.sm) {
            HStack(spacing: 0) {
                ForEach(row, id: \.self) { emoji in
                    button(emoji) {
                        circle(mine == emoji) { Text(emoji).font(.system(size: 24)) }
                    }
                }
                Button {
                    withAnimation(Motion.smoothOut(Motion.fast)) { showsAll.toggle() }
                } label: {
                    circle(false) {
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .rotationEffect(.degrees(showsAll ? 45 : 0))
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L10n.chatReactionsMore)
                .accessibilityValue(showsAll ? L10n.chatReactionsMoreOpen : "")
                .accessibilityIdentifier("chat.reactions.more")
            }
            if showsAll {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
                    ForEach(ChatStyle.pickerEmoji.filter { !row.contains($0) }, id: \.self) { emoji in
                        button(emoji) {
                            Text(emoji)
                                .font(.system(size: 26))
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .contentShape(Rectangle())
                        }
                    }
                }
                .transition(.opacity)
            }
        }
    }

    private func button(_ emoji: String, @ViewBuilder label: () -> some View) -> some View {
        Button { onPick(emoji) } label: { label() }
            .buttonStyle(.plain)
            .accessibilityLabel(emoji)
            .accessibilityAddTraits(mine == emoji ? .isSelected : [])
    }

    /// The whole seventh of the row takes the tap, not just the circle.
    private func circle(_ isMine: Bool, @ViewBuilder content: () -> some View) -> some View {
        content()
            .frame(width: 42, height: 42)
            .background(Circle().fill(isMine ? Theme.liveRed.opacity(0.22) : Theme.statsCardRaised))
            .overlay(Circle().strokeBorder(isMine ? Theme.liveRed.opacity(0.7) : .clear, lineWidth: 1.5))
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .contentShape(Rectangle())
    }
}

/// Who reacted to a message (holding a chip): name and emoji, newest first.
struct ChatReactionNamesSheet: View {
    let message: ChatMessage

    @ObservedObject private var chat = ChatService.shared
    @ObservedObject private var loc = LocalizationManager.shared
    @State private var names: [ChatService.ReactionName]?
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.chatReactionsTitle)
                .font(Theme.Typography.Heading.section)
                .foregroundStyle(Theme.textPrimary)
            if let names {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(names) { entry in
                            HStack(spacing: 12) {
                                Text(entry.emoji).font(.system(size: 22))
                                Text(entry.name ?? L10n.deletedAccount)
                                    .font(Theme.Typography.Copy.lead)
                                    .foregroundStyle(Theme.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .frame(height: 44)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            } else if failed {
                Text(L10n.chatReactionsFailed)
                    .font(Theme.Typography.Copy.body)
                    .foregroundStyle(Theme.mutedText)
            } else {
                ProgressView().tint(.white).frame(maxWidth: .infinity)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Spacing.page)
        .padding(.top, Theme.Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .task {
            do { names = try await chat.reactionNames(for: message) } catch { failed = true }
        }
    }
}
