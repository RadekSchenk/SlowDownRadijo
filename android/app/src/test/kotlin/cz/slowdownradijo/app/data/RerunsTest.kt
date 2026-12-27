package cz.slowdownradijo.app.data

import cz.slowdownradijo.app.l10n.L10nLogic
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Test
import java.io.File
import java.time.Instant
import java.time.LocalDate

/** Premiéra / Repríza (1.8) and the Tracklist tab's days. As `RerunsTests.swift`. */
class RerunsTest {
    private val africa = "africa-incorporated-s-chuck-diesal"
    private val rules = Reruns.parse(File("../../SlowDownRadijo/Resources/reruns.json").readText())

    // Thu 24 Dec 2026 15:00 in Prague, repeated Fri 6:00 and Sun 10:00.
    private val thursday = Instant.parse("2026-12-24T14:00:00Z")
    private val friday = Instant.parse("2026-12-25T05:00:00Z")
    private val sunday = Instant.parse("2026-12-27T09:00:00Z")
    private val later = Instant.parse("2026-12-28T10:00:00Z")
    private val songs = setOf("a|1", "b|2", "c|3", "d|4")

    private fun broadcast(at: Instant) = TracklistBroadcast(at, at.plusSeconds(3600), 4)

    private fun episodes(songs: Map<Instant, Set<String>>, now: Instant, show: String = africa) =
        Tracklist.episodes(show, songs.keys.map(::broadcast), songs, rules, now)

    @Test fun theWeeksSlots() {
        assertEquals(Airing.PREMIERE, rules.airing(africa, thursday))
        assertEquals(Airing.RERUN, rules.airing(africa, sunday))
        assertEquals(Airing.RERUN, rules.airing(africa, Reruns.Slot(1, "10:00")))
        assertEquals(Airing.RERUN, rules.airing(africa, Reruns.Slot(6, "6:00")))
        assertNull(rules.airing(africa, Reruns.Slot(4, "10:00")))
        assertNull(rules.airing("morning-coffee-s-dj-pufaz", Reruns.Slot(2, "07:00")))
        assertFalse(rules.repeats("the-best-of-slow-down"))
        assertEquals(thursday, rules.premiere(africa, sunday))
        assertNull(rules.premiere(africa, thursday))
        assertEquals(listOf(friday, sunday), rules.reruns(africa, thursday))
        // Over the week's end.
        assertEquals(Instant.parse("2026-12-27T19:00:00Z"), rules.premiere("weekend-aftertaste-s-cube-positive", Instant.parse("2026-12-28T21:00:00Z")))
        assertEquals(listOf(Instant.parse("2026-12-28T21:00:00Z")), rules.reruns("weekend-aftertaste-s-cube-positive", Instant.parse("2026-12-27T19:00:00Z")))
        // The same day.
        assertEquals(Instant.parse("2026-12-23T12:00:00Z"), rules.premiere("show-podle-majkla", Instant.parse("2026-12-23T15:00:00Z")))
    }

    /** What `show_rerun_rules()` answers (044_show_reruns.sql). */
    @Test fun theServersRules() {
        val server = Reruns.parseOrNull("""{"rules": [{"show": "x", "premiere": {"start": "20:00", "weekday": 1}, "reruns": [{"start": "22:00", "weekday": 2}]}]}""")
        assertEquals(Airing.RERUN, server?.airing("x", Reruns.Slot(2, "22:00")))
        // Never takes the labels away by mistake.
        assertNull(Reruns.parseOrNull("""{"rules": []}"""))
        assertNull(Reruns.parseOrNull("""{"message": "not found"}"""))
    }

    @Test fun repeatsJoinTheirPremiere() {
        val list = episodes(mapOf(thursday to songs, friday to setOf("a|1", "b|2", "c|3")), Instant.parse("2026-12-25T10:00:00Z"))
        assertEquals(listOf(thursday), list.map { it.startsAt })
        assertEquals(Airing.PREMIERE, list.single().airing)
        // The one that was on, and the one still to come.
        assertEquals(listOf(friday, sunday), list.single().reruns)
    }

    @Test fun aDifferentEpisodeInARerunsPlaceIsNotHidden() {
        val list = episodes(mapOf(thursday to songs, friday to setOf("x|1", "y|2", "z|3", "a|1")), later)
        assertEquals(listOf(friday, thursday), list.map { it.startsAt })
        assertNull(list.first().airing)
        assertEquals(emptyList<Instant>(), list.last().reruns)
    }

    @Test fun aRerunWithoutItsPremiereStays() =
        assertEquals(listOf(Airing.RERUN), episodes(mapOf(friday to songs), later).map { it.airing })

    @Test fun aRerunOnAirStaysOpen() {
        val list = episodes(mapOf(thursday to songs, friday to setOf("a|1", "b|2", "c|3")), Instant.parse("2026-12-25T05:30:00Z"))
        assertEquals(listOf(friday, thursday), list.map { it.startsAt })
        assertEquals(Airing.RERUN, list.first().airing)
        assertEquals(thursday, list.first().rerunOf)
    }

    @Test fun aShowThatNeverRepeatsIsNotCompared() {
        val list = episodes(mapOf(thursday to songs, friday to songs), later, show = "the-best-of-slow-down")
        assertEquals(2, list.size)
        assertEquals(emptyList<Airing>(), list.mapNotNull { it.airing })
    }

    @Test fun hoursAreMarkedInLongBroadcasts() {
        fun tracks(count: Int) = (0 until count).map {
            val at = thursday.plusSeconds(it * 240L)
            RecognizedTrack("x", thursday, Instant.parse("2026-12-24T20:00:00Z"), "A", "$it", playedAt = at, lastHeardAt = at.plusSeconds(200))
        }
        fun hours(rows: List<Tracklist.Row>) = rows.filterIsInstance<Tracklist.Row.Hour>().map { it.hour }
        assertEquals(emptyList<Int>(), hours(Tracklist.rows(tracks(25))))
        assertEquals(listOf(15, 16, 17), hours(Tracklist.rows(tracks(40))))
        assertEquals(listOf(17, 16, 15), hours(Tracklist.rows(tracks(40), newestFirst = true)))
    }

    @Test fun theCalendarsMonths() {
        val december = LocalDate.of(2026, 12, 1)
        assertEquals(listOf(december, december.minusMonths(1), december.minusMonths(2)), Tracklist.months(LocalDate.of(2026, 10, 15), LocalDate.of(2026, 12, 27)))
    }

    @Test fun theDaysBesideTheCalendar() {
        val list = (0L until 20L).map { TracklistEpisode(broadcast(thursday.minusSeconds(it * 86_400))) }
        val oldest = list.last().day
        val ui = cz.slowdownradijo.app.shows.TracklistUi(episodes = list, day = oldest)
        assertEquals(20, ui.days.size)
        // The last fourteen, and the older one picked in the calendar.
        assertEquals(ui.days.take(14) + oldest, ui.shownDays)
    }

    @Test fun texts() {
        assertEquals("ze čtvrtka 24. 12.", L10nLogic.airingRerunFrom(false, thursday, sunday))
        assertEquals("z dnešních 15:00", L10nLogic.airingRerunFrom(false, thursday, thursday))
        assertEquals("Pá 6:00", L10nLogic.airingTime(false, friday, thursday))
        assertEquals("15:00", L10nLogic.airingTime(false, thursday, thursday))
        assertEquals("from Thursday, Dec 24", L10nLogic.airingRerunFrom(true, thursday, sunday))
    }
}
