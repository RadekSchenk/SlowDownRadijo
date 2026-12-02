package cz.slowdownradijo.app.stats

import cz.slowdownradijo.app.data.ScheduleDay
import java.time.LocalDate

/**
 * The badges on Statistiky (1.5), as `ShowBadges.swift`: what kind of listener you are rather
 * than how you rank. All of them are shown, earned ones in colour; each says what it's for, and
 * a badge once earned stays. Data only: the UI words them.
 *
 * - Hours with the radio, in levels: 1, 10, 25, 50, 100, 250, 500.
 * - Days in a row, the longest run ever, in levels: 3, 7, 14, 30.
 * - Srdcovka, Ranní ptáče, Noční sova: 5 hours with one show, with Morning Coffee, with the
 *   evening and night shows.
 * - U toho od začátku: listening since the app's first month; shown only to those who have it.
 */
object StatsBadges {
    enum class Kind { FOUNDER, HOURS, STREAK, FAVOURITE, MORNING, NIGHT }

    data class Badge(
        val kind: Kind,
        val emoji: String,
        val earned: Boolean,
        /** The level in the title: hours or days ("50 hodin s námi", "7 dní v řadě"). */
        val number: Int = 0,
        /** The next level, null at the top one (hours and days only). */
        val next: Int? = null,
        /** The time behind it (or towards it, when not earned yet). */
        val seconds: Int = 0,
        val showName: String? = null,
        val firstDay: LocalDate? = null,
        /** Days in a row: the best run and the one going on. */
        val best: Int = 0,
        val current: Int = 0,
    ) {
        val id: String get() = kind.name.lowercase()
    }

    sealed interface Hint {
        data class StreakTomorrow(val days: Int) : Hint
        data class Streak(val left: Int, val days: Int) : Hint
        data class Hours(val hours: Int, val restSeconds: Int) : Hint
        data class Show(val kind: Kind, val restSeconds: Int) : Hint
    }

    data class Result(val badges: List<Badge>, val hint: Hint?) {
        val earnedCount: Int get() = badges.count { it.earned }
    }

    /** The rotation between the shows: no one's favourite show. */
    const val ROTATION_SHOW_ID = "the-best-of-slow-down"
    const val MORNING_SHOW_ID = "morning-coffee-s-dj-pufaz"
    /** Listening stats began on 6 Oct 2026; their first month. */
    val FOUNDER_UNTIL: LocalDate = LocalDate.of(2026, 11, 5)
    val HOUR_LEVELS = listOf(1, 10, 25, 50, 100, 250, 500)
    val STREAK_LEVELS = listOf(3, 7, 14, 30)
    /** Srdcovka, Ranní ptáče and Noční sova. */
    const val SHOW_GOAL_SECONDS = 5 * 3600

    /** Shows on air in the evening and at night (a slot from 21:00 to 5:00), the rotation left out. */
    fun nightShowIds(days: List<ScheduleDay>): Set<String> = days.flatMap { it.shows }
        .filter { it.id != ROTATION_SHOW_ID }
        .filter { (it.start.take(2).toIntOrNull() ?: 12).let { hour -> hour >= 21 || hour < 5 } }
        .map { it.id }.toSet()

    fun compute(summary: StatsSummary, days: List<ScheduleDay>): Result {
        val badges = mutableListOf<Badge>()
        val total = summary.totalSeconds
        summary.firstDay?.takeIf { !it.isAfter(FOUNDER_UNTIL) }?.let {
            badges += Badge(Kind.FOUNDER, "📻", earned = true, firstDay = it)
        }

        // Hours, in levels.
        val nextHours = HOUR_LEVELS.firstOrNull { it.toLong() * 3600 > total }
        val hoursLevel = HOUR_LEVELS.lastOrNull { it.toLong() * 3600 <= total }
        badges += Badge(Kind.HOURS, "💜", earned = hoursLevel != null, number = hoursLevel ?: HOUR_LEVELS[0], next = nextHours, seconds = total)

        // Days in a row: the best run ever, so it stays.
        val current = summary.streakDays
        val best = maxOf(summary.bestStreak, current)
        val nextStreak = STREAK_LEVELS.firstOrNull { it > best }
        val streakLevel = STREAK_LEVELS.lastOrNull { it <= best }
        badges += Badge(Kind.STREAK, "🔥", earned = streakLevel != null, number = streakLevel ?: STREAK_LEVELS[0], next = nextStreak, best = best, current = current)

        // Morning Coffee has its own badge, so then "Srdcovka" goes to the next show rather than
        // repeating it.
        val morning = summary.shows.firstOrNull { it.id == MORNING_SHOW_ID }?.seconds ?: 0
        val morningEarned = morning >= SHOW_GOAL_SECONDS
        val top = summary.shows.firstOrNull { it.id != ROTATION_SHOW_ID && !(morningEarned && it.id == MORNING_SHOW_ID) && it.name != null }
        val favouriteEarned = top != null && top.seconds >= SHOW_GOAL_SECONDS
        badges += Badge(Kind.FAVOURITE, "🎧", earned = favouriteEarned, seconds = top?.seconds ?: 0, showName = top?.name)

        badges += Badge(Kind.MORNING, "☕", earned = morningEarned, seconds = morning)

        val nightIds = nightShowIds(days)
        val night = summary.shows.filter { it.id in nightIds }.sumOf { it.seconds }
        val nightEarned = night >= SHOW_GOAL_SECONDS
        badges += Badge(Kind.NIGHT, "🌙", earned = nightEarned, seconds = night)

        // One "almost there": the run of days, then hours, then the shows.
        val hint: Hint? = when {
            nextStreak != null && current > 0 && current == best && nextStreak - current <= 3 ->
                if (nextStreak - current == 1) Hint.StreakTomorrow(nextStreak) else Hint.Streak(nextStreak - current, nextStreak)
            nextHours != null && total.toLong() * 10 >= nextHours.toLong() * 3600 * 8 ->
                Hint.Hours(nextHours, nextHours * 3600 - total)
            else -> listOf(
                Kind.FAVOURITE to (if (!favouriteEarned) top?.seconds ?: 0 else 0),
                Kind.MORNING to (if (!morningEarned) morning else 0),
                Kind.NIGHT to (if (!nightEarned) night else 0),
            ).filter { it.second >= SHOW_GOAL_SECONDS * 8 / 10 }
                .maxByOrNull { it.second }
                ?.let { Hint.Show(it.first, SHOW_GOAL_SECONDS - it.second) }
        }
        return Result(badges, hint)
    }
}
