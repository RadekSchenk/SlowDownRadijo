package cz.slowdownradijo.app.player

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import java.io.File
import java.time.Instant

/** The streams' addresses (1.8.1). As `StreamAddressesTests.swift` on iOS. */
@RunWith(RobolectricTestRunner::class)
class StreamAddressesTest {
    private val context: Context = ApplicationProvider.getApplicationContext()
    private val answer = """{"aac": "https://a.example/x.aac", "mp3": "https://b.example/x.mp3"}"""
    private val server = StreamAddresses(mp3 = "https://b.example/x.mp3", aac = "https://a.example/x.aac")

    @After fun bundledAgain() {
        File(context.cacheDir, "streams-web.json").delete()
        StreamAddresses.load(context)
    }

    @Test fun theBundledAddresses() {
        assertEquals("https://stream.slowdownradijo.cz/slowdown.mp3", StreamAddresses.BUNDLED.url(LiveStream.MP3))
        assertEquals("https://stream.slowdownradijo.cz/slowdown.aac", StreamAddresses.BUNDLED.url(LiveStream.AAC))
    }

    @Test fun answersThatCantBeTheAddresses() {
        assertEquals(server, StreamAddresses.parseOrNull(answer))
        for (text in listOf(
            "", "null", "{}", "[]", """{"mp3": "https://b.example/x.mp3"}""", """{"mp3": "https://b.example/x.mp3", "aac": null}""",
            """{"mp3": "http://b.example/x.mp3", "aac": "https://a.example/x.aac"}""", """{"mp3": "https://", "aac": "https://a.example/x.aac"}""",
        )) assertNull(text, StreamAddresses.parseOrNull(text))
    }

    /** A wrong address on the server doesn't silence the radio. */
    @Test fun reconnectsReachTheBundledAddresses() {
        val bundled = (0..8).map { StreamAddresses.url(LiveStream.MP3, it, server) == StreamAddresses.BUNDLED.mp3 }
        assertEquals(listOf(false, false, false, true, true, false, false, true, true), bundled)
    }

    @Test fun aChangeOnTheServer() = runTest {
        // Later than any other test in the process asked.
        val now = Instant.parse("2100-01-01T00:00:00Z")
        StreamAddresses.refresh(context, now) { answer }
        assertEquals(server, StreamAddresses.shared)
        // The next start, offline.
        StreamAddresses.load(context)
        assertEquals(server, StreamAddresses.shared)
        // Asked again only after a while; a broken answer changes nothing.
        StreamAddresses.refresh(context, now.plusSeconds(60)) { error("too soon") }
        StreamAddresses.refresh(context, now.plusSeconds(16 * 60)) { "{}" }
        assertEquals(server, StreamAddresses.shared)
    }
}
