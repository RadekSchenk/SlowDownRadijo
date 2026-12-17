package cz.slowdownradijo.app.chat

import cz.slowdownradijo.app.account.AccountService
import cz.slowdownradijo.app.data.ScheduleStore.Companion.STATION_ZONE
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import java.util.UUID

/** One row of `chat_messages` (`backend/supabase/sql/020_chat.sql`). As `ChatModels.swift`. */
@Serializable
data class ChatMessage(
    val id: Long,
    /** Null once the author deleted their account. */
    @SerialName("user_id") val userId: String? = null,
    /** The author's current name; null for a deleted account. */
    @SerialName("author_name") val authorName: String? = null,
    @SerialName("author_role") val role: String = "listener",
    /** Null once a moderator deleted the message. */
    val body: String? = null,
    @SerialName("show_id") val showId: String? = null,
    @SerialName("show_title") val showTitle: String? = null,
    @SerialName("created_at") val createdAtText: String,
    @SerialName("deleted_at") val deletedAtText: String? = null,
    @SerialName("pinned_at") val pinnedAtText: String? = null,
    /** The message this one answers (1.4, `030_chat_replies.sql`), with its quote. */
    @SerialName("reply_to_id") val replyToId: Long? = null,
    @SerialName("reply_to_user_id") val replyToUserId: String? = null,
    @SerialName("reply_to_author") val replyToAuthor: String? = null,
    @SerialName("reply_to_role") val replyToRole: String? = null,
    @SerialName("reply_to_body") val replyToBody: String? = null,
    /** When the author last changed the text (1.7, `036_chat_edits.sql`): "upraveno" next to the time. */
    @SerialName("edited_at") val editedAtText: String? = null,
) {
    val createdAt: Instant get() = parse(createdAtText) ?: Instant.EPOCH
    val pinnedAt: Instant? get() = pinnedAtText?.let(::parse)
    val isDeleted: Boolean get() = deletedAtText != null || body == null
    val isReply: Boolean get() = replyToId != null
    val isEdited: Boolean get() = editedAtText != null && !isDeleted

    /** The viewer wrote it, it's still there and it's under 15 minutes old (the server checks the same). */
    fun canEdit(viewer: String?, now: Instant = Instant.now()): Boolean =
        viewer != null && userId == viewer && !isDeleted && now.epochSecond - createdAt.epochSecond < EDIT_WINDOW_SECONDS

    /** The message it answers, as the reply carries it; null for an ordinary message. */
    val replyTo: ChatQuote?
        get() = replyToId?.let { ChatQuote(it, replyToUserId, replyToAuthor, replyToRole ?: "listener", replyToBody) }

    /** The same message answering `quote` (or nothing). */
    fun withQuote(quote: ChatQuote?): ChatMessage = copy(
        replyToId = quote?.id, replyToUserId = quote?.userId, replyToAuthor = quote?.authorName,
        replyToRole = quote?.role, replyToBody = quote?.body,
    )

    /** The message is a single emoji ("🔥"): those merge into "🔥 ×4". A reply stays on its own. */
    val singleEmoji: String?
        get() {
            val text = body?.trim() ?: return null
            if (isDeleted || isReply || text.isEmpty()) return null
            val graphemes = java.text.BreakIterator.getCharacterInstance().run {
                setText(text)
                var count = 0
                while (next() != java.text.BreakIterator.DONE) count++
                count
            }
            return if (graphemes == 1 && isEmoji(text)) text else null
        }

    companion object {
        /** How long after sending the author can still change a message (as `editWindow` on iOS). */
        const val EDIT_WINDOW_SECONDS = 15 * 60L

        fun parse(text: String): Instant? = AccountService.parseIso(text.replace(' ', 'T'))
            ?: AccountService.parseIso(text)

        private fun isEmoji(text: String): Boolean {
            val first = text.codePointAt(0)
            return Character.isSupplementaryCodePoint(first) || first in 0x2600..0x27BF ||
                text.contains('️')
        }
    }
}

/**
 * The message a reply answers, as the reply carries it (as `ChatQuote` in
 * ChatModels.swift). No body = "Původní zpráva už tu není".
 */
data class ChatQuote(
    val id: Long,
    val userId: String?,
    val authorName: String?,
    val role: String,
    val body: String?,
) {
    /** What the quote line shows (Figma "Chat/Citace"). */
    sealed interface Display {
        /** "karolina.pivnivila · Výsadba nové chmelnice…" */
        data class Message(val name: String?, val role: String, val body: String) : Display
        /** "Ty · Tenhle groove jede 🔥": a reply to the viewer. */
        data class Mine(val body: String) : Display
        /** "Původní zpráva už tu není" */
        data object Unavailable : Display
    }

    /** `name` is null for a deleted account ("Smazaný účet"). */
    fun display(viewer: String?, hidden: Set<String> = emptySet()): Display {
        val text = body?.trim()?.lines()?.joinToString(" ")?.takeIf { it.isNotBlank() } ?: return Display.Unavailable
        if (userId != null && userId in hidden) return Display.Unavailable
        if (userId != null && userId == viewer) return Display.Mine(text)
        return Display.Message(authorName, role, text)
    }

    /** The reply answers the viewer's own message. */
    fun isTo(viewer: String?): Boolean = viewer != null && userId == viewer && body != null

    companion object {
        fun of(message: ChatMessage) = ChatQuote(message.id, message.userId, message.authorName, message.role, message.body)
    }
}

/** A message the listener sent that the server hasn't confirmed yet (Figma K). */
data class OutgoingChatMessage(
    val id: String = UUID.randomUUID().toString(),
    val body: String,
    val createdAt: Instant,
    val failed: Boolean = false,
    /** The message it answers, if any. */
    val replyTo: ChatQuote? = null,
)

/** The listener's role, from `chat_me`, for their own unsent messages. */
enum class ChatRole { LISTENER, SUPPORTER, DJ, ADMIN;
    companion object {
        fun of(text: String?): ChatRole = when (text) {
            "supporter" -> SUPPORTER
            "dj" -> DJ
            "admin" -> ADMIN
            else -> LISTENER
        }
    }
}

/**
 * What the chat stream draws, as `ChatTimeline` in ChatModels.swift: a divider only
 * before the first message of a day or a show ("Dnes · 07:00 Morning Coffee", then
 * "22:00 Noční linka"), the same emoji in a row within 60 s merged ("🔥 ×4"), and
 * hidden listeners left out.
 */
object ChatTimeline {
    sealed interface Row {
        val key: String
        data class Divider(val id: String, val text: String) : Row { override val key get() = "d-$id" }
        data class Message(val message: ChatMessage) : Row { override val key get() = "m-${message.id}" }
        /** [time]: when the last of the run was sent. */
        data class Emoji(val id: String, val emoji: String, val count: Int, val names: List<String>, val time: Instant) : Row { override val key get() = "e-$id" }
        data class Outgoing(val message: OutgoingChatMessage) : Row { override val key get() = "o-${message.id}" }
        /** Síň slávy (1.7): the winners' card, not a message, merged in by when it was announced. */
        data class Announcement(val announcement: cz.slowdownradijo.app.hof.HofAnnouncement) : Row { override val key get() = announcement.key }
    }

    /** Names the show in a divider: its start ("07:00") and title. */
    data class ShowLabel(val start: String?, val title: String)

    /** The words the rows need, so the logic stays free of Android resources. */
    data class Words(
        val today: String,
        val yesterday: String,
        val noShow: String,
        val deletedAccount: String,
        val english: Boolean,
        /** "upraveno", after the time in a message's menu (1.7). */
        val edited: String = "upraveno",
    )

    const val EMOJI_MERGE_SECONDS = 60L

    fun rows(
        messages: List<ChatMessage>,
        words: Words,
        outgoing: List<OutgoingChatMessage> = emptyList(),
        outgoingShow: Pair<String?, String?> = null to null,
        hidden: Set<String> = emptySet(),
        now: Instant = Instant.now(),
        zone: ZoneId = STATION_ZONE,
        /** Síň slávy cards (1.7), oldest first. */
        announcements: List<cz.slowdownradijo.app.hof.HofAnnouncement> = emptyList(),
        showLabel: (showId: String?, title: String?, at: Instant) -> ShowLabel?,
    ): List<Row> {
        val rows = mutableListOf<Row>()
        var lastDay: LocalDate? = null
        var lastShow: String? = null
        var started = false

        data class Group(val first: ChatMessage, var last: ChatMessage, val emoji: String, var count: Int, val names: MutableList<String>)
        var group: Group? = null

        fun flush() {
            val g = group ?: return
            rows += if (g.count == 1) Row.Message(g.first) else Row.Emoji(g.first.id.toString(), g.emoji, g.count, g.names.toList(), g.last.createdAt)
            group = null
        }

        fun divide(at: Instant, showId: String?, title: String?, id: String) {
            val day = at.atZone(zone).toLocalDate()
            val show = showId.orEmpty()
            if (started && lastDay == day && lastShow == show) return
            flush()
            val dayChanged = !started || lastDay != day
            started = true
            lastDay = day
            lastShow = show
            val parts = mutableListOf<String>()
            if (dayChanged) parts += dividerDayLabel(day, now, zone, words)
            val label = showLabel(showId, title, at)
            if (label != null) parts += listOfNotNull(label.start, label.title).joinToString(" ")
            else if (showId == null) parts += words.noShow
            if (parts.isNotEmpty()) rows += Row.Divider(id, parts.joinToString(" · "))
        }

        val cards = ArrayDeque(announcements.sortedBy { it.announcedAt })

        /**
         * A card goes before the first message after it, under that message's divider when
         * it's the same day ("Dnes · 07:00 Morning Coffee", then the card); otherwise under
         * a day of its own.
         */
        fun announce(before: ChatMessage?) {
            while (cards.isNotEmpty() && (before == null || !cards.first().announcedAt.isAfter(before.createdAt))) {
                val card = cards.removeFirst()
                val day = card.announcedAt.atZone(zone).toLocalDate()
                if (before != null && before.createdAt.atZone(zone).toLocalDate() == day) {
                    divide(before.createdAt, before.showId, before.showTitle, before.id.toString())
                } else if (!started || lastDay != day) {
                    flush()
                    started = true
                    lastDay = day
                    lastShow = "\u0000"
                    rows += Row.Divider(card.key, dividerDayLabel(day, now, zone, words))
                }
                flush()
                rows += Row.Announcement(card)
            }
        }

        for (message in messages) {
            if (message.userId != null && message.userId in hidden) continue
            announce(message)
            divide(message.createdAt, message.showId, message.showTitle, message.id.toString())
            val emoji = message.singleEmoji
            if (emoji != null) {
                val g = group
                if (g != null && g.emoji == emoji &&
                    message.createdAt.epochSecond - g.last.createdAt.epochSecond <= EMOJI_MERGE_SECONDS
                ) {
                    g.last = message
                    g.count += 1
                    val name = message.authorName ?: words.deletedAccount
                    if (name !in g.names) g.names += name
                    continue
                }
                flush()
                group = Group(message, message, emoji, 1, mutableListOf(message.authorName ?: words.deletedAccount))
                continue
            }
            flush()
            rows += Row.Message(message)
        }
        flush()
        announce(null)

        for (message in outgoing) {
            divide(message.createdAt, outgoingShow.first, outgoingShow.second, message.id)
            rows += Row.Outgoing(message)
        }
        return rows
    }

    /** A line of the home page ticker: a message, or the last of a run of the same emoji ("🔥 ×4"). */
    data class HomeLine(val message: ChatMessage, val count: Int = 1) {
        val id: Long get() = message.id
    }

    /** The home page's lines: the same emoji in a row (within 60 s) is one line. */
    fun homeLines(messages: List<ChatMessage>): List<HomeLine> {
        val out = mutableListOf<HomeLine>()
        for (m in messages) {
            val last = out.lastOrNull()
            val emoji = m.singleEmoji
            if (emoji != null && last != null && last.message.singleEmoji == emoji &&
                m.createdAt.epochSecond - last.message.createdAt.epochSecond <= EMOJI_MERGE_SECONDS
            ) {
                out[out.lastIndex] = HomeLine(m, last.count + 1)
            } else {
                out += HomeLine(m)
            }
        }
        return out
    }

    /** "Dnes", "Včera", "Po 10. 11." */
    fun dayLabel(day: LocalDate, now: Instant, zone: ZoneId, words: Words): String {
        val today = now.atZone(zone).toLocalDate()
        return when (day) {
            today -> words.today
            today.minusDays(1) -> words.yesterday
            else -> {
                val text = if (words.english) {
                    DateTimeFormatter.ofPattern("EEE d MMM", Locale.UK).format(day)
                } else {
                    DateTimeFormatter.ofPattern("EEE d. M.", Locale.forLanguageTag("cs")).format(day)
                }
                text.replaceFirstChar { it.uppercase() }
            }
        }
    }

    /**
     * A day divider (1.5): today and yesterday carry their date too ("Dnes, 2. 12.",
     * "Včera, 1. 12."); older days are "Po 30. 11." already. As `dividerDayLabel` on iOS.
     */
    fun dividerDayLabel(day: LocalDate, now: Instant, zone: ZoneId, words: Words): String {
        val label = dayLabel(day, now, zone, words)
        val today = now.atZone(zone).toLocalDate()
        if (day != today && day != today.minusDays(1)) return label
        val date = if (words.english) DateTimeFormatter.ofPattern("d MMM", Locale.UK).format(day)
        else DateTimeFormatter.ofPattern("d. M.").format(day)
        return "$label, $date"
    }

    /** "12:45": the time next to a message's author (1.5), station time. */
    fun timeLabel(at: Instant, zone: ZoneId = STATION_ZONE): String =
        DateTimeFormatter.ofPattern("H:mm").format(at.atZone(zone))

    /** "Včera 23:41 · Noční linka": the time line in a message's menu. */
    fun timeLine(message: ChatMessage, now: Instant, zone: ZoneId, words: Words): String {
        val at = message.createdAt.atZone(zone)
        val text = dayLabel(at.toLocalDate(), now, zone, words) + " " + DateTimeFormatter.ofPattern("H:mm").format(at)
        val withShow = message.showTitle?.let { "$text · $it" } ?: text
        return if (message.isEdited) "$withShow · ${words.edited}" else withShow
    }
}
