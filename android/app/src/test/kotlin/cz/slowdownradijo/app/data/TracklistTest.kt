package cz.slowdownradijo.app.data

import cz.slowdownradijo.app.l10n.L10nLogic
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.time.Instant

/** Tracklist (1.8): the rows, "Hráli …", the server's JSON and the texts. As `TracklistTests.swift`. */
class TracklistTest {
    private fun track(artist: String, from: String, to: String, artwork: String? = null) = RecognizedTrack(
        "x", Instant.parse("2026-12-21T14:00:00Z"), Instant.parse("2026-12-21T15:00:00Z"), artist, "Song", artwork,
        playedAt = Instant.parse("2026-12-21T14:$from:00Z"), lastHeardAt = Instant.parse("2026-12-21T14:$to:00Z"),
    )

    @Test fun decodesTheServersRows() {
        val json = """[{"show_id":"a","starts_at":"2026-12-21T14:00:00+00:00","ends_at":"2026-12-21T15:00:00+00:00","artist":"2Pac","title":"Souljah's Revenge","artwork_url":null,"apple_music_url":null,"played_at":"2026-12-21T14:19:05.25+00:00","last_heard_at":"2026-12-21T14:22:02+00:00"}]"""
        val row = ScheduleStore.json.decodeFromString<List<RecognizedTrack>>(json).single()
        assertEquals(Instant.parse("2026-12-21T14:00:00Z"), row.startsAt)
        assertEquals("https://music.apple.com/cz/search?term=2Pac%20Souljah%27s%20Revenge", row.appleMusicLink)
    }

    @Test fun gapOnlyFromTenMinutes() {
        val (a, b, c) = listOf(track("A", "00", "04"), track("B", "13", "15"), track("C", "25", "28"))
        assertEquals(listOf(Tracklist.Row.Song(a), Tracklist.Row.Song(b), Tracklist.Row.Gap(10), Tracklist.Row.Song(c)), Tracklist.rows(listOf(a, b, c)))
        assertEquals(Tracklist.Row.Song(c), Tracklist.rows(listOf(a, b, c), newestFirst = true).first())
    }

    @Test fun leadArtistsNeedThreeDifferentOnes() {
        assertNull(Tracklist.leadArtists(listOf(track("A", "00", "01"), track("a", "02", "03"), track("B", "04", "05"))))
        assertEquals(listOf("A", "B", "C"), Tracklist.leadArtists(listOf(track("C", "06", "07"), track("A", "00", "01"), track("B", "02", "03"), track("D", "08", "09"))))
    }

    @Test fun theHeadersSongLine() {
        val (first, long, blip) = listOf(track("A", "00", "04"), track("B", "05", "10"), track("C", "07", "08"))
        fun line(tracks: List<RecognizedTrack>, now: String, show: String = "x") =
            Tracklist.songLine(tracks, show, Instant.parse("2026-12-21T14:00:00Z"), Instant.parse(now))
        assertNull(line(emptyList(), "2026-12-21T14:10:00Z"))
        // The song still heard, not the one that started last.
        assertEquals(
            SongLine(RecentSong(long), true, listOf(RecentSong(blip), RecentSong(first))),
            line(listOf(blip, long, first), "2026-12-21T14:10:30Z"),
        )
        // Nothing recognised for a while: the last one stays, as an earlier song.
        val quiet = line(listOf(first, long), "2026-12-21T14:20:00Z")!!
        assertEquals("B" to false, quiet.song.artist to quiet.isPlaying)
        // The last show's song running into the next one is shown while heard, its others aren't.
        assertEquals(SongLine(RecentSong(long), true, emptyList()), line(listOf(first, long), "2026-12-21T14:10:30Z", show = "next"))
        assertNull(line(listOf(first, long), "2026-12-21T14:20:00Z", show = "next"))
    }

    @Test fun aShowOnTwiceCountsOnce() {
        val sunday = ScheduleStore.parse(java.io.File("../../SlowDownRadijo/Resources/schedule.json").readText()).first { it.weekday == 1 }.shows
        val best = sunday.filter { it.id == "the-best-of-slow-down" }
        assertEquals(4, best.size)
        assertEquals(1, Tracklist.showsCount(best))
        assertEquals(sunday.size - 3, Tracklist.showsCount(sunday))
    }

    @Test fun thumbnailIsSmall() {
        val cover = track("A", "00", "01", artwork = "https://is1-ssl.mzstatic.com/image/thumb/Music/v4/a.jpg/600x600bb.jpg")
        assertEquals("https://is1-ssl.mzstatic.com/image/thumb/Music/v4/a.jpg/200x200bb.jpg", cover.thumbnailUrl)
    }

    @Test fun texts() {
        val monday = Instant.parse("2026-12-21T08:05:00Z")
        assertEquals("9:05", Tracklist.time(monday))
        assertEquals("Dnes, pondělí 21. prosince", L10nLogic.tracklistDay(false, monday, Instant.parse("2026-12-21T20:00:00Z")))
        assertEquals("Včera, pondělí 21. prosince", L10nLogic.tracklistDay(false, monday, Instant.parse("2026-12-22T01:00:00Z")))
        assertEquals("Pondělí 21. prosince", L10nLogic.tracklistDay(false, monday, Instant.parse("2026-12-28T01:00:00Z")))
        assertEquals("Pondělí 21. 12.", L10nLogic.tracklistShortDay(false, monday))
        assertEquals("Prosinec 2026", L10nLogic.tracklistMonth(false, monday))
        assertEquals(listOf("1 skladba", "3 skladby", "5 skladeb"), listOf(1, 3, 5).map { L10nLogic.songsCount(false, it) })
        assertEquals(listOf("1 pořad", "3 pořady", "5 pořadů"), listOf(1, 3, 5).map { L10nLogic.showsCount(false, it) })
    }
}
