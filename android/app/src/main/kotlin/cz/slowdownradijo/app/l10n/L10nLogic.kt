package cz.slowdownradijo.app.l10n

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

    /** "1 hodina s námi" / "50 hodin s námi" (`L10n.statsBadgeHours`). */
    fun statsBadgeHours(english: Boolean, hours: Int): String = if (english) {
        if (hours == 1) "1 hour with us" else "$hours hours with us"
    } else {
        if (hours == 1) "1 hodina s námi" else "$hours hodin s námi"
    }

    /** "3 dny v řadě" / "7 dní v řadě" (`L10n.statsBadgeStreak`). */
    fun statsBadgeStreak(english: Boolean, days: Int): String =
        "$days ${slowrideDays(english, days)} " + if (english) "in a row" else "v řadě"

    /** "Nejdelší série: 9 dní v řadě. Teď: 2 dny." (`L10n.statsBadgeStreakDetail`). */
    fun statsBadgeStreakDetail(english: Boolean, best: Int, current: Int): String {
        val day = { n: Int -> "$n ${slowrideDays(english, n)}" }
        return if (english) {
            "Longest run: ${day(best)} in a row." + if (current > 0) " Now: ${day(current)}." else ""
        } else {
            "Nejdelší série: ${day(best)} v řadě." + if (current > 0) " Teď: ${day(current)}." else ""
        }
    }

    /** "Za 7 dní poslechu v řadě. Zatím nejvíc: 4 dny." (`L10n.statsBadgeStreakHow`). */
    fun statsBadgeStreakHow(english: Boolean, days: Int, best: Int): String {
        val day = { n: Int -> "$n ${slowrideDays(english, n)}" }
        return if (english) {
            "For listening ${day(days)} in a row." + if (best > 0) " Best so far: ${day(best)}." else ""
        } else {
            "Za ${day(days)} poslechu v řadě." + if (best > 0) " Zatím nejvíc: ${day(best)}." else ""
        }
    }

    /** "sobotu" / "Saturdays": the day in "Nejradši s námi trávíš …" (`L10n.statsDayAccusative`). */
    fun statsDayAccusative(english: Boolean, weekday: Int): String {
        val cs = listOf("neděli", "pondělí", "úterý", "středu", "čtvrtek", "pátek", "sobotu")
        val en = listOf("Sundays", "Mondays", "Tuesdays", "Wednesdays", "Thursdays", "Fridays", "Saturdays")
        return (if (english) en else cs).getOrNull(weekday - 1) ?: ""
    }

    /** Under an earlier song on the home screen: "před 6 min". */
    fun playedAgo(english: Boolean, minutes: Int): String {
        val m = maxOf(minutes, 1)
        val duration = remaining(english, m / 60, m % 60)
        return if (english) "$duration ago" else "před $duration"
    }

    /** A long date in the app's language, not the phone's. */
    fun formattedDate(english: Boolean, date: LocalDate): String =
        date.format(DateTimeFormatter.ofLocalizedDate(FormatStyle.LONG).withLocale(if (english) Locale.US else Locale.forLanguageTag("cs-CZ")))
}
