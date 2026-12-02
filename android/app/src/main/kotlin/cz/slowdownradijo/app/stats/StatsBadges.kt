package cz.slowdownradijo.app.stats

import cz.slowdownradijo.app.data.ScheduleDay
import java.time.LocalDate

/**
 * The badges on Statistiky (1.5, Figma "Statistiky 1.5" K1), as `ShowBadges.swift`: what
 * kind of listener you are rather than how you rank. Earned ones in colour; at most one not
 * earned yet, "na dosah", with a hint. Data only: the UI words them.
 */
object StatsBadges {
    enum class Kind { FOUNDER, HOURS, FAVOURITE, MORNING, NIGHT, STREAK }

    data class Badge(
        val id: String,
        val kind: Kind,
        val emoji: String,
        val earned: Boolean,
        /** Hours or days in the title ("100 hodin s námi", "7 dní v řadě"). */
        val number: Int = 0,
        /** The time behind it, for the story. */
        val seconds: Int = 0,
        val showName: String? = null,
        val firstDay: LocalDate? = null,
    )

    sealed interface Hint {
        data object StreakTomorrow : Hint
        data class Streak(val left: Int) : Hint
        data class Hours(val hours: Int, val restSeconds: Int) : Hint
    }

    data class Result(val badges: List<Badge>, val hint: Hint?)

    /** The rotation between the shows: no one's favourite show. */
    const val ROTATION_SHOW_ID = "the-best-of-slow-down"
    const val MORNING_SHOW_ID = "morning-coffee-s-dj-pufaz"
    /** The station went on air on 7 Oct 2024; listening in its first month. */
    val FOUNDER_UNTIL: LocalDate = LocalDate.of(2024, 11, 6)
    val HOUR_STEPS = listOf(10, 50, 100, 250, 500, 1000)

    /** Shows on air in the evening and at night (a slot from 21:00 to 5:00), the rotation left out. */
    fun nightShowIds(days: List<ScheduleDay>): Set<String> = days.flatMap { it.shows }
        .filter { it.id != ROTATION_SHOW_ID }
        .filter { (it.start.take(2).toIntOrNull() ?: 12).let { hour -> hour >= 21 || hour < 5 } }
        .map { it.id }.toSet()

    fun compute(summary: StatsSummary, days: List<ScheduleDay>): Result {
        val badges = mutableListOf<Badge>()
        summary.firstDay?.takeIf { !it.isAfter(FOUNDER_UNTIL) }?.let {
            badges += Badge("founder", Kind.FOUNDER, "📻", earned = true, firstDay = it)
        }
        val hours = summary.totalSeconds / 3600
        HOUR_STEPS.lastOrNull { it <= hours }?.let {
            badges += Badge("hours", Kind.HOURS, "💜", earned = true, number = it, seconds = summary.totalSeconds)
        }
        // Morning Coffee already has its own badge ("Ranní ptáče"), so then "Srdcovka" goes to
        // the next show rather than repeating it.
        val morning = summary.shows.firstOrNull { it.id == MORNING_SHOW_ID }?.seconds ?: 0
        val morningEarned = morning >= 5 * 3600
        summary.shows.firstOrNull { it.id != ROTATION_SHOW_ID && !(morningEarned && it.id == MORNING_SHOW_ID) }
            ?.takeIf { it.seconds >= 10 * 3600 && it.name != null }?.let {
                badges += Badge("favourite", Kind.FAVOURITE, "🎧", earned = true, seconds = it.seconds, showName = it.name)
            }
        if (morningEarned) badges += Badge("morning", Kind.MORNING, "☕", earned = true, seconds = morning)
        val nightIds = nightShowIds(days)
        val night = summary.shows.filter { it.id in nightIds }.sumOf { it.seconds }
        if (night >= 3 * 3600) badges += Badge("night", Kind.NIGHT, "🌙", earned = true, seconds = night)
        val streak = summary.streakDays
        if (streak >= 7) badges += Badge("streak", Kind.STREAK, "🔥", earned = true, number = if (streak >= 30) 30 else 7, seconds = streak)

        // One "almost there", gently: the run of days first, then hours.
        var hint: Hint? = null
        if (streak in 4..6) {
            badges += Badge("streak", Kind.STREAK, "🔥", earned = false, number = 7)
            hint = if (streak == 6) Hint.StreakTomorrow else Hint.Streak(7 - streak)
        } else {
            val next = HOUR_STEPS.firstOrNull { it > hours }
            if (next != null && summary.totalSeconds.toLong() * 10 >= next.toLong() * 3600 * 8) {
                badges += Badge("hours-next", Kind.HOURS, "💜", earned = false, number = next)
                hint = Hint.Hours(next, next * 3600 - summary.totalSeconds)
            }
        }
        return Result(badges, hint)
    }
}
