package cz.slowdownradijo.app.stats

import cz.slowdownradijo.app.data.ScheduleStore
import cz.slowdownradijo.app.l10n.L10nLogic
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.time.LocalDate

class StatsBadgesTest {
    private val days = ScheduleStore.parse(File("../../SlowDownRadijo/Resources/schedule.json").readText())
    private fun share(id: String, hours: Int, name: String = id) = StatsSummary.ShowShare(id, name, null, null, null, hours * 3600, 0.0)
    private fun ids(result: StatsBadges.Result) = result.badges.filter { it.earned }.map { it.id }

    @Test fun everyBadgeIsShownEarnedOrNot() {
        val result = StatsBadges.compute(StatsSummary(), days)
        assertEquals(listOf("hours", "streak", "favourite", "morning", "night"), result.badges.map { it.id })
        assertEquals(0, result.earnedCount)
        assertEquals(1, result.badges[0].number)
        assertEquals(3, result.badges[1].number)
    }

    @Test fun aLoyalListenerHasTheirBadges() {
        val summary = StatsSummary(
            totalSeconds = 124 * 3600,
            streakDays = 8,
            bestStreak = 12,
            firstDay = LocalDate.of(2026, 10, 20),
            shows = listOf(share("the-best-of-slow-down", 40), share("diggin-time-s-dj-magic", 12, "Diggin Time"), share("morning-coffee-s-dj-pufaz", 6), share("like-it-slow-s-dj-aphect", 1)),
        )
        val result = StatsBadges.compute(summary, days)
        assertEquals(listOf("founder", "hours", "streak", "favourite", "morning"), ids(result))
        val hours = result.badges.first { it.kind == StatsBadges.Kind.HOURS }
        assertEquals(100, hours.number)
        assertEquals(250, hours.next)
        val streak = result.badges.first { it.kind == StatsBadges.Kind.STREAK }
        assertEquals(7, streak.number)
        assertEquals(14, streak.next)
        assertEquals("Diggin Time", result.badges.first { it.kind == StatsBadges.Kind.FAVOURITE }.showName)
        assertNull(result.hint)
    }

    @Test fun aBadgeStaysWhenTheRunEnds() {
        val result = StatsBadges.compute(StatsSummary(totalSeconds = 3600, streakDays = 0, bestStreak = 9), days)
        assertTrue("streak" in ids(result))
        assertEquals(7, result.badges.first { it.kind == StatsBadges.Kind.STREAK }.number)
    }

    @Test fun morningCoffeeFansGetTheirNextShowAsFavourite() {
        val summary = StatsSummary(
            totalSeconds = 60 * 3600,
            shows = listOf(share("morning-coffee-s-dj-pufaz", 30, "Morning Coffee"), share("diggin-time-s-dj-magic", 6, "Diggin Time")),
        )
        val result = StatsBadges.compute(summary, days)
        assertEquals(listOf("hours", "favourite", "morning"), ids(result))
        assertEquals("Diggin Time", result.badges.first { it.kind == StatsBadges.Kind.FAVOURITE }.showName)
        // With nothing else above 5 hours, just "Ranní ptáče".
        val onlyMorning = StatsBadges.compute(summary.copy(shows = summary.shows.take(1)), days)
        assertEquals(listOf("hours", "morning"), ids(onlyMorning))
    }

    @Test fun almostThereIsOneHintAtMost() {
        val streak = StatsBadges.compute(StatsSummary(totalSeconds = 9 * 3600, streakDays = 6, bestStreak = 6), days)
        assertEquals(StatsBadges.Hint.StreakTomorrow(7), streak.hint)
        val hours = StatsBadges.compute(StatsSummary(totalSeconds = 9 * 3600), days)
        assertEquals(StatsBadges.Hint.Hours(10, 3600), hours.hint)
        // A run shorter than the best one so far is no news.
        assertEquals(StatsBadges.Hint.Hours(10, 3600), StatsBadges.compute(StatsSummary(totalSeconds = 9 * 3600, streakDays = 6, bestStreak = 9), days).hint)
        val night = StatsBadges.compute(StatsSummary(totalSeconds = 4 * 3600 + 1800, shows = listOf(share("kuratorska-selekce-s-bone-constructor", 4, "Kurátorská selekce"))), days)
        // 4 h of a night show: Srdcovka and Noční sova are as close; the first one says it.
        assertEquals(StatsBadges.Hint.Show(StatsBadges.Kind.FAVOURITE, 3600), night.hint)
    }

    @Test fun nightShowsAreLateSlotsWithoutTheRotation() {
        val night = StatsBadges.nightShowIds(days)
        assertTrue("kuratorska-selekce-s-bone-constructor" in night)
        assertTrue("the-best-of-slow-down" !in night)
        assertTrue("morning-coffee-s-dj-pufaz" !in night)
    }

    @Test fun listenersAfterTheAppsFirstMonthAreNotFounders() {
        val result = StatsBadges.compute(StatsSummary(totalSeconds = 20 * 3600, firstDay = LocalDate.of(2026, 11, 6)), days)
        assertFalse(result.badges.any { it.kind == StatsBadges.Kind.FOUNDER })
    }

    @Test fun czechCountsAgree() {
        assertEquals("1 hodina s námi", L10nLogic.statsBadgeHours(false, 1))
        assertEquals("3 dny v řadě", L10nLogic.statsBadgeStreak(false, 3))
        assertEquals("7 dní v řadě", L10nLogic.statsBadgeStreak(false, 7))
        assertEquals("Nejdelší série: 9 dní v řadě. Teď: 2 dny.", L10nLogic.statsBadgeStreakDetail(false, 9, 2))
        assertEquals("Za 3 dny poslechu v řadě.", L10nLogic.statsBadgeStreakHow(false, 3, 0))
    }
}
