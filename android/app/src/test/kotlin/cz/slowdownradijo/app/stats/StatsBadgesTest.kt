package cz.slowdownradijo.app.stats

import cz.slowdownradijo.app.data.ScheduleStore
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.time.LocalDate

class StatsBadgesTest {
    private val days = ScheduleStore.parse(File("../../SlowDownRadijo/Resources/schedule.json").readText())
    private fun share(id: String, hours: Int, name: String = id) = StatsSummary.ShowShare(id, name, null, null, null, hours * 3600, 0.0)

    @Test fun aLoyalListenerHasTheirBadges() {
        val summary = StatsSummary(
            totalSeconds = 124 * 3600,
            streakDays = 8,
            firstDay = LocalDate.of(2024, 10, 20),
            shows = listOf(share("the-best-of-slow-down", 40), share("diggin-time-s-dj-magic", 12, "Diggin Time"), share("morning-coffee-s-dj-pufaz", 6), share("like-it-slow-s-dj-aphect", 1)),
        )
        val result = StatsBadges.compute(summary, days)
        assertEquals(listOf("founder", "hours", "favourite", "morning", "streak"), result.badges.map { it.id })
        assertEquals(100, result.badges[1].number)
        assertEquals("Diggin Time", result.badges[2].showName)
        assertEquals(7, result.badges[4].number)
        assertEquals(null, result.hint)
    }

    @Test fun morningCoffeeFansGetTheirNextShowAsFavourite() {
        val summary = StatsSummary(
            totalSeconds = 60 * 3600,
            shows = listOf(share("morning-coffee-s-dj-pufaz", 30, "Morning Coffee"), share("diggin-time-s-dj-magic", 15, "Diggin Time")),
        )
        val result = StatsBadges.compute(summary, days)
        assertEquals(listOf("hours", "favourite", "morning"), result.badges.map { it.id })
        assertEquals("Diggin Time", result.badges[1].showName)
        // With nothing else above 10 hours, just "Ranní ptáče".
        val onlyMorning = StatsBadges.compute(summary.copy(shows = summary.shows.take(1)), days)
        assertEquals(listOf("hours", "morning"), onlyMorning.badges.map { it.id })
    }

    @Test fun almostThereIsOneBadgeAtMost() {
        val streak = StatsBadges.compute(StatsSummary(totalSeconds = 9 * 3600, streakDays = 6), days)
        assertEquals(StatsBadges.Hint.StreakTomorrow, streak.hint)
        assertEquals(listOf(false), streak.badges.map { it.earned })
        val hours = StatsBadges.compute(StatsSummary(totalSeconds = 9 * 3600), days)
        assertEquals(StatsBadges.Hint.Hours(10, 3600), hours.hint)
        assertTrue(StatsBadges.compute(StatsSummary(totalSeconds = 2 * 3600), days).badges.isEmpty())
    }

    @Test fun nightShowsAreLateSlotsWithoutTheRotation() {
        val night = StatsBadges.nightShowIds(days)
        assertTrue("kuratorska-selekce-s-bone-constructor" in night)
        assertTrue("the-best-of-slow-down" !in night)
        assertTrue("morning-coffee-s-dj-pufaz" !in night)
    }

    @Test fun listenersAfterTheFirstMonthAreNotFounders() {
        val result = StatsBadges.compute(StatsSummary(totalSeconds = 20 * 3600, firstDay = LocalDate.of(2024, 12, 1)), days)
        assertEquals(listOf("hours"), result.badges.map { it.id })
    }
}
