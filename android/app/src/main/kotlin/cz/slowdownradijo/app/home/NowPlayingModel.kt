package cz.slowdownradijo.app.home

import cz.slowdownradijo.app.data.NowPlayingTrack
import cz.slowdownradijo.app.data.RecentSong
import cz.slowdownradijo.app.data.Airing
import cz.slowdownradijo.app.data.RecognizedTrack
import cz.slowdownradijo.app.data.Reruns
import cz.slowdownradijo.app.data.TracklistSong
import cz.slowdownradijo.app.data.ScheduleStore
import cz.slowdownradijo.app.data.Show
import cz.slowdownradijo.app.data.SongLine
import cz.slowdownradijo.app.data.TrackTrust
import cz.slowdownradijo.app.data.Tracklist
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import java.time.Duration
import java.time.Instant

/** What the home header shows about what's on air. */
data class OnAir(
    val show: Show? = null,
    /** 0…1 of the show's block. */
    val progress: Double = 0.0,
    /** When the show ends, for the countdown and "end of show" sleep timer. */
    val showEnd: Instant? = null,
    /** When it began (yesterday for one that started before midnight). */
    val showStart: Instant? = null,
    /** The song playing: recognised in the broadcast (1.8), or the stream's while [TrackTrust] vouches for it. */
    val verifiedTrack: NowPlayingTrack? = null,
    /** What the header shows: [verifiedTrack], or the last song recognised in the show, and the ones before it. */
    val songLine: SongLine? = verifiedTrack?.let { SongLine(RecentSong(it.artist, it.title, Instant.EPOCH)) },
    /** Whether [show] is a premiere or a rerun, by its slot (1.8). */
    val airing: Airing? = null,
    /** The show repeats the episode that was first on then; `null` until enough songs heard say so. */
    val rerunOf: Instant? = null,
)

/**
 * The show on air and the song playing, as `NowPlayingViewModel.swift`:
 * the show from the programme every 20 s, the song from the stream's
 * metadata shown only when [TrackTrust] is sure it is a real song playing
 * now. A title we watched change is dated by that change; the first one
 * after launch waits for the server log (`played_tracks`) to say when it
 * started, asked at most once a minute.
 *
 * Songs recognised in the broadcast ([recognized]) go before the stream's.
 *
 * [publish] gets the notification's and lock screen's title and subtitle.
 */
class NowPlayingModel(
    private val schedule: ScheduleStore,
    private val scope: CoroutineScope,
    /** The server's latest logged song in the last three hours, if any. */
    private val latestLogged: suspend () -> Pair<NowPlayingTrack, Instant>?,
    /** The last songs recognised in the broadcast, newest first; `null` when nobody sees or hears them. */
    private val recognized: suspend () -> List<RecognizedTrack>? = { null },
    /** One broadcast's songs, to compare a rerun with its premiere. */
    private val songsOf: suspend (showId: String, startsAt: Instant) -> List<TracklistSong> = { _, _ -> emptyList() },
    private val rules: () -> Reruns = { Reruns.shared },
    private val publish: (title: String, subtitle: String, show: Show?) -> Unit = { _, _, _ -> },
    private val hostedByKicker: () -> String = { "Moderuje" },
    private val now: () -> Instant = Instant::now,
) {
    private val _onAir = MutableStateFlow(OnAir())
    val onAir: StateFlow<OnAir> = _onAir.asStateFlow()

    var track: NowPlayingTrack? = null
        private set
    private var trackConfirmedStart: Instant? = null
    private var lastServerCheck: Instant = Instant.EPOCH
    private var serverCheck: Job? = null
    private var heard: List<RecognizedTrack> = emptyList()
    private var heardAt: Instant = Instant.EPOCH
    private var heardJob: Job? = null
    /** The airing whose premiere's songs are in [premiereSongs]. */
    private var rerunStart: Instant? = null
    private var premiereSongs: Set<String>? = null
    private var premiereFetchedAt: Instant = Instant.EPOCH

    /** Ticks every 20 s (and when the week changes); [refreshSchedule] runs on each tick. */
    fun start(trackFlow: StateFlow<NowPlayingTrack?>, refreshSchedule: suspend () -> Unit) {
        scope.launch { trackFlow.collect { onTrack(it) } }
        scope.launch { schedule.days.drop(1).collect { update() } }
        scope.launch {
            while (isActive) {
                update()
                refreshRecognized()
                refreshSchedule()
                delay(TICK.toMillis())
            }
        }
    }

    fun onTrack(newTrack: NowPlayingTrack?) {
        if (newTrack == track) return
        // A change we watched dates the new title; the first after launch
        // could have been there an hour, so it waits for the server log.
        trackConfirmedStart = if (track != null && newTrack != null) now() else null
        serverCheck?.cancel()
        lastServerCheck = Instant.EPOCH
        track = newTrack
        update()
    }

    fun update() {
        val at = now()
        val show = schedule.currentShow(at)
        val start = show?.let { schedule.startDate(it, at) }?.let { if (it.isAfter(at)) it.minus(Duration.ofDays(1)) else it }
        // What was heard goes before what the stream says.
        var line = if (show != null && start != null) Tracklist.songLine(heard, show.id, start, at) else null
        val verified = line?.takeIf { it.isPlaying }?.song?.track ?: verifiedTrack(at, show)?.also { song ->
            val earlier = line?.let { listOf(it.song) + it.earlier.orEmpty() }?.filterNot { TrackTrust.matches(song, it.artist, it.title) }
            line = SongLine(RecentSong(song.artist, song.title, trackConfirmedStart ?: at), true, earlier)
        }
        val next = OnAir(
            show = show,
            progress = show?.let { schedule.progress(it, at) } ?: 0.0,
            showEnd = show?.let { schedule.endDate(it, at) },
            showStart = start,
            verifiedTrack = verified,
            songLine = line,
            airing = if (show != null && start != null) rules().airing(show.id, start) else null,
            rerunOf = rerunOf(show, start, at),
        )
        val changed = next.show != _onAir.value.show || next.verifiedTrack != _onAir.value.verifiedTrack
        _onAir.value = next
        if (changed) publishNowPlaying()
    }

    /** Compares the songs heard in a rerun with those of its premiere. */
    private fun rerunOf(show: Show?, start: Instant?, at: Instant): Instant? {
        val premiere = if (show != null && start != null) rules().premiere(show.id, start) else null
        if (show == null || premiere == null) {
            rerunStart = null
            return null
        }
        if (rerunStart != start) {
            rerunStart = start
            premiereSongs = null
            premiereFetchedAt = Instant.EPOCH
        } else {
            _onAir.value.rerunOf?.let { return it }
        }
        val songs = premiereSongs
        if (songs == null) {
            if (Duration.between(premiereFetchedAt, at) < SERVER_CHECK_INTERVAL) return null
            premiereFetchedAt = at
            scope.launch {
                val loaded = try {
                    songsOf(show.id, premiere)
                } catch (e: CancellationException) {
                    throw e
                } catch (_: Exception) {
                    return@launch
                }
                if (rerunStart != start) return@launch
                premiereSongs = loaded.map { Tracklist.key(it.artist, it.title) }.toSet()
                update()
            }
            return null
        }
        val own = heard.filter { it.showId == show.id && it.startsAt == start }.map { Tracklist.key(it.artist, it.title) }.toSet()
        return premiere.takeIf { Tracklist.isSameEpisode(songs, own) }
    }

    /** Reads the last recognised songs; on failure what was read stays, it ages by itself. */
    fun refreshRecognized() {
        if (Duration.between(heardAt, now()) < RECOGNIZED_INTERVAL) return
        heardAt = now()
        heardJob?.cancel()
        heardJob = scope.launch {
            val songs = try {
                recognized()
            } catch (e: CancellationException) {
                throw e
            } catch (_: Exception) {
                null
            }
            if (songs == null) {
                // Nobody looked, or it failed: the next one needn't wait.
                heardAt = Instant.EPOCH
                return@launch
            }
            heard = songs
            update()
        }
    }

    fun publishNowPlaying() {
        val state = _onAir.value
        val showTitle = state.show?.displayTitle ?: STATION
        val song = state.verifiedTrack
        if (song != null) {
            publish("${song.artist} – ${song.title}", showTitle, state.show)
        } else {
            publish(showTitle, state.show?.hostName?.let { "${hostedByKicker()} $it" } ?: STATION, state.show)
        }
    }

    private fun verifiedTrack(at: Instant, show: Show?): NowPlayingTrack? {
        val track = track ?: return null
        val shows = schedule.days.value.flatMap { it.shows }
        if (!TrackTrust.isRealSong(track, shows)) return null
        val start = trackConfirmedStart
        if (start == null) {
            if (Duration.between(lastServerCheck, at) >= SERVER_CHECK_INTERVAL) checkServerStart(track)
            return null
        }
        val showStart = if (show?.hostName == null) null else schedule.startDate(show, at)
        return if (TrackTrust.isCurrent(start, at, showStart)) track else null
    }

    private fun checkServerStart(track: NowPlayingTrack) {
        lastServerCheck = now()
        serverCheck?.cancel()
        serverCheck = scope.launch {
            val (logged, playedAt) = runCatching { latestLogged() }.getOrNull() ?: return@launch
            if (this@NowPlayingModel.track != track || !TrackTrust.matches(track, logged.artist, logged.title)) return@launch
            trackConfirmedStart = playedAt
            update()
        }
    }

    companion object {
        const val STATION = "Slow Down Rádijo"
        val TICK: Duration = Duration.ofSeconds(20)
        /** Every other tick. */
        val RECOGNIZED_INTERVAL: Duration = Duration.ofSeconds(30)
        val SERVER_CHECK_INTERVAL: Duration = Duration.ofSeconds(60)
    }
}
