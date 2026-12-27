package cz.slowdownradijo.app.l10n

import cz.slowdownradijo.app.data.ScheduleStore.Companion.STATION_ZONE
import cz.slowdownradijo.app.data.ScheduleStore.Companion.weekdaySundayFirst
import cz.slowdownradijo.app.data.Tracklist
import java.time.Instant
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.FormatStyle
import java.util.Locale

/**
 * The L10n.swift entries with logic in them, which
 * tools/android/l10n_to_strings.py leaves out of strings.xml. Keep these in
 * step with L10n.swift by hand; every other string comes from strings.xml.
 */
object L10nLogic {
    /** "12 dní" on the Profil dashboard: "den", "dny", "dní" (EN "day", "days"). */
    fun slowrideDays(english: Boolean, count: Int): String = if (english) {
        if (count == 1) "day" else "days"
    } else when {
        count == 1 -> "den"
        count in 2..4 -> "dny"
        else -> "dní"
    }

    /** Profil P1: "48 zpráv" — "zpráva", "zprávy", "zpráv" (EN "message", "messages"). */
    fun memberMessages(english: Boolean, count: Int): String = if (english) {
        if (count == 1) "message" else "messages"
    } else when {
        count == 1 -> "zpráva"
        count in 2..4 -> "zprávy"
        else -> "zpráv"
    }

    /** Profil P1: "3 vzkazy" — "vzkaz", "vzkazy", "vzkazů" (EN "voice message(s)"). */
    fun memberVoiceMessages(english: Boolean, count: Int): String = if (english) {
        if (count == 1) "voice message" else "voice messages"
    } else when {
        count == 1 -> "vzkaz"
        count in 2..4 -> "vzkazy"
        else -> "vzkazů"
    }

    /** "↓ 3 nové zprávy": "1 nová zpráva", "2–4 nové zprávy", "5 nových zpráv". */
    fun chatNewMessages(english: Boolean, count: Int): String = if (english) {
        if (count == 1) "1 new message" else "$count new messages"
    } else when {
        count == 1 -> "1 nová zpráva"
        count in 2..4 -> "$count nové zprávy"
        else -> "$count nových zpráv"
    }

    /** "1h 29 min" / "1h 29m" */
    fun durationShort(english: Boolean, hours: Int, minutes: Int): String = when {
        minutes == 0 -> "${hours}h"
        english -> "${hours}h ${minutes}m"
        else -> "${hours}h $minutes min"
    }

    /** Time left to the minute: "27 min", "1 h 27 min" (EN "27m", "1h 27m"). */
    fun remaining(english: Boolean, hours: Int, minutes: Int): String = if (english) {
        if (hours > 0) "${hours}h ${minutes}m" else "${minutes}m"
    } else {
        if (hours > 0) "$hours h $minutes min" else "$minutes min"
    }

    /** A countdown to the second: "9 min 56 s", "1 h 27 min 36 s" (EN "9m 56s"). */
    fun countdown(english: Boolean, hours: Int, minutes: Int, seconds: Int): String = if (english) {
        when {
            hours > 0 -> "${hours}h ${minutes}m ${seconds}s"
            minutes > 0 -> "${minutes}m ${seconds}s"
            else -> "${seconds}s"
        }
    } else {
        when {
            hours > 0 -> "$hours h $minutes min $seconds s"
            minutes > 0 -> "$minutes min $seconds s"
            else -> "$seconds s"
        }
    }

    /** Toast after turning a show's reminder on. */
    fun reminderOnToast(english: Boolean, show: String, next: String?): String = if (english) {
        val base = "We'll let you know when $show starts."
        if (next != null) "$base Next: $next." else base
    } else {
        val base = "Dáme ti vědět, až začne $show."
        if (next != null) "$base Nejbližší: $next." else base
    }

    /** Subtitle of the Settings row. */
    fun showRemindersSummary(english: Boolean, count: Int): String = if (english) {
        when (count) {
            0 -> "Off"
            1 -> "On for 1 show"
            else -> "On for $count shows"
        }
    } else {
        when (count) {
            0 -> "Vypnuto"
            1 -> "Zapnuto u 1 pořadu"
            else -> "Zapnuto u $count pořadů"
        }
    }

    /** Two-letter weekday, Sunday-first 1...7. */
    fun shortDayName(english: Boolean, weekday: Int): String {
        val cs = listOf("Ne", "Po", "Út", "St", "Čt", "Pá", "So")
        val en = listOf("Su", "Mo", "Tu", "We", "Th", "Fr", "Sa")
        return (if (english) en else cs).getOrNull(weekday - 1) ?: "?"
    }

    /** Under an earlier song on the home screen: "před 6 min". */
    fun playedAgo(english: Boolean, minutes: Int): String {
        val m = maxOf(minutes, 1)
        val duration = remaining(english, m / 60, m % 60)
        return if (english) "$duration ago" else "před $duration"
    }

    /**
     * Síň slávy (1.7): a month by number (1–12), lower case. Czech in the
     * genitive ("listopadu") for "Vítězové listopadu", else the nominative
     * ("listopad"); English has one form. As `hofMonth` in L10n.swift.
     */
    fun hofMonth(english: Boolean, month: Int, genitive: Boolean): String {
        val cs = if (genitive) {
            listOf("ledna", "února", "března", "dubna", "května", "června", "července", "srpna", "září", "října", "listopadu", "prosince")
        } else {
            listOf("leden", "únor", "březen", "duben", "květen", "červen", "červenec", "srpen", "září", "říjen", "listopad", "prosinec")
        }
        val en = listOf("January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December")
        val index = month.coerceIn(1, 12) - 1
        return if (english) en[index] else cs[index]
    }

    /** A long date in the app's language, not the phone's. */
    fun formattedDate(english: Boolean, date: LocalDate): String =
        date.format(DateTimeFormatter.ofLocalizedDate(FormatStyle.LONG).withLocale(if (english) Locale.US else Locale.forLanguageTag("cs-CZ")))

    // Tracklist (1.8), as in L10n.swift.

    private fun czechPlural(count: Int, one: String, few: String, many: String) = when (count) {
        1 -> one
        in 2..4 -> few
        else -> many
    }

    /** "3 pořady", "5 pořadů". */
    fun showsCount(english: Boolean, count: Int): String =
        if (english) (if (count == 1) "1 show" else "$count shows") else "$count ${czechPlural(count, "pořad", "pořady", "pořadů")}"

    /** After the number of people listening now: "9 lidí v appkách". */
    fun liveListenersPeople(english: Boolean, count: Int): String =
        if (english) (if (count == 1) "person in the apps" else "people in the apps") else "${czechPlural(count, "člověk", "lidé", "lidí")} v appkách"

    /** "34 skladeb". */
    fun songsCount(english: Boolean, count: Int): String =
        if (english) (if (count == 1) "1 song" else "$count songs") else "$count ${czechPlural(count, "skladba", "skladby", "skladeb")}"

    /** Under "Právě teď": "od 9:00 · zatím 8 skladeb". */
    fun tracklistLiveSummary(english: Boolean, since: String, songs: Int): String =
        if (english) "since $since · ${songsCount(true, songs)} so far" else "od $since · zatím ${songsCount(false, songs)}"

    /** "Dnes, pondělí 21. prosince", "Včera, …", "Pondělí 14. prosince". */
    fun tracklistDay(english: Boolean, at: Instant, now: Instant): String {
        val day = stationDate(english, at, "EEEE d. MMMM", "EEEE, MMMM d")
        val days = java.time.temporal.ChronoUnit.DAYS.between(at.atZone(STATION_ZONE).toLocalDate(), now.atZone(STATION_ZONE).toLocalDate())
        return when (days) {
            0L -> if (english) "Today, $day" else "Dnes, $day"
            1L -> if (english) "Yesterday, $day" else "Včera, $day"
            else -> day.replaceFirstChar { it.uppercase() }
        }
    }

    /** "21. 12." under the day's name. */
    fun tracklistDate(english: Boolean, at: Instant): String = stationDate(english, at, "d. M.", "MMM d")

    /** After "Repríza": when the episode was first on. "ze čtvrtka 24. 12.", on the same day "z dnešních 13:00". */
    fun airingRerunFrom(english: Boolean, premiere: Instant, now: Instant): String {
        val first = premiere.atZone(STATION_ZONE)
        if (first.toLocalDate() == now.atZone(STATION_ZONE).toLocalDate()) {
            val time = Tracklist.time(premiere)
            return if (english) "from $time today" else "z dnešních $time"
        }
        val days = listOf("z pondělí", "z úterý", "ze středy", "ze čtvrtka", "z pátku", "ze soboty", "z neděle")
        val date = stationDate(english, premiere, "d. M.", "EEEE, MMM d")
        return if (english) "from $date" else "${days[first.dayOfWeek.value - 1]} $date"
    }

    /** "Pá 6:00", or only the time on the day of [day]. */
    fun airingTime(english: Boolean, at: Instant, day: Instant): String {
        val time = Tracklist.time(at)
        val date = at.atZone(STATION_ZONE)
        return if (date.toLocalDate() == day.atZone(STATION_ZONE).toLocalDate()) time else "${shortDayName(english, date.weekdaySundayFirst())} $time"
    }

    /** "Pondělí 21. 12." */
    fun tracklistShortDay(english: Boolean, at: Instant): String =
        stationDate(english, at, "EEEE d. M.", "EEEE, MMM d").replaceFirstChar { it.uppercase() }

    /** Where a saved song was heard: "Beat Brunch · 25. 12." */
    fun savedSongHeard(english: Boolean, show: String?, at: Instant?): String =
        listOfNotNull(show, at?.let { stationDate(english, it, "d. M.", "MMM d") }).joinToString(" · ")

    /** "Prosinec 2026" */
    fun tracklistMonth(english: Boolean, at: Instant): String = stationDate(english, at, "LLLL yyyy", "LLLL yyyy").replaceFirstChar { it.uppercase() }

    private fun stationDate(english: Boolean, at: Instant, cs: String, en: String): String =
        DateTimeFormatter.ofPattern(if (english) en else cs, if (english) Locale.US else Locale.forLanguageTag("cs-CZ")).format(at.atZone(STATION_ZONE))
}
