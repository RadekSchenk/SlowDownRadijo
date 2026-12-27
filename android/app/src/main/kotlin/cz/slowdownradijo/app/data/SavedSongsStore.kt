package cz.slowdownradijo.app.data

import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import java.io.File
import java.time.Instant

/**
 * "Uložené skladby" (1.8): the songs saved with the heart. Kept on the device, so
 * it works without an account and offline; with an account the server has them too
 * (`sync_saved_songs`), for the listener's other devices.
 *
 * Every change waits in [pending] until the server has it. The server answers with
 * the account's whole list, and what the listener sees is that list with the waiting
 * changes on top. As `SavedSongsStore.swift`. Main thread only.
 */
class SavedSongsStore(
    private val file: File,
    private val scope: CoroutineScope,
    private val isSignedIn: () -> Boolean,
    /** `p_changes` to the server's answer. */
    private val send: suspend (JsonArray) -> String,
    private val now: () -> Instant = Instant::now,
) {
    @Serializable
    data class Change(val song: SavedSong, val saved: Boolean, @Serializable(TimestampSerializer::class) val at: Instant)

    @Serializable
    private data class Stored(val songs: List<SavedSong> = emptyList(), val pending: Map<String, Change> = emptyMap())

    private val _songs = MutableStateFlow<List<SavedSong>>(emptyList())
    /** Newest first. */
    val songs: StateFlow<List<SavedSong>> = _songs.asStateFlow()

    private val _openRequest = MutableStateFlow(false)
    /** "Zobrazit" in the toast: Profil opens the list, whatever is on screen. */
    val openRequest: StateFlow<Boolean> = _openRequest.asStateFlow()

    /** By song key: what the server doesn't have yet. */
    var pending: Map<String, Change> = emptyMap()
        private set

    private var isSyncing = false
    private var syncAgain = false
    /** Changes when the list is emptied, so an answer on its way is dropped. */
    private var epoch = 0
    private var syncJob: Job? = null

    init {
        runCatching { ScheduleStore.json.decodeFromString<Stored>(file.readText()) }.getOrNull()?.let {
            pending = it.pending
            show(it.songs)
        }
    }

    // The heart

    /** Saves the song or takes it out; returns it as it was saved, when taken out. */
    fun toggle(song: SavedSong): SavedSong? {
        val saved = songs.value.firstOrNull { it.key == song.key }
        if (saved != null) remove(saved) else save(song.copy(savedAt = now()))
        return saved
    }

    fun save(song: SavedSong) = change(Change(song, true, song.savedAt))

    /** Never before it was saved: another device's clock may be ahead. */
    fun remove(song: SavedSong) = change(Change(song, false, maxOf(now(), song.savedAt.plusMillis(1))))

    private fun change(change: Change) {
        pending = pending + (change.song.key to change)
        show(songs.value)
        store()
        scheduleSync(after = 1_000)
    }

    fun requestOpen() { _openRequest.value = true }
    fun finishOpenRequest() { _openRequest.value = false }

    // The account

    fun scheduleSync(after: Long = 0) {
        if (!isSignedIn()) return
        syncJob?.cancel()
        syncJob = scope.launch {
            delay(after)
            // Not cancelled by the next change once it is on its way.
            scope.launch { sync() }
        }
    }

    /**
     * Sends what waits and takes the account's list. Without an answer nothing
     * changes; the next save, launch or return to the app tries again.
     */
    suspend fun sync() {
        if (isSyncing) {
            syncAgain = true
            return
        }
        isSyncing = true
        try {
            do {
                syncAgain = false
                if (!isSignedIn()) return
                val started = epoch
                val sent = pending.entries.sortedBy { it.value.at }.take(BATCH).map { it.key to it.value }
                val answer = try {
                    ScheduleStore.json.decodeFromString<List<SavedSong>>(send(json(sent.map { it.second })))
                } catch (e: CancellationException) {
                    throw e
                } catch (_: Exception) {
                    return
                }
                if (epoch != started) return
                // Changed again meanwhile: that one still waits.
                pending = pending - sent.filter { (key, change) -> pending[key] == change }.map { it.first }.toSet()
                show(answer)
                store()
                if (sent.size == BATCH && pending.isNotEmpty()) syncAgain = true
            } while (syncAgain)
        } finally {
            isSyncing = false
        }
    }

    /** Before signing out: a last chance for what waits, but not a long one. */
    suspend fun syncBeforeSignOut() {
        if (isSignedIn() && pending.isNotEmpty()) withTimeoutOrNull(4_000) { sync() }
    }

    /**
     * After signing out: the account's songs stay in the account. Those it doesn't
     * have yet stay here; removals are dropped, they must not touch the next
     * account's list.
     */
    fun signedOut() = reset(pending.filterValues { it.saved })

    /** The account was deleted, and its songs with it. */
    fun deleteAll() = reset(emptyMap())

    private fun reset(left: Map<String, Change>) {
        epoch++
        pending = left
        show(emptyList())
        store()
    }

    /** [list] with the waiting changes on top. */
    private fun show(list: List<SavedSong>) {
        val byKey = LinkedHashMap<String, SavedSong>()
        list.forEach { byKey.putIfAbsent(it.key, it) }
        pending.forEach { (key, change) -> if (change.saved) byKey.putIfAbsent(key, change.song) else byKey.remove(key) }
        _songs.value = byKey.values.sortedWith(compareByDescending<SavedSong> { it.savedAt }.thenBy { it.key })
    }

    private fun store() {
        runCatching {
            val new = File(file.path + ".new")
            new.writeText(ScheduleStore.json.encodeToString(Stored.serializer(), Stored(songs.value, pending)))
            new.renameTo(file)
        }
    }

    companion object {
        /** The server takes this many at once. */
        const val BATCH = 500

        private fun json(changes: List<Change>): JsonArray = buildJsonArray {
            for (change in changes) add(buildJsonObject {
                fun put(name: String, value: String?) { put(name, value?.let { JsonPrimitive(it) } ?: JsonNull) }
                val song = change.song
                put("artist", song.artist)
                put("title", song.title)
                put("saved", JsonPrimitive(change.saved))
                put("at", change.at.toString())
                put("artwork_url", song.artworkUrl)
                put("apple_music_url", song.appleMusicUrl)
                put("show_id", song.showId)
                put("show_name", song.showName)
                put("played_at", song.playedAt?.toString())
            })
        }
    }
}
