package cz.slowdownradijo.app.player

import android.content.Context
import cz.slowdownradijo.app.data.ScheduleStore
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import java.io.File
import java.time.Instant

/**
 * Where the two live streams are (1.8.1), from the server
 * (045_stream_addresses.sql), so that moving the broadcast needs no new
 * version; until it answers, the addresses shipped with the app. As
 * `StreamAddresses.swift` on iOS.
 */
@Serializable
data class StreamAddresses(val mp3: String, val aac: String) {
    fun url(stream: LiveStream): String = if (stream == LiveStream.MP3) mp3 else aac

    companion object {
        /** The addresses shipped with the app: the station's own domain. */
        val BUNDLED = StreamAddresses(
            mp3 = "https://stream.slowdownradijo.cz/slowdown.mp3",
            aac = "https://stream.slowdownradijo.cz/slowdown.aac",
        )

        /**
         * The addresses in use: the server's last ones, else the bundled ones ([load]).
         * A radio already playing keeps its own; the next start takes these.
         */
        @Volatile
        var shared: StreamAddresses = BUNDLED
            private set

        /**
         * The address for a start after [attempt] failed ones. A wrong address on the server
         * must not silence the radio: after three tries every other pair of attempts
         * (3, 4, 7, 8, ...) goes to the bundled ones.
         */
        fun url(stream: LiveStream, attempt: Int, server: StreamAddresses = shared): String {
            val usesBundled = attempt >= 3 && ((attempt - 3) / 2) % 2 == 0
            return (if (usesBundled) BUNDLED else server).url(stream)
        }

        /** `null` for an answer that can't be the addresses: both are needed, over HTTPS. */
        fun parseOrNull(text: String): StreamAddresses? =
            runCatching { ScheduleStore.json.decodeFromString(serializer(), text) }.getOrNull()
                ?.takeIf { addresses -> listOf(addresses.mp3, addresses.aac).all { it.toHttpUrlOrNull()?.isHttps == true } }

        fun load(context: Context) {
            shared = runCatching { cacheFile(context).readText() }.getOrNull()?.let(::parseOrNull) ?: BUNDLED
        }

        private fun cacheFile(context: Context) = File(context.cacheDir, "streams-web.json")

        private var nextFetch: Instant = Instant.MIN

        /** Asks the server, at most every 15 minutes; on failure the addresses stay as they were. */
        suspend fun refresh(context: Context, now: Instant = Instant.now(), fetch: suspend () -> String) {
            if (now < nextFetch) return
            // Offline: tried again in a minute.
            nextFetch = now.plusSeconds(60)
            val text = try {
                fetch()
            } catch (e: CancellationException) {
                throw e
            } catch (_: Exception) {
                return
            }
            val fetched = parseOrNull(text) ?: return
            nextFetch = now.plusSeconds(15 * 60)
            withContext(Dispatchers.IO) { runCatching { cacheFile(context).writeText(text) } }
            shared = fetched
        }
    }
}
