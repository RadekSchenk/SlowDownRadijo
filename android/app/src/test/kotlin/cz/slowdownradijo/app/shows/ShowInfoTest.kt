package cz.slowdownradijo.app.shows

import cz.slowdownradijo.app.data.ScheduleStore
import cz.slowdownradijo.app.data.SharedImages
import cz.slowdownradijo.app.data.ShowInfo
import cz.slowdownradijo.app.data.ShowSlots
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.time.Instant

class ShowInfoTest {
    private val days = ScheduleStore.parse(File("../../SlowDownRadijo/Resources/schedule.json").readText())
    private val info = ShowInfo.parse(File("../../SlowDownRadijo/Resources/hosts.json").readText())

    @Test fun everyShowInTheProgrammeHasItsTextsAndHosts() {
        val ids = days.flatMap { it.shows }.map { it.id }.toSet()
        assertEquals(ids, info.shows.map { it.id }.toSet())
        info.shows.flatMap { it.hostIds }.forEach { assertNotNull("host $it", info.host(it)) }
        info.hosts.forEach { host ->
            host.imageName?.let { assertNotNull("image $it", SharedImages.drawable(it)) }
            assertTrue("${host.id}: links are https", host.links.all { it.url.startsWith("https://") })
        }
    }

    @Test fun textsAreOfAKind() {
        // The point of the file: no page much longer than the others.
        info.shows.mapNotNull { it.about }.forEach { assertTrue(it.cs, it.cs.length in 40..330 && it.en.length in 40..360) }
        info.hosts.mapNotNull { it.bio }.forEach { assertTrue(it.cs, it.cs.length in 100..300 && it.en.length in 100..330) }
    }

    @Test fun weeklySlots() {
        val morning = ShowSlots.slots("morning-coffee-s-dj-pufaz", days)
        assertEquals(1, morning.size)
        assertEquals("Po–Pá", ShowSlots.daysLabel(morning[0].weekdays, english = false))
        assertEquals("7:00–9:00", ShowSlots.timeLabel(morning[0]))
        val bass = ShowSlots.slots("bass-time", days)
        assertEquals(listOf("Út", "So"), bass.map { ShowSlots.daysLabel(it.weekdays, english = false) })
        assertTrue(ShowSlots.slots("the-best-of-slow-down", days).size > 4)
    }

    @Test fun dayLabels() {
        assertEquals("Po, Út", ShowSlots.daysLabel(listOf(2, 3), english = false))
        assertEquals("Po–St, Pá", ShowSlots.daysLabel(listOf(2, 3, 4, 6), english = false))
        assertEquals("Sa, Su", ShowSlots.daysLabel(listOf(1, 7), english = true))
    }

    @Test fun nextAiring() {
        // Wednesday 2 Dec 2026, 8:30 in Prague: Morning Coffee is on (7–9), next on Thursday.
        val now = Instant.parse("2026-12-02T07:30:00Z")
        assertEquals("zítra 7:00", ShowSlots.nextAiring("morning-coffee-s-dj-pufaz", days, now, "dnes", "zítra", english = false))
        assertEquals("dnes 9:00", ShowSlots.nextAiring("beat-brunch-s-jaro-cossiga", days, now, "dnes", "zítra", english = false))
    }

    @Test fun hostsShows() {
        val pufaz = info.host("dj-pufaz")!!
        assertEquals(listOf("morning-coffee-s-dj-pufaz", "grind-time"), info.shows(pufaz, days).map { it.id })
        assertEquals("CP", info.host("dj-cube-positive")!!.initials)
    }
}
