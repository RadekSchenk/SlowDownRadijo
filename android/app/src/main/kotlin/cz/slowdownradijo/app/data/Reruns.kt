package cz.slowdownradijo.app.data

import android.content.Context
import cz.slowdownradijo.app.data.ScheduleStore.Companion.STATION_ZONE
import cz.slowdownradijo.app.data.ScheduleStore.Companion.weekdaySundayFirst
import kotlinx.serialization.Serializable
import java.time.Instant

/** Whether an airing is the first one of its episode or a repeat (1.8). */
enum class Airing { PREMIERE, RERUN }

/**
 * Which of the week's slots repeat which (1.8), from `reruns.json` (shared
 * with iOS, `Reruns.swift`). The web's programme doesn't say; the slots were
 * found by comparing the songs of the broadcasts (`recognized_tracks`).
 * Shows that never repeat aren't in the file and have no label.
 */
@Serializable
data class Reruns(val rules: List<Rule> = emptyList()) {
    /** [weekday]: Sunday-first 1...7, as in `schedule.json`. */
    @Serializable
    data class Slot(val weekday: Int, val start: String) {
        /** By the minute: the web writes "6:00", the file "06:00". */
        fun isSame(other: Slot): Boolean = weekday == other.weekday && ScheduleStore.minutes(start) == ScheduleStore.minutes(other.start)
    }

    @Serializable
    data class Rule(val show: String, val premiere: Slot, val reruns: List<Slot>)

    fun repeats(showId: String): Boolean = rules.any { it.show == showId }

    fun airing(showId: String, slot: Slot): Airing? = rules.filter { it.show == showId }.firstNotNullOfOrNull { rule ->
        when {
            rule.premiere.isSame(slot) -> Airing.PREMIERE
            rule.reruns.any { it.isSame(slot) } -> Airing.RERUN
            else -> null
        }
    }

    fun airing(show: Show, weekday: Int): Airing? = airing(show.id, Slot(weekday, show.start))

    fun airing(showId: String, startsAt: Instant): Airing? = airing(showId, slotOf(startsAt))

    /** When the episode repeated at [startsAt] was first on; `null` when that slot isn't a rerun. */
    fun premiere(showId: String, startsAt: Instant): Instant? {
        val slot = slotOf(startsAt)
        val rule = rules.firstOrNull { rule -> rule.show == showId && rule.reruns.any { it.isSame(slot) } } ?: return null
        return nearest(rule.premiere, startsAt, -1)
    }

    /** When the episode first on at [startsAt] is repeated. */
    fun reruns(showId: String, startsAt: Instant): List<Instant> {
        val slot = slotOf(startsAt)
        val rule = rules.firstOrNull { it.show == showId && it.premiere.isSame(slot) } ?: return emptyList()
        return rule.reruns.mapNotNull { nearest(it, startsAt, 1) }.sorted()
    }

    private fun slotOf(at: Instant): Slot = at.atZone(STATION_ZONE).let { Slot(it.weekdaySundayFirst(), "${it.hour}:${it.minute}") }

    /** The closest [slot] before (-1) or after (1) [at], within a week. */
    private fun nearest(slot: Slot, at: Instant, direction: Int): Instant? {
        val minutes = ScheduleStore.minutes(slot.start) ?: return null
        val today = at.atZone(STATION_ZONE).toLocalDate()
        return (0L..7L).firstNotNullOfOrNull { days ->
            val midnight = today.plusDays(days * direction).atStartOfDay(STATION_ZONE)
            if (midnight.weekdaySundayFirst() != slot.weekday) return@firstNotNullOfOrNull null
            midnight.toInstant().plusSeconds(minutes * 60L).takeIf { if (direction < 0) it < at else it > at }
        }
    }

    companion object {
        /** The app's rules, read at its start ([load]). */
        @Volatile var shared: Reruns = Reruns()

        fun parse(text: String): Reruns = ScheduleStore.json.decodeFromString(serializer(), text)

        fun load(context: Context) {
            shared = context.assets.open("reruns.json").bufferedReader().use { parse(it.readText()) }
        }
    }
}
