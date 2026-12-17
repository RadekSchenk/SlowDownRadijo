package cz.slowdownradijo.app.hof

import cz.slowdownradijo.app.chat.ChatMessage
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId

// Síň slávy (1.7): docs/hall-of-fame.md, backend/supabase/sql/037_hall_of_fame.sql.
// As `HallOfFameModels.swift`.

/** The four titles. Listening values are seconds, chat values are messages. */
enum class HofKind(val id: String) {
    LISTENER_MONTH("listener_month"),
    CHAT_MONTH("chat_month"),
    LISTENER_YEAR("listener_year"),
    CHAT_YEAR("chat_year");

    val isYear: Boolean get() = this == LISTENER_YEAR || this == CHAT_YEAR
    val isListening: Boolean get() = this == LISTENER_MONTH || this == LISTENER_YEAR

    companion object {
        fun of(id: String?): HofKind? = entries.firstOrNull { it.id == id }

        /** The order badges win in: a year's beats a month's, listening (gold) beats chat (red). */
        val precedence = listOf(LISTENER_YEAR, CHAT_YEAR, LISTENER_MONTH, CHAT_MONTH)
    }
}

/** A date from the backend ("2026-11-01"); a timestamp's date part is enough. */
internal fun parseDay(text: String): LocalDate = runCatching { LocalDate.parse(text.take(10)) }.getOrDefault(LocalDate.EPOCH)

/**
 * One place in one period (`hof_award_json`): `name` and `userId` are null when the
 * winner hid themselves since. In `get_my_hall_of_fame` there is no name or user id.
 */
@Serializable
data class HofAward(
    val kind: String,
    val period: String,
    val place: Int = 1,
    @SerialName("user_id") val userId: String? = null,
    val name: String? = null,
    val value: Long = 0,
) {
    val type: HofKind? get() = HofKind.of(kind)
    val day: LocalDate get() = parseDay(period)
    /** "listener_month:2026-11-01": what the congratulation sheet remembers. */
    val key: String get() = "$kind:${period.take(10)}"
}

/** A closed period with its announcement in the chat. */
@Serializable
data class HofAnnounced(
    val period: String,
    @SerialName("with_year") val withYear: Boolean = false,
    @SerialName("announced_at") val announcedAtText: String,
) {
    val day: LocalDate get() = parseDay(period)
    val announcedAt: Instant get() = ChatMessage.parse(announcedAtText) ?: Instant.EPOCH
}

/** `get_hall_of_fame()`: every award and every announcement, newest first. */
@Serializable
data class HallOfFame(
    val awards: List<HofAward> = emptyList(),
    val announced: List<HofAnnounced> = emptyList(),
) {
    val isEmpty: Boolean get() = awards.isEmpty()

    /** The places of one title in one period, 1 to 3. */
    fun places(kind: HofKind, period: LocalDate): List<HofAward> =
        awards.filter { it.type == kind && it.day == period }.sortedBy { it.place }

    /** The months with awards, newest first. */
    val months: List<LocalDate>
        get() = awards.filter { it.type?.isYear == false }.map { it.day }.distinct().sortedDescending()

    /** The years with a year's award, newest first. */
    val years: List<LocalDate>
        get() = awards.filter { it.type?.isYear == true }.map { it.day }.distinct().sortedDescending()

    /** The newest month's two winners, for the preview in Statistiky; null with no awards yet. */
    fun latestMonthWinners(): Pair<HofAward?, HofAward?>? {
        val month = months.firstOrNull() ?: return null
        return places(HofKind.LISTENER_MONTH, month).firstOrNull { it.place == 1 } to
            places(HofKind.CHAT_MONTH, month).firstOrNull { it.place == 1 }
    }

    /** When [period]'s announcement came out, for the "NOVĚ" tag (7 days). */
    fun announcedAt(period: LocalDate): Instant? = announced.firstOrNull { it.day == period }?.announcedAt
}

/** One card in the chat: the period, with the year on 1 January, and its winners (1st places). */
@Serializable
data class HofAnnouncement(
    val period: String,
    @SerialName("with_year") val withYear: Boolean = false,
    @SerialName("announced_at") val announcedAtText: String,
    val winners: List<HofAward> = emptyList(),
) {
    val day: LocalDate get() = parseDay(period)
    val announcedAt: Instant get() = ChatMessage.parse(announcedAtText) ?: Instant.EPOCH
    /** The chat's row key; also how the home screen asks the chat to open on it. */
    val key: String get() = "hof-${period.take(10)}-$withYear"

    fun winner(kind: HofKind): HofAward? = winners.firstOrNull { it.type == kind }
    /** The month's two titles, listening first. */
    val monthWinners: List<HofAward> get() = listOfNotNull(winner(HofKind.LISTENER_MONTH), winner(HofKind.CHAT_MONTH))
    val yearWinners: List<HofAward> get() = listOfNotNull(winner(HofKind.LISTENER_YEAR), winner(HofKind.CHAT_YEAR))
}

/** A title held now (`hof_current_badges`): the badge next to the name in the chat. */
@Serializable
data class HofBadge(
    @SerialName("user_id") val userId: String,
    val kind: String,
    val period: String,
    val value: Long = 0,
) {
    val type: HofKind? get() = HofKind.of(kind)
    val day: LocalDate get() = parseDay(period)
}

/** The sheet after tapping a badge in the chat (`hof_user_card`): 1st places only. */
@Serializable
data class HofUserCard(
    @SerialName("user_id") val userId: String,
    val name: String? = null,
    val wins: List<HofAward> = emptyList(),
)

/** The listener's place in a running period (`hof_race_json`); `leader`/`ahead` null when nobody is above. */
@Serializable
data class HofRace(
    val value: Long = 0,
    val rank: Int = 1,
    val leader: Long? = null,
    val ahead: Long? = null,
)

/** `get_my_hall_of_fame()`. */
@Serializable
data class MyHallOfFame(
    val hidden: Boolean = false,
    val eligible: Boolean = false,
    val awards: List<HofAward> = emptyList(),
    val race: Races? = null,
) {
    @Serializable
    data class Races(
        val month: String? = null,
        val year: String? = null,
        @SerialName("listening_month") val listeningMonth: HofRace? = null,
        @SerialName("listening_year") val listeningYear: HofRace? = null,
        @SerialName("chat_month") val chatMonth: HofRace? = null,
        @SerialName("chat_year") val chatYear: HofRace? = null,
    ) {
        fun of(kind: HofKind): HofRace? = when (kind) {
            HofKind.LISTENER_MONTH -> listeningMonth
            HofKind.CHAT_MONTH -> chatMonth
            HofKind.LISTENER_YEAR -> listeningYear
            HofKind.CHAT_YEAR -> chatYear
        }
    }

    /** 1st places (wins) of one title, newest first. */
    fun wins(kind: HofKind): List<HofAward> = awards.filter { it.type == kind && it.place == 1 }.sortedByDescending { it.day }
}

/** The rules the apps apply to the backend's numbers, as `HallOfFameLogic` on iOS. */
object HofLogic {
    val PRAGUE: ZoneId = ZoneId.of("Europe/Prague")

    /** A place to reach and how much is missing. */
    data class Gap(val place: Int, val missing: Long)

    /**
     * Where the race JSON knows the leader (Síň slávy, badge detail): within 10 % of the
     * leader's value, the gap to 1st place; otherwise to the next place up. None in 1st place.
     */
    fun gap(race: HofRace): Gap? {
        if (race.rank <= 1) return null
        val leader = race.leader
        if (leader != null && leader > race.value && (leader - race.value) * 10 <= leader) {
            return Gap(1, leader - race.value)
        }
        return nextPlace(race.rank, race.value, race.ahead)
    }

    /** The leaderboard in Statistiky doesn't know the leader: the next place up only. */
    fun nextPlace(rank: Int, mine: Long, ahead: Long?): Gap? {
        if (rank <= 1 || ahead == null || ahead <= mine) return null
        return Gap(rank - 1, ahead - mine)
    }

    /** The one badge per listener in the chat: a year's over a month's, listening over chat. */
    fun badges(all: List<HofBadge>): Map<String, HofBadge> =
        all.filter { it.type != null }
            .groupBy { it.userId }
            .mapValues { (_, held) -> held.minBy { HofKind.precedence.indexOf(it.type) } }

    /** When [award] was announced: 7:00 Prague on the 1st of the next month (or of the next year). */
    fun announcedAt(kind: HofKind, period: LocalDate): Instant {
        val next = if (kind.isYear) period.withDayOfYear(1).plusYears(1) else period.withDayOfMonth(1).plusMonths(1)
        return next.atTime(LocalTime.of(7, 0)).atZone(PRAGUE).toInstant()
    }

    /** How long after the announcement the congratulation sheet may still come. */
    val CONGRATS_WINDOW: Duration = Duration.ofDays(45)

    /**
     * The congratulation sheet: the newest 1st place announced within 45 days that this
     * phone hasn't shown yet (a year's before the same morning's month).
     */
    fun congratulation(awards: List<HofAward>, shown: Set<String>, now: Instant): HofAward? =
        awards.filter { it.place == 1 && it.type != null && it.key !in shown }
            .filter {
                val at = announcedAt(it.type!!, it.day)
                !at.isAfter(now) && Duration.between(at, now) <= CONGRATS_WINDOW
            }
            .sortedWith(compareByDescending<HofAward> { announcedAt(it.type!!, it.day) }.thenBy { HofKind.precedence.indexOf(it.type) })
            .firstOrNull()

    /** "NOVĚ" on the newest announcement, for 7 days. */
    fun isNew(announcedAt: Instant?, now: Instant): Boolean =
        announcedAt != null && !announcedAt.isAfter(now) && Duration.between(announcedAt, now) <= Duration.ofDays(7)

    /** Hours for listening ("96"), whole and rounded down; messages as they are. */
    fun hours(seconds: Long): Long = seconds / 3600
}
