package cz.slowdownradijo.app.home

import cz.slowdownradijo.app.data.NowPlayingTrack
import cz.slowdownradijo.app.data.ScheduleStore
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.io.File
import java.time.Duration
import java.time.Instant

class NowPlayingModelTest {
    private val days = ScheduleStore.parse(File("../../SlowDownRadijo/Resources/schedule.json").readText())
    /** Monday 9 Nov 2026, 13:30 in Prague (12:30 UTC): Show podle Majkla, hosted. */
    private var clock = Instant.parse("2026-11-09T12:30:00Z")
    private val song = NowPlayingTrack("Khruangbin", "Maria También")
    private val published = mutableListOf<Pair<String, String>>()

    private fun TestScope.model(logged: Pair<NowPlayingTrack, Instant>? = null) = NowPlayingModel(
        schedule = ScheduleStore(days, now = { clock }),
        scope = this,
        latestLogged = { logged },
        publish = { title, subtitle, _ -> published += title to subtitle },
        now = { clock },
    )

    @Test fun `a title we saw change to is shown`() = runTest {
        val model = model()
        model.onTrack(NowPlayingTrack("Earlier", "Song"))
        clock = clock.plusSeconds(20)
        model.onTrack(song)
        assertEquals(song, model.onAir.value.verifiedTrack)
        assertEquals("Khruangbin – Maria También" to model.onAir.value.show!!.displayTitle, published.last())
    }

    @Test fun `the first title waits for the server log`() = runTest {
        val model = model(logged = song to clock.minusSeconds(90))
        model.onTrack(song)
        assertNull(model.onAir.value.verifiedTrack)
        advanceUntilIdle()
        assertEquals(song, model.onAir.value.verifiedTrack)
    }

    @Test fun `the server log for another song doesn't vouch`() = runTest {
        val model = model(logged = NowPlayingTrack("Other", "Song") to clock)
        model.onTrack(song)
        advanceUntilIdle()
        assertNull(model.onAir.value.verifiedTrack)
    }

    @Test fun `a stuck title disappears after ten minutes`() = runTest {
        val model = model()
        model.onTrack(NowPlayingTrack("Earlier", "Song"))
        model.onTrack(song)
        clock = clock.plus(Duration.ofMinutes(10))
        model.update()
        assertNull(model.onAir.value.verifiedTrack)
    }

    @Test fun `a song recognised in the broadcast is shown and leaves with its show`() = runTest {
        val schedule = ScheduleStore(days, now = { clock })
        val show = schedule.currentShow(clock)!!
        val start = schedule.startDate(show, clock)!!
        val model = NowPlayingModel(
            schedule = schedule, scope = this, latestLogged = { null },
            recognized = {
                listOf(cz.slowdownradijo.app.data.RecognizedTrack(show.id, start, start.plusSeconds(3600), "Dames Brown", "What Would You Do?",
                    playedAt = clock.minusSeconds(120), lastHeardAt = clock.minusSeconds(20)))
            },
            publish = { title, subtitle, _ -> published += title to subtitle }, now = { clock },
        )
        model.update()
        model.refreshRecognized()
        advanceUntilIdle()
        assertEquals("Dames Brown", model.onAir.value.verifiedTrack!!.artist)
        assertEquals("Dames Brown – What Would You Do?" to show.displayTitle, published.last())
        // Not heard any more: the header keeps it as the last one, the lock screen doesn't.
        clock = clock.plusSeconds(120)
        model.update()
        assertNull(model.onAir.value.verifiedTrack)
        assertEquals(false, model.onAir.value.songLine!!.isPlaying)
        clock = clock.plus(Duration.ofHours(6))
        model.update()
        assertNull(model.onAir.value.songLine)
    }

    @Test fun `a rerun says which episode it is once its songs agree`() = runTest {
        val africa = "africa-incorporated-s-chuck-diesal"
        // Sunday 27 Dec 2026, 10:20 in Prague; first on on Thursday at 15:00.
        clock = Instant.parse("2026-12-27T09:20:00Z")
        val start = Instant.parse("2026-12-27T09:00:00Z")
        val premiere = Instant.parse("2026-12-24T14:00:00Z")
        var heard = 2
        val asked = mutableListOf<Instant>()
        val model = NowPlayingModel(
            schedule = ScheduleStore(days, now = { clock }), scope = this, latestLogged = { null },
            recognized = {
                (0 until heard).map {
                    cz.slowdownradijo.app.data.RecognizedTrack(africa, start, start.plusSeconds(3600), "A$it", "T", playedAt = start.plusSeconds(it * 240L), lastHeardAt = start.plusSeconds(it * 240L + 200))
                }
            },
            songsOf = { _, at -> asked += at; (0 until 9).map { cz.slowdownradijo.app.data.TracklistSong(at, "a$it", "t") } },
            rules = { cz.slowdownradijo.app.data.Reruns.parse(java.io.File("../../SlowDownRadijo/Resources/reruns.json").readText()) },
            now = { clock },
        )
        model.update()
        model.refreshRecognized()
        advanceUntilIdle()
        assertEquals(cz.slowdownradijo.app.data.Airing.RERUN, model.onAir.value.airing)
        assertNull(model.onAir.value.rerunOf)
        heard = 4
        clock = clock.plusSeconds(40)
        model.refreshRecognized()
        advanceUntilIdle()
        assertEquals(premiere, model.onAir.value.rerunOf)
        assertEquals(listOf(premiere), asked)
        // The next show has nothing of it.
        clock = Instant.parse("2026-12-27T10:05:00Z")
        model.update()
        assertNull(model.onAir.value.airing)
        assertNull(model.onAir.value.rerunOf)
    }

    @Test fun `without a song the lock screen shows the show and host`() = runTest {
        val model = model()
        model.update()
        model.publishNowPlaying()
        val show = model.onAir.value.show!!
        assertEquals(show.displayTitle to "Moderuje ${show.hostName}", published.last())
    }
}
