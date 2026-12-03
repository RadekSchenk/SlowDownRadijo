package cz.slowdownradijo.app.data

import android.content.Context
import cz.slowdownradijo.app.l10n.L10nLogic
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.time.Instant
import java.time.ZoneId

/**
 * The texts behind the show page and the host profile (1.5), from `hosts.json` (the iOS
 * app's file, copied as an asset): written for the app from slowdownradijo.cz and edited to
 * the same length and tone. Times come from the programme. As `ShowInfo.swift`.
 */
@Serializable
data class ShowInfo(val hosts: List<Host> = emptyList(), val shows: List<ShowText> = emptyList()) {
    @Serializable
    data class Localized(val cs: String, val en: String) {
        fun text(english: Boolean) = if (english) en else cs
    }

    @Serializable
    data class Link(val kind: String, val url: String) {
        val title: String get() = when (kind) {
            "instagram" -> "Instagram"
            "youtube" -> "YouTube"
            "mixcloud" -> "Mixcloud"
            "soundcloud" -> "SoundCloud"
            else -> kind
        }
    }

    @Serializable
    data class Host(
        val id: String,
        val name: String,
        /** An iOS `Host…` imageset (see [SharedImages]); null shows the initials. */
        val imageName: String? = null,
        val role: Localized,
        val bio: Localized? = null,
        val links: List<Link> = emptyList(),
    ) {
        val initials: String get() = name.replace("DJ ", "").split(' ').filter { it.isNotEmpty() }
            .take(2).joinToString("") { it.first().uppercase() }
    }

    @Serializable
    data class ShowText(val id: String, val hostIds: List<String> = emptyList(), val about: Localized? = null)

    fun host(id: String): Host? = hosts.firstOrNull { it.id == id }

    /** The show's own text; the programme's short summary when it has none. */
    fun about(show: Show, english: Boolean): String? =
        shows.firstOrNull { it.id == show.id }?.about?.text(english) ?: show.localizedSummary(english)

    fun hosts(show: Show): List<Host> = shows.firstOrNull { it.id == show.id }?.hostIds.orEmpty().mapNotNull(::host)

    /** The host's shows, once each, in the order of the week. */
    fun shows(host: Host, days: List<ScheduleDay>): List<Show> {
        val ids = shows.filter { host.id in it.hostIds }.map { it.id }.toSet()
        return ShowSlots.mondayFirst(days).flatMap { it.shows }.filter { it.id in ids }.distinctBy { it.id }
    }

    companion object {
        private val json = Json { ignoreUnknownKeys = true; explicitNulls = false }

        fun parse(text: String): ShowInfo = json.decodeFromString(serializer(), text)

        fun bundled(context: Context): ShowInfo = runCatching {
            context.assets.open("hosts.json").bufferedReader().use { parse(it.readText()) }
        }.getOrDefault(ShowInfo())
    }
}

/** When a show is on during the week: "Po–Pá 7:00–9:00", "Út, Čt 15:00–16:00". As `ShowSlots` on iOS. */
object ShowSlots {
    data class Slot(val weekdays: List<Int>, val start: String, val end: String)

    /** Monday first, as the week is read in Czech (Sunday-first weekdays, as iOS). */
    val WEEK_ORDER = listOf(2, 3, 4, 5, 6, 7, 1)

    fun mondayFirst(days: List<ScheduleDay>): List<ScheduleDay> =
        WEEK_ORDER.mapNotNull { weekday -> days.firstOrNull { it.weekday == weekday } }

    /** The same time on several days is one slot. More than four different times reads as "every day". */
    fun slots(showId: String, days: List<ScheduleDay>): List<Slot> {
        val byTime = linkedMapOf<Pair<String, String>, MutableList<Int>>()
        for (day in mondayFirst(days)) for (show in day.shows) if (show.id == showId) {
            val list = byTime.getOrPut(show.start to show.end) { mutableListOf() }
            if (day.weekday !in list) list += day.weekday
        }
        return byTime.map { (time, weekdays) -> Slot(weekdays, time.first, time.second) }
    }

    /** "Po–Pá", "Út, Čt", "So". */
    fun daysLabel(weekdays: List<Int>, english: Boolean): String {
        val positions = weekdays.mapNotNull { WEEK_ORDER.indexOf(it).takeIf { i -> i >= 0 } }.sorted()
        val parts = mutableListOf<String>()
        var index = 0
        while (index < positions.size) {
            var end = index
            while (end + 1 < positions.size && positions[end + 1] == positions[end] + 1) end++
            val first = L10nLogic.shortDayName(english, WEEK_ORDER[positions[index]])
            val last = L10nLogic.shortDayName(english, WEEK_ORDER[positions[end]])
            when (end - index) {
                0 -> parts += first
                1 -> { parts += first; parts += last }
                else -> parts += "$first–$last"
            }
            index = end + 1
        }
        return parts.joinToString(", ")
    }

    fun trim(time: String) = if (time.length == 5 && time.startsWith("0")) time.drop(1) else time

    fun timeLabel(slot: Slot) = "${trim(slot.start)}–${trim(slot.end)}"

    /**
     * When it's next on: "dnes 20:00", "zítra 7:00", "St 7:00"; null when it isn't on in
     * the coming week. [today] and [tomorrow] are the words in the app's language.
     */
    fun nextAiring(showId: String, days: List<ScheduleDay>, now: Instant, today: String, tomorrow: String, english: Boolean, zone: ZoneId = ScheduleStore.STATION_ZONE): String? {
        val nowZoned = now.atZone(zone)
        val date0 = nowZoned.toLocalDate()
        for (offset in 0L..7L) {
            val date = date0.plusDays(offset)
            val weekday = date.dayOfWeek.value % 7 + 1
            val day = days.firstOrNull { it.weekday == weekday } ?: continue
            for (show in day.shows) {
                if (show.id != showId) continue
                val start = ScheduleStore.minutes(show.start) ?: continue
                val startAt = date.atStartOfDay(zone).plusMinutes(start.toLong()).toInstant()
                if (!startAt.isAfter(now)) continue
                val dayText = when (offset) {
                    0L -> today
                    1L -> tomorrow
                    else -> L10nLogic.shortDayName(english, weekday)
                }
                return "$dayText ${trim(show.start)}"
            }
        }
        return null
    }
}
