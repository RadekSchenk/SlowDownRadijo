package cz.slowdownradijo.app.stats

import cz.slowdownradijo.app.account.AccountService
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.postgrest.postgrest
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import java.time.Duration
import java.time.Instant
import java.time.OffsetDateTime

/**
 * How many people listen in the apps right now (1.8), for admins and the superadmin
 * only: the card at the top of Statistiky and the number on the home page. The server
 * counts and checks who asks (040_live_listeners.sql). As `LiveListeners.swift`.
 */
class LiveListeners(private val fetch: suspend () -> String, private val now: () -> Instant = Instant::now) {
    @Serializable
    data class Snapshot(
        val total: Int,
        val ios: Int,
        val android: Int,
        val mac: Int,
        /** The whole station with the web and other players (play.cz), and when it was read. */
        val station: Int? = null,
        @SerialName("station_at") val stationAtText: String? = null,
    ) {
        val stationAt: Instant? get() = stationAtText?.let { runCatching { OffsetDateTime.parse(it).toInstant() }.getOrNull() }
    }

    private val _snapshot = MutableStateFlow<Snapshot?>(null)
    /** `null` before the first answer and when the last one is too old. */
    val snapshot: StateFlow<Snapshot?> = _snapshot.asStateFlow()

    private var lastAnswer = Instant.EPOCH

    /** Asks every 30 s until cancelled. */
    suspend fun follow() {
        while (true) {
            refresh()
            delay(REFRESH_GAP)
        }
    }

    suspend fun refresh() {
        try {
            _snapshot.value = json.decodeFromString<Snapshot>(fetch())
            lastAnswer = now()
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            // Without an answer for long the number is no longer "now".
            if (Duration.between(lastAnswer, now()) > MAX_AGE) _snapshot.value = null
        }
    }

    companion object {
        private const val REFRESH_GAP = 30_000L
        private val MAX_AGE = Duration.ofMinutes(3)
        private val json = Json { ignoreUnknownKeys = true }

        /** The number from the server; it refuses anyone but admins. */
        fun from(supabase: () -> SupabaseClient) = LiveListeners({ supabase().postgrest.rpc("live_listeners").data })

        fun canSee(state: AccountService.State): Boolean {
            val me = (state as? AccountService.State.SignedIn)?.me ?: return false
            return me.isAdmin || me.isSuperadmin
        }
    }
}
