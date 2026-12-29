package cz.slowdownradijo.app

import android.app.Application
import android.content.ContentResolver
import android.net.Uri
import cz.slowdownradijo.app.data.NowPlayingTrack
import cz.slowdownradijo.app.data.RemoteHistoryService
import cz.slowdownradijo.app.data.ScheduleStore
import cz.slowdownradijo.app.data.SharedImages
import cz.slowdownradijo.app.data.Show
import cz.slowdownradijo.app.data.WebScheduleService
import cz.slowdownradijo.app.home.NowPlayingModel
import cz.slowdownradijo.app.l10n.LanguageStore
import cz.slowdownradijo.app.l10n.inLanguage
import cz.slowdownradijo.app.player.IcyMetadataPoller
import cz.slowdownradijo.app.player.PlaybackState
import cz.slowdownradijo.app.player.RadioEngine
import cz.slowdownradijo.app.analytics.Analytics
import cz.slowdownradijo.app.analytics.AnalyticsEvent
import cz.slowdownradijo.app.analytics.AudioOutput
import cz.slowdownradijo.app.analytics.PlaybackAnalytics
import cz.slowdownradijo.app.analytics.PostHogSink
import cz.slowdownradijo.app.news.NewsService
import cz.slowdownradijo.app.news.NewsStore
import cz.slowdownradijo.app.feedback.FeedbackForm
import cz.slowdownradijo.app.feedback.FeedbackService
import cz.slowdownradijo.app.player.StopReason
import cz.slowdownradijo.app.message.VoiceMessage
import cz.slowdownradijo.app.message.VoiceMessageUploader
import cz.slowdownradijo.app.stats.ListeningStatsStore
import cz.slowdownradijo.app.stats.ListeningTracker
import cz.slowdownradijo.app.stats.SupabaseStatsApi
import cz.slowdownradijo.app.account.AccountService
import cz.slowdownradijo.app.account.SupabaseSessionProvider
import cz.slowdownradijo.app.account.createAppSupabase
import cz.slowdownradijo.app.reminders.ShowReminders
import io.github.jan.supabase.postgrest.postgrest
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.onEach
import androidx.compose.material.icons.rounded.Star
import kotlinx.coroutines.flow.launchIn
import cz.slowdownradijo.app.widget.WidgetUpdates
import kotlinx.coroutines.launch
import okhttp3.OkHttpClient
import java.io.File
import java.time.Duration
import java.time.Instant

/** The app's long-lived objects, shared by the UI and [cz.slowdownradijo.app.player.PlaybackService]. */
class SlowDownApp : Application() {
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    override fun onCreate() {
        super.onCreate()
        cz.slowdownradijo.app.data.Reruns.load(this)
        cz.slowdownradijo.app.player.StreamAddresses.load(this)
    }

    val http: OkHttpClient by lazy {
        OkHttpClient.Builder().callTimeout(Duration.ofSeconds(20)).build()
    }

    val language by lazy { LanguageStore(this) }
    val settings by lazy { AppSettings(this) }
    val reminders by lazy { ShowReminders(this, schedule) }
    val radioAlarm by lazy { cz.slowdownradijo.app.alarm.RadioAlarm(this, scope) }

    val schedule by lazy { ScheduleStore(ScheduleStore.bundled(this), File(cacheDir, "schedule-web.json")) }
    /** Texts for the show pages and host profiles (1.5, `hosts.json`). */
    val showInfo by lazy { cz.slowdownradijo.app.data.ShowInfo.bundled(this) }
    private val webSchedule by lazy { WebScheduleService(http) }
    private val remoteHistory by lazy { RemoteHistoryService(http) }
    /** Songs recognised in the broadcast (1.8). */
    val tracklists by lazy { cz.slowdownradijo.app.data.TracklistService(http) }

    /** Today's recognised songs; tried again twice when it fails. */
    suspend fun todayTracks(): List<cz.slowdownradijo.app.data.RecognizedTrack>? {
        val zone = cz.slowdownradijo.app.data.ScheduleStore.STATION_ZONE
        repeat(3) { attempt ->
            if (attempt > 0) kotlinx.coroutines.delay(20_000)
            try {
                return tracklists.tracksSince(java.time.LocalDate.now(zone).atStartOfDay(zone).toInstant())
            } catch (e: kotlinx.coroutines.CancellationException) {
                throw e
            } catch (_: Exception) {
            }
        }
        return null
    }

    val radio by lazy { RadioEngine(this, scope, quality = { settings.streamQuality.value }) }
    val icy by lazy { IcyMetadataPoller(http.newBuilder().callTimeout(Duration.ofSeconds(10)).build()) }

    val nowPlaying by lazy {
        NowPlayingModel(
            schedule = schedule,
            scope = scope,
            latestLogged = {
                remoteHistory.fetchPage(before = null, windowStart = Instant.now().minus(Duration.ofHours(3)), limit = 1)
                    .firstOrNull()?.let { NowPlayingTrack(it.artist, it.title) to it.playedAt }
            },
            recognized = {
                // In front, or playing (a foreground service).
                val process = android.app.ActivityManager.RunningAppProcessInfo().also(android.app.ActivityManager::getMyMemoryState)
                val used = process.importance <= android.app.ActivityManager.RunningAppProcessInfo.IMPORTANCE_VISIBLE
                if (used || radio.state.value == PlaybackState.Playing) tracklists.latest() else null
            },
            songsOf = { showId, startsAt -> tracklists.songs(showId, startsAt) },
            publish = { title, subtitle, show -> radio.updateNowPlaying(title, subtitle, artworkUri(show)) },
            hostedByKicker = { inLanguage(language.language.value).getString(R.string.hostedByKicker) },
        )
    }

    /** Accounts, the chat and the stats session (see account/SupabaseSession.kt). */
    val supabase by lazy { createAppSupabase(this) }
    val sessions by lazy { SupabaseSessionProvider(supabase, getSharedPreferences("stats-session", MODE_PRIVATE)) }
    val account: AccountService by lazy {
        AccountService(supabase, sessions, scope).also {
            it.onSigningOut = { savedSongs.syncBeforeSignOut() }
            it.onSignedOut = { deleted -> if (deleted) savedSongs.deleteAll() else savedSongs.signedOut() }
        }
    }
    /** "Uložené skladby" (1.8): the heart beside a song. */
    val savedSongs: cz.slowdownradijo.app.data.SavedSongsStore by lazy {
        cz.slowdownradijo.app.data.SavedSongsStore(
            File(filesDir, "saved-songs.json"), scope,
            isSignedIn = { account.isRegistered },
            send = { changes ->
                supabase.postgrest.rpc("sync_saved_songs", kotlinx.serialization.json.buildJsonObject { put("p_changes", changes) }).data
            },
        )
    }
    /** The superadmin's "Správa chatu" (Profil). */
    val chatAdmin by lazy { cz.slowdownradijo.app.chat.ChatAdmin(supabase) }
    /** The contest on the home screen (028_contests.sql). */
    val contests by lazy {
        cz.slowdownradijo.app.contests.ContestService(supabase, sessions, getSharedPreferences("contests", MODE_PRIVATE), { analytics }, scope)
    }
    /** Profil ▸ Správa ▸ Soutěže for admins and the superadmin. */
    val contestAdmin by lazy { cz.slowdownradijo.app.contests.ContestAdmin(supabase, contests) { analytics } }
    /** "Hraje na tvém Macu · Pustit tady" (1.6): the account's other devices. */
    val listeningDevices by lazy {
        cz.slowdownradijo.app.player.ListeningDevices(
            supabase, account, radio, getSharedPreferences("listening", MODE_PRIVATE),
            kind = if (resources.configuration.smallestScreenWidthDp >= 600) "android_tablet" else "android_phone",
            track = { analytics.track(it) }, scope = scope,
        )
    }
    /** The listeners' chat; follows new messages while the app is in front. */
    val chat by lazy { cz.slowdownradijo.app.chat.ChatService(supabase, account, getSharedPreferences("chat", MODE_PRIVATE), scope) }
    /** Síň slávy (1.7): winners, the listener's awards, the congratulation sheet. */
    val hallOfFame by lazy { cz.slowdownradijo.app.hof.HallOfFameService(supabase, account, getSharedPreferences("hof", MODE_PRIVATE), scope) }

    private val statsApi by lazy { SupabaseStatsApi(http, sessions) }
    val tracker by lazy {
        ListeningTracker(
            api = statsApi,
            prefs = getSharedPreferences("stats", MODE_PRIVATE),
            scope = scope,
            isEnabled = { settings.statsEnabled.value },
            // Credit the show on air at each tick.
            showProvider = { schedule.currentShow()?.id },
            // Which stream plays and the quality setting, server totals only (027).
            streamProvider = { radio.currentStream?.id to radio.streamQuality.id },
            appVersion = "${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE}) android",
        )
    }
    /** How many listen now (1.8), for admins. */
    val liveListeners by lazy { cz.slowdownradijo.app.stats.LiveListeners.from { supabase } }
    val stats by lazy {
        ListeningStatsStore(
            statsApi, tracker, schedule, getSharedPreferences("stats", MODE_PRIVATE), scope,
            isEnabled = { settings.statsEnabled.value },
            // A sign-in that switches to another account reloads the numbers.
            accountUserId = account.state.map { state ->
                when (state) {
                    is AccountService.State.SignedIn -> state.me?.userId
                    is AccountService.State.Anonymous -> state.me.userId
                    else -> null
                }
            },
        )
    }

    val voiceMessage by lazy {
        VoiceMessage(this, scope, VoiceMessageUploader(http.newBuilder().callTimeout(Duration.ofSeconds(60)).build()),
            pauseRadio = { radio.pause(StopReason.VOICE_MESSAGE) },
            account = {
                (account.state.value as? cz.slowdownradijo.app.account.AccountService.State.SignedIn)?.let { signedIn ->
                    FeedbackForm.Account(signedIn.email) { sessions.accessToken(createAnonymous = false) }
                }
            },
            onSent = { success, seconds, email ->
                analytics.track(AnalyticsEvent.MessageSent(success, seconds, email))
                // "Hlasové vzkazy" on the Profil dashboard.
                if (success) scope.launch { account.countVoiceMessage() }
            })
    }

    val news by lazy { NewsStore(this, NewsService(http)) }
    val feedback by lazy {
        FeedbackForm(
            FeedbackService(http),
            account = {
                (account.state.value as? cz.slowdownradijo.app.account.AccountService.State.SignedIn)?.let { signedIn ->
                    FeedbackForm.Account(signedIn.email) { sessions.accessToken(createAnonymous = false) }
                }
            },
        ) { success, email -> analytics.track(AnalyticsEvent.FeedbackSent(success, email)) }
    }

    val analytics by lazy { Analytics(this, PostHogSink(http), scope, language = { language.language.value.code }) }
    private val playbackAnalytics by lazy {
        PlaybackAnalytics(radio, analytics, getSharedPreferences("analytics", MODE_PRIVATE),
            currentShowId = { schedule.currentShow()?.id }, output = { AudioOutput.kind(this) },
            onListened = { reviewPrompt.addListening(it) })
    }

    val audioOutput by lazy { cz.slowdownradijo.app.player.AudioOutputWatcher(this) }
    val reviewPrompt by lazy { cz.slowdownradijo.app.review.ReviewPrompt(this) }

    /** The songs before [current] in the show on air, for the swipe on the song line. */
    suspend fun earlierSongs(current: NowPlayingTrack, showStart: Instant?): List<cz.slowdownradijo.app.data.RecentSong> =
        cz.slowdownradijo.app.data.RecentSongs.load(remoteHistory, current, showStart, schedule.days.value.flatMap { it.shows })

    private var started = false

    /** The song and show polling, from when the UI first shows. */
    fun startNowPlaying() {
        if (started) return
        started = true
        account.start()
        // Analytics and the welcome toast after signing in (Figma Profil M9).
        account.events.onEach { event ->
            when (event) {
                is AccountService.Event.Registered -> {
                    analytics.track(AnalyticsEvent.AccountRegistered(event.method?.name?.lowercase() ?: "unknown", event.source, event.hadNickname))
                    cz.slowdownradijo.app.ui.components.ToastCenter.show(cz.slowdownradijo.app.ui.components.ToastCenter.Toast(
                        androidx.compose.material.icons.Icons.Rounded.Star,
                        inLanguage(language.language.value).getString(if (event.hadNickname) R.string.welcomeSlowriderNickname else R.string.welcomeSlowrider),
                    ))
                }
                is AccountService.Event.SignedInExisting ->
                    analytics.track(AnalyticsEvent.AccountSignedIn(event.method?.name?.lowercase() ?: "unknown", event.source))
            }
        }.launchIn(scope)
        // The account's saved songs, and those saved before signing in go to it.
        account.state.map { it is AccountService.State.SignedIn }.distinctUntilChanged()
            .onEach { if (it) savedSongs.scheduleSync() }.launchIn(scope)
        analytics.start()
        playbackAnalytics.start(scope)
        listeningDevices.start()
        scope.launch {
            while (true) {
                kotlinx.coroutines.delay(60_000)
                playbackAnalytics.save()
            }
        }
        scope.launch { language.language.drop(1).collect { analytics.track(AnalyticsEvent.LanguageChanged(it.code)) } }
        // Headphones, speakers and cars coming and going (`output_changed`).
        scope.launch {
            var last = audioOutput.output.value.kind
            audioOutput.output.collect {
                if (it.kind != last) analytics.track(AnalyticsEvent.OutputChanged(last, it.kind, radio.state.value == PlaybackState.Playing))
                last = it.kind
            }
        }
        icy.start(scope)
        nowPlaying.start(icy.track) {
            schedule.refresh(webSchedule::fetch)
            cz.slowdownradijo.app.data.Reruns.refresh(this, fetch = tracklists::rerunRules)
            cz.slowdownradijo.app.player.StreamAddresses.refresh(this, fetch = tracklists::streamAddresses)
        }
        // The lock screen's "Moderuje" follows the app's language.
        scope.launch { language.language.drop(1).collect { nowPlaying.publishNowPlaying() } }
        // Listening stats: every way of playing goes through the engine's state.
        scope.launch { radio.state.collect { tracker.update(isPlaying = it == PlaybackState.Playing) } }
        scope.launch { stats.refreshAll() }
        hallOfFame.start()
        scope.launch { hallOfFame.refresh() }
        // A new post on the web since the last launch.
        scope.launch { news.checkForNewPost(language.language.value, reminders.notificationsAllowed()) }
        // The widget follows the show on air and the verified song while the app runs.
        scope.launch {
            nowPlaying.onAir.map { it.show?.id to it.verifiedTrack }.distinctUntilChanged().drop(1).collect {
                runCatching { WidgetUpdates.updateIfPlaced(this@SlowDownApp) }
            }
        }
        // Reminders follow the week as the web has it.
        reminders.reschedule()
        scope.launch { schedule.days.drop(1).collect { reminders.reschedule() } }
    }

    /** The show's bundled photo, else its photo on the web. */
    fun artworkUri(show: Show?): Uri? {
        SharedImages.drawable(show?.artworkName)?.let { id ->
            return Uri.Builder().scheme(ContentResolver.SCHEME_ANDROID_RESOURCE)
                .authority(packageName)
                .appendPath(resources.getResourceTypeName(id))
                .appendPath(resources.getResourceEntryName(id))
                .build()
        }
        return show?.imageURL?.let(Uri::parse)
    }
}

val android.content.Context.app get() = applicationContext as SlowDownApp
