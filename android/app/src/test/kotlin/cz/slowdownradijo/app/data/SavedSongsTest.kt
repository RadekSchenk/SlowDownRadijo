package cz.slowdownradijo.app.data

import cz.slowdownradijo.app.l10n.L10nLogic
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import java.io.IOException
import java.time.Instant

/** "Uložené skladby" (1.8): what the device keeps and how it meets the account's list. As `SavedSongsTests.swift`. */
class SavedSongsTest {
    @get:Rule val folder = TemporaryFolder()

    /** `sync_saved_songs` in short, with what it was sent. */
    private class Server {
        val rows = linkedMapOf<String, String>()
        val calls = mutableListOf<Int>()
        var isDown = false
        var signedIn = true
        /** Runs while the request is on its way. */
        var meanwhile: (() -> Unit)? = null

        fun sync(changes: JsonArray): String {
            calls += changes.size
            meanwhile?.also { meanwhile = null }?.invoke()
            if (isDown) throw IOException("offline")
            changes.map { it.jsonObject }.forEach { change ->
                val key = SavedSong.key(change.text("artist"), change.text("title"))
                if (change.text("saved") == "false") rows.remove(key)
                else rows.putIfAbsent(key, """{"artist":"${change.text("artist")}","title":"${change.text("title")}","saved_at":"${change.text("at")}"}""")
            }
            return rows.values.joinToString(",", "[", "]")
        }

        private fun JsonObject.text(name: String) = getValue(name).jsonPrimitive.content
    }

    private val server = Server()
    private lateinit var file: File

    @Before fun file() { file = File(folder.root, "saved.json") }

    // Its scope never runs: the tests sync by hand.
    private fun store() = SavedSongsStore(
        file, CoroutineScope(Dispatchers.Unconfined + kotlinx.coroutines.Job().also { it.cancel() }),
        isSignedIn = { server.signedIn }, send = { server.sync(it) },
    )

    private fun song(title: String, at: Long = 0) = SavedSong("A", title, savedAt = Instant.ofEpochSecond(1_790_000_000 + at))
    private val SavedSongsStore.titles get() = songs.value.map { it.title }

    @Test fun keptOnTheDeviceNewestFirst() {
        server.signedIn = false
        store().apply { save(song("1")); save(song("2", 1)) }
        val again = store()
        assertEquals(listOf("2", "1"), again.titles)
        // The heart of the same song, written otherwise.
        assertEquals("2", again.toggle(SavedSong("a", " 2 "))?.title)
        assertEquals(listOf("1"), store().titles)
    }

    @Test fun songsSavedWithoutAnAccountGoToIt() = runTest {
        server.signedIn = false
        val store = store()
        store.save(song("1"))
        store.sync()
        assertTrue(server.calls.isEmpty())
        server.signedIn = true
        store.sync()
        assertEquals(1, server.rows.size)
        assertTrue(store.pending.isEmpty())
        assertEquals(listOf("1"), store.titles)
    }

    @Test fun offlineNothingIsLost() = runTest {
        server.isDown = true
        val store = store()
        store.save(song("1"))
        store.sync()
        assertEquals(listOf("1"), store.titles)
        assertEquals(1, store.pending.size)
        server.isDown = false
        store.sync()
        assertTrue(store.pending.isEmpty())
    }

    @Test fun anotherDevicesChangesArrive() = runTest {
        val store = store()
        store.save(song("1"))
        store.sync()
        server.rows.clear()
        server.rows["a|2"] = """{"artist":"A","title":"2","saved_at":"2026-12-27T10:18:15.570778+00:00","show_id":null}"""
        store.sync()
        assertEquals(listOf("2"), store.titles)
    }

    @Test fun removedWhileTheSaveIsOnItsWay() = runTest {
        val store = store()
        store.save(song("1"))
        server.meanwhile = { store.remove(store.songs.value.single()) }
        store.sync()
        assertTrue(store.titles.isEmpty())
        assertEquals(1, store.pending.size)
        store.sync()
        assertTrue(server.rows.isEmpty())
    }

    @Test fun signedOutTheAccountsSongsLeaveTheDevice() = runTest {
        val store = store()
        store.save(song("1"))
        store.sync()
        store.save(song("2", 1))
        store.remove(store.songs.value.last())
        store.signedOut()
        // Only what the account doesn't have yet.
        assertEquals(listOf("2"), store.titles)
        assertEquals(listOf(true), store.pending.values.map { it.saved })
    }

    @Test fun anAnswerAfterDeletingTheAccountIsDropped() = runTest {
        val store = store()
        store.save(song("1"))
        server.meanwhile = { store.deleteAll() }
        store.sync()
        assertTrue(store.titles.isEmpty())
        assertTrue(store().titles.isEmpty())
    }

    @Test fun moreThanTheServerTakesAtOnce() = runTest {
        server.signedIn = false
        val store = store()
        repeat(501) { store.save(song("$it", it.toLong())) }
        server.signedIn = true
        store.sync()
        assertEquals(listOf(500, 1), server.calls)
        assertEquals(501, store.titles.size)
    }

    @Test fun removalIsNeverOlderThanTheSave() {
        val store = store()
        val ahead = Instant.now().plusSeconds(300)
        store.save(SavedSong("A", "1", savedAt = ahead))
        store.remove(store.songs.value.single())
        assertTrue(store.pending.getValue("a|1").at > ahead)
    }

    @Test fun whereItWasHeard() {
        assertEquals("Beat Brunch · 25. 12.", L10nLogic.savedSongHeard(false, "Beat Brunch", Instant.parse("2026-12-25T09:00:00Z")))
        assertEquals("Beat Brunch · Dec 25", L10nLogic.savedSongHeard(true, "Beat Brunch", Instant.parse("2026-12-25T09:00:00Z")))
        assertEquals("", L10nLogic.savedSongHeard(false, null, null))
    }
}
