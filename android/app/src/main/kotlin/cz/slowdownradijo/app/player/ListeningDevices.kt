package cz.slowdownradijo.app.player

import android.content.SharedPreferences
import android.util.Log
import cz.slowdownradijo.app.account.AccountService
import cz.slowdownradijo.app.analytics.AnalyticsEvent
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.realtime.PresenceAction
import io.github.jan.supabase.realtime.RealtimeChannel
import io.github.jan.supabase.realtime.broadcast
import io.github.jan.supabase.realtime.broadcastFlow
import io.github.jan.supabase.realtime.channel
import io.github.jan.supabase.realtime.realtime
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.jsonPrimitive
import java.util.UUID

/**
 * "Hraje na tvém Macu · Pustit tady" (1.6), as `ListeningDevicesService.swift`:
 * the listener's devices with the same account (Android, iPhone, iPad, Mac)
 * see each other, and one account plays on one device at a time.
 *
 * Each device joins the private Realtime channel `listening:<user id>`
 * (035_listening_devices.sql) and shows itself with Presence: what it is and,
 * while the radio plays, since when. Nothing is stored anywhere. When a device
 * sees another one that started playing after it did, it pauses
 * ([StopReason.OTHER_DEVICE]).
 *
 * Joined while the app is in front or the radio plays (the playback service
 * keeps the process alive); signed-in accounts only.
 *
 * The channel has to stay joined for hours while the radio plays in the
 * background, so when it drops (no network, an expired access token) it joins
 * again with a fresh session. `adb logcat -s Listening` shows what happens.
 */
class ListeningDevices(
    private val supabase: SupabaseClient,
    private val account: AccountService,
    private val radio: RadioEngine,
    prefs: SharedPreferences,
    /** android_phone or android_tablet. */
    val kind: String,
    private val track: (AnalyticsEvent) -> Unit,
    private val scope: CoroutineScope,
) {
    /** What a device shows of itself; the same JSON on iOS. */
    data class Device(val deviceId: String, val kind: String, val playingSince: Double?)

    private val _otherPlaying = MutableStateFlow<Device?>(null)
    /** Another device of the account that plays now (the latest to start). */
    val otherPlaying: StateFlow<Device?> = _otherPlaying.asStateFlow()

    val deviceId: String = prefs.getString(KEY, null) ?: UUID.randomUUID().toString().lowercase().also {
        prefs.edit().putString(KEY, it).apply()
    }

    private var channel: RealtimeChannel? = null
    private var channelUserId: String? = null
    private var joined = false
    private var presenceJob: Job? = null
    /**
     * The other devices by presence key, with the server's ref of the entry:
     * an update arrives as a new entry plus the old one leaving, and only the
     * old one may be removed.
     */
    private val others = mutableMapOf<String, Pair<String, Device>>()
    private var takeOverJob: Job? = null
    /** The start last announced with `take_over`. */
    private var announcedSince: Double? = null
    private var playingSince: Double? = null
    private var inForeground = false
    private var started = false
    private var statusJob: Job? = null
    private var retryJob: Job? = null

    fun start() {
        if (started) return
        started = true
        radio.isPlayingElsewhere = { _otherPlaying.value != null }
        radio.onPlayRequested = { trigger -> playRequested(trigger) }
        scope.launch {
            radio.state.map { it == PlaybackState.Playing || it == PlaybackState.Connecting }
                .distinctUntilChanged()
                .collect { playingChanged(it) }
        }
        scope.launch { account.state.collect { update() } }
    }

    fun setForeground(foreground: Boolean) {
        inForeground = foreground
        update()
        // Back in front with a channel that dropped meanwhile.
        val channel = channel
        if (foreground && channel != null && joined && channel.status.value != RealtimeChannel.Status.SUBSCRIBED) {
            Log.i(TAG, "channel ${channel.status.value} on return, joining again")
            channelDropped(channel)
        }
    }

    private val isPlayingHere: Boolean
        get() = radio.state.value == PlaybackState.Playing || radio.state.value == PlaybackState.Connecting

    private fun now() = System.currentTimeMillis() / 1000.0

    /** Just before the player starts: the new start time is in place when [playingChanged] shows it. */
    private fun playRequested(trigger: PlayTrigger) {
        _otherPlaying.value?.let { other ->
            track(AnalyticsEvent.PlaybackHandoff(other.kind, kind, if (trigger == PlayTrigger.HANDOFF) "banner" else "play"))
        }
        playingSince = now()
        // Already connecting (a second press): no state change follows.
        if (isPlayingHere) sendPresence()
    }

    private fun playingChanged(isOn: Boolean) {
        // A short interruption (a call) keeps the start: ExoPlayer resumes by itself.
        if (!isOn && !radio.wantsToPlay) playingSince = null
        // Reconnects don't go through play: still the same start.
        if (isOn && playingSince == null) playingSince = now()
        Log.i(TAG, "radio here ${if (isOn) "on" else "off"} since $playingSince")
        update()
        sendPresence()
    }

    // The channel

    private fun update() {
        val userId = signedInUserId()
        val wanted = userId != null && (inForeground || isPlayingHere || radio.wantsToPlay)
        if (wanted && userId != null) {
            if (channelUserId != userId) connect(userId)
        } else if (channel != null) {
            disconnect()
        }
    }

    private fun signedInUserId(): String? {
        if (account.state.value !is AccountService.State.SignedIn) return null
        val user = supabase.auth.currentUserOrNull() ?: return null
        return if (user.isAnonymous == true) null else user.id
    }

    private fun connect(userId: String) {
        disconnect()
        channelUserId = userId
        val channel = supabase.channel("listening:$userId") {
            isPrivate = true
            presence { key = deviceId }
        }
        this.channel = channel
        Log.i(TAG, "joining as $kind $deviceId")
        presenceJob = scope.launch {
            channel.presenceChangeFlow().collect { apply(it) }
        }
        // The quick way: a device that starts says so straight away, so the
        // one playing goes quiet even before Presence catches up.
        takeOverJob = scope.launch {
            channel.broadcastFlow<JsonObject>("take_over").collect { payload ->
                val id = payload["device_id"]?.jsonPrimitive?.contentOrNull ?: return@collect
                val since = (payload["playing_since"] as? JsonPrimitive)?.doubleOrNull ?: return@collect
                takeOverReceived(id, since)
            }
        }
        scope.launch {
            // A fresh session first: an expired access token can't join a private channel.
            runCatching { supabase.auth.currentSessionOrNull()?.let { if (it.expiresAt.epochSeconds < now() + 60) supabase.auth.refreshCurrentSession() } }
            runCatching { channel.subscribe(blockUntilSubscribed = true) }
                .onSuccess {
                    if (this@ListeningDevices.channel === channel) {
                        Log.i(TAG, "joined")
                        joined = true
                        sendPresence()
                        watchStatus(channel)
                    }
                }
                .onFailure { error ->
                    if (this@ListeningDevices.channel === channel) {
                        Log.w(TAG, "join failed: $error")
                        channelDropped(channel)
                    }
                }
        }
    }

    /** A joined channel that leaves on its own (the server closed it, the socket dropped) is joined again. */
    private fun watchStatus(channel: RealtimeChannel) {
        statusJob?.cancel()
        statusJob = scope.launch {
            channel.status.first { it == RealtimeChannel.Status.UNSUBSCRIBED }
            if (this@ListeningDevices.channel === channel) {
                Log.w(TAG, "channel dropped")
                channelDropped(channel)
            }
        }
    }

    /** Forget the channel and, after a pause, join again if still wanted. */
    private fun channelDropped(channel: RealtimeChannel) {
        if (this.channel !== channel) return
        disconnect()
        retryJob?.cancel()
        retryJob = scope.launch {
            delay(3_000)
            update()
        }
    }

    private fun takeOverReceived(id: String, since: Double) {
        Log.i(TAG, "take_over from $id since $since, mine $playingSince")
        val mine = playingSince ?: return
        if (id != deviceId && (isPlayingHere || radio.wantsToPlay) && since > mine) radio.pause(StopReason.OTHER_DEVICE)
    }

    private fun disconnect() {
        takeOverJob?.cancel()
        takeOverJob = null
        announcedSince = null
        presenceJob?.cancel()
        presenceJob = null
        statusJob?.cancel()
        statusJob = null
        others.clear()
        _otherPlaying.value = null
        channelUserId = null
        joined = false
        val old = channel ?: return
        channel = null
        scope.launch { runCatching { old.unsubscribe(); supabase.realtime.removeChannel(old) } }
    }

    private fun sendPresence() {
        val channel = channel ?: return
        if (!joined) return
        val since = if (isPlayingHere || radio.wantsToPlay) playingSince else null
        val state = buildJsonObject {
            put("device_id", JsonPrimitive(deviceId))
            put("kind", JsonPrimitive(kind))
            put("playing_since", since?.let { JsonPrimitive(it) } ?: JsonNull)
        }
        scope.launch { runCatching { channel.track(state) } }
        Log.i(TAG, "tracking since $since")
        if (since != null && since != announcedSince) {
            announcedSince = since
            Log.i(TAG, "announcing take_over")
            val message = buildJsonObject {
                put("device_id", JsonPrimitive(deviceId))
                put("playing_since", JsonPrimitive(since))
            }
            scope.launch { runCatching { channel.broadcast("take_over", message) } }
        }
    }

    private fun apply(action: PresenceAction) {
        action.leaves.forEach { (key, presence) ->
            if (others[key]?.first == presence.presenceRef) others.remove(key)
        }
        action.joins.forEach { (key, presence) ->
            if (key == deviceId) return@forEach
            val state = presence.state
            val id = state["device_id"]?.jsonPrimitive?.contentOrNull ?: return@forEach
            val kind = state["kind"]?.jsonPrimitive?.contentOrNull ?: return@forEach
            val since = (state["playing_since"] as? JsonPrimitive)?.doubleOrNull
            others[key] = presence.presenceRef to Device(id, kind, since)
        }
        val latest = others.values.map { it.second }.filter { it.playingSince != null }.maxByOrNull { it.playingSince ?: 0.0 }
        _otherPlaying.value = latest

        // One account, one device: whoever started last plays.
        val mine = playingSince
        val since = latest?.playingSince
        if (since != null && mine != null && since > mine && (isPlayingHere || radio.wantsToPlay)) {
            Log.i(TAG, "pausing: ${latest.kind} started later")
            radio.pause(StopReason.OTHER_DEVICE)
        }
    }

    private companion object {
        const val KEY = "deviceId"
        const val TAG = "Listening"
    }
}
