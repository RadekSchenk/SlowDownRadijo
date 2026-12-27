package cz.slowdownradijo.app.analytics

import android.content.Context
import android.os.Build
import cz.slowdownradijo.app.BuildConfig
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.time.Instant
import java.util.UUID
import kotlin.math.roundToInt

/** The screens, with the iOS names (`AnalyticsScreen`). */
enum class AnalyticsScreen(val id: String) {
    HOME("home"), MESSAGE("message"), STATS("stats"), PROFILE("profile"), MENU("menu"), SETTINGS("settings"), SHOW_REMINDERS("show_reminders"), NEWS("news"),
    /** Sheets and pages added in 1.3 and 1.4. */
    CHAT("chat"), CONTEST("contest"), RADIO_ALARM("radio_alarm"), FEEDBACK("feedback"),
    /** 1.5: Menu → Jak nás pustit, Menu → O rádiu. */
    LISTEN("listen"), ABOUT("about"),
    /** The Mac app's Program page (docs/mac.md); not used on Android, which shows the programme on home. */
    PROGRAM("program"),
    /** 1.8: Profil → Uložené skladby. */
    SAVED_SONGS("saved_songs"),
}

/** The events, with the iOS names and properties (`AnalyticsEvent` in Analytics.swift). */
sealed class AnalyticsEvent(val name: String, val properties: Map<String, Any>) {
    class AppOpened(kind: String) : AnalyticsEvent("app_opened", mapOf("kind" to kind))
    class ScreenViewed(screen: AnalyticsScreen) : AnalyticsEvent("screen_viewed", mapOf("screen" to screen.id))
    class LanguageChanged(to: String) : AnalyticsEvent("language_changed", mapOf("to" to to))
    /** `stream`: `mp3` / `aac`; `quality`: the setting, `auto` / `high` / `low`. */
    class PlaybackStarted(trigger: String, showId: String?, connectMs: Int?, output: String, stream: String, quality: String) : AnalyticsEvent(
        "playback_started",
        buildMap<String, Any> {
            this["trigger"] = trigger; this["show_id"] = showId ?: "_"; this["output"] = output
            this["stream"] = stream; this["quality"] = quality
            if (connectMs != null) this["connect_ms"] = connectMs
        },
    )
    class PlaybackStopped(seconds: Int, reason: String, showId: String?, reconnects: Int, output: String) : AnalyticsEvent(
        "playback_stopped",
        mapOf("seconds_listened" to rounded(seconds), "end_reason" to reason, "show_id" to (showId ?: "_"), "reconnects" to reconnects, "output" to output),
    )
    class PlaybackFailed(stage: String, showId: String?) : AnalyticsEvent("playback_failed", mapOf("stage" to stage, "show_id" to (showId ?: "_")))
    class SleepTimerSet(option: String) : AnalyticsEvent("sleep_timer_set", mapOf("option" to option))
    class OutputChanged(from: String, to: String, playing: Boolean) : AnalyticsEvent("output_changed", mapOf("from" to from, "to" to to, "playing" to playing))
    class ShowReminderChanged(showId: String, isOn: Boolean, source: String) : AnalyticsEvent("show_reminder_changed", mapOf("show_id" to showId, "on" to isOn, "source" to source))
    class ShowNotificationOpened(showId: String?, listen: Boolean) : AnalyticsEvent("show_notification_opened", mapOf("show_id" to (showId ?: "_"), "listen" to listen))
    class OutputPickerOpened(output: String) : AnalyticsEvent("output_picker_opened", mapOf("output" to output))
    /** [source]: `now_playing` (the home page's header) or `tracklist`. */
    class SpotifyOpened(showId: String?, source: String) : AnalyticsEvent("spotify_opened", mapOf("show_id" to (showId ?: "_"), "source" to source))
    class LinkOpened(target: String) : AnalyticsEvent("link_opened", mapOf("target" to target))
    class StatsOpened(communityUnlocked: Boolean) : AnalyticsEvent("stats_opened", mapOf("community_unlocked" to communityUnlocked))
    /** [email] (1.8): none, typed (written in Vzkaz), account. */
    class MessageSent(success: Boolean, seconds: Int, email: String = "none") : AnalyticsEvent("message_sent", mapOf("success" to success, "duration_s" to rounded(seconds, 5), "email" to email))
    /** [email] (1.5): none, typed (written in the form), account. */
    class FeedbackSent(success: Boolean, email: String = "none") : AnalyticsEvent("feedback_sent", mapOf("success" to success, "email" to email))
    // Chat (1.3). Never the text, the names or who wrote what.
    // [account]: none, anonymous, registered (`AccountService.analyticsAccount`).
    /** [source]: home_section, home_field, invite. */
    class ChatOpened(source: String, account: String) : AnalyticsEvent("chat_opened", mapOf("source" to source, "account" to account))
    /** [kind]: text, emoji, starter; [first]: the listener's first message ever; [isReply]: answers another message (1.4). */
    class ChatMessageSent(kind: String, success: Boolean, first: Boolean, account: String, isReply: Boolean = false) : AnalyticsEvent(
        "chat_message_sent", mapOf("kind" to kind, "success" to success, "first" to first, "account" to account, "is_reply" to isReply),
    )
    /** Started answering a message (1.4). [source]: swipe, menu, accessibility. */
    class ChatReplyStarted(source: String) : AnalyticsEvent("chat_reply_started", mapOf("source" to source))
    /** The listener changed the text of their own message (1.7). Never which message or what it says. */
    class ChatMessageEdited(success: Boolean, account: String) : AnalyticsEvent(
        "chat_message_edited", mapOf("success" to success, "account" to account),
    )
    /** A reaction picked or taken back (1.5). [source]: chip, menu, after_nickname. Never which message or whose. */
    class ChatReaction(emoji: String, added: Boolean, source: String, account: String) : AnalyticsEvent(
        "chat_reaction", mapOf("emoji" to emoji, "added" to added, "source" to source, "account" to account),
    )
    /** A show's page or a host's profile opened (1.5). */
    /** The radio moved to this device while another one of the account played (`playback_handoff`, as iOS). */
    class PlaybackHandoff(from: String, to: String, source: String) : AnalyticsEvent(
        "playback_handoff", mapOf("from" to from, "to" to to, "source" to source),
    )
    /** The other app offered (1.6, `cross_app_promo` as iOS): on a phone, the Mac app's link shared from the Menu. */
    class CrossAppPromo(action: String, target: String, placement: String) : AnalyticsEvent(
        "cross_app_promo", mapOf("action" to action, "target" to target, "placement" to placement),
    )
    class ShowOpened(showId: String) : AnalyticsEvent("show_opened", mapOf("show_id" to showId))
    /** A show's Tracklist (1.8). [source]: home ("Hráli …" under a show that was on), tab. */
    class TracklistOpened(showId: String, source: String) : AnalyticsEvent("tracklist_opened", mapOf("show_id" to showId, "source" to source))
    /** A song of a tracklist opened in Apple Music. */
    class AppleMusicOpened(showId: String?, source: String) : AnalyticsEvent("apple_music_opened", mapOf("show_id" to (showId ?: "_"), "source" to source))
    /** The heart beside a song (1.8). [source]: now_playing, tracklist, saved. Never which song. */
    class SongSaved(showId: String?, source: String) : AnalyticsEvent("song_saved", mapOf("show_id" to (showId ?: "_"), "source" to source))
    class SongUnsaved(showId: String?, source: String) : AnalyticsEvent("song_unsaved", mapOf("show_id" to (showId ?: "_"), "source" to source))
    class HostOpened(hostId: String) : AnalyticsEvent("host_opened", mapOf("host_id" to hostId))
    /** "Tvoje přezdívka" before the first message. */
    class ChatNicknamePromptShown : AnalyticsEvent("chat_nickname_prompt_shown", emptyMap())
    /** [whenSet]: first_message, change. */
    class ChatNicknameSet(whenSet: String) : AnalyticsEvent("chat_nickname_set", mapOf("when" to whenSet))
    /** [reason]: nickname_change, profile_card, profile_empty, chat_existing_account. */
    class RegistrationPromptShown(reason: String) : AnalyticsEvent("registration_prompt_shown", mapOf("reason" to reason))
    /** The anonymous listener became a Slowrider (the key conversion). */
    class AccountRegistered(method: String, source: String, hadNickname: Boolean) : AnalyticsEvent(
        "account_registered", mapOf("method" to method, "source" to source, "had_nickname" to hadNickname),
    )
    /** Signed in to an account that already existed ("Už máš účet?"). */
    class AccountSignedIn(method: String, source: String) : AnalyticsEvent("account_signed_in", mapOf("method" to method, "source" to source))
    class AccountDeleted(registered: Boolean) : AnalyticsEvent("account_deleted", mapOf("registered" to registered))
    class ProfileDashboardViewed(weeksMember: Int) : AnalyticsEvent("profile_dashboard_viewed", mapOf("weeks_member" to weeksMember))
    class AdminInviteCreated(fromProgramme: Boolean) : AnalyticsEvent("admin_invite_created", mapOf("from_programme" to fromProgramme))
    /** [via]: share, copy. */
    class AdminInviteShared(via: String) : AnalyticsEvent("admin_invite_shared", mapOf("via" to via))
    class AdminHostUnlinked : AnalyticsEvent("admin_host_unlinked", emptyMap())
    /** [action]: add, remove. */
    class AdminAdminsChanged(action: String) : AnalyticsEvent("admin_admins_changed", mapOf("action" to action))
    /** [action]: pin, unpin, delete, restore, mute, unmute, block. */
    class ChatModerated(action: String, minutes: Int? = null) : AnalyticsEvent(
        "chat_moderated", buildMap<String, Any> { this["action"] = action; if (minutes != null) this["minutes"] = minutes },
    )
    class ChatReported : AnalyticsEvent("chat_reported", emptyMap())
    class ChatUserHidden : AnalyticsEvent("chat_user_hidden", emptyMap())
    class DjInviteOpened(valid: Boolean?) : AnalyticsEvent("dj_invite_opened", mapOf("valid" to when (valid) { true -> "yes"; false -> "no"; null -> "unknown" }))
    class DjInviteClaimed(success: Boolean) : AnalyticsEvent("dj_invite_claimed", mapOf("success" to success))
    /** Contests (1.3): the home card and the answer. */
    class ContestInfoboxShown(contestId: Long) : AnalyticsEvent("contest_infobox_shown", mapOf("contest_id" to contestId))
    class ContestInfoboxTapped(contestId: Long) : AnalyticsEvent("contest_infobox_tapped", mapOf("contest_id" to contestId))
    class ContestInfoboxDismissed(contestId: Long) : AnalyticsEvent("contest_infobox_dismissed", mapOf("contest_id" to contestId))
    /** [error]: closed, alreadyEntered, answerInvalid, phoneInvalid, accountRequired, offline, other. */
    class ContestEntrySubmitted(contestId: Long, answerType: String, success: Boolean, error: String?) : AnalyticsEvent(
        "contest_entry_submitted",
        buildMap {
            put("contest_id", contestId)
            put("answer_type", answerType)
            put("success", success)
            if (error != null) put("error", error)
        },
    )
    /** Admins (Profil → Správa → Soutěže). */
    class AdminContestCreated(answerType: String, winners: Int) : AnalyticsEvent("admin_contest_created", mapOf("answer_type" to answerType, "winners" to winners))
    class AdminContestEnded : AnalyticsEvent("admin_contest_ended", emptyMap())
    class AdminContestDrawn(replacement: Boolean) : AnalyticsEvent("admin_contest_drawn", mapOf("replacement" to replacement))

    /** "Budík s rádiem" (1.4). `days`: once, weekdays, weekend, daily, custom; `edit`: it was already on. Waking up is `playback_started` with `trigger` = `alarm`. */
    class RadioAlarmSaved(days: String, hour: Int, snoozeMinutes: Int, edit: Boolean) : AnalyticsEvent(
        "radio_alarm_saved", mapOf("days" to days, "hour" to hour, "snooze_min" to snoozeMinutes, "edit" to edit),
    )
    class RadioAlarmTurnedOff : AnalyticsEvent("radio_alarm_turned_off", emptyMap())
    class RadioAlarmTested : AnalyticsEvent("radio_alarm_tested", emptyMap())
    /** `count`: the how-manieth snooze this morning. */
    class RadioAlarmSnoozed(count: Int) : AnalyticsEvent("radio_alarm_snoozed", mapOf("count" to count))
    /** Statistiky 1.4: Týden · Měsíc · Rok (1.7) · Celkem. `ranked`: on that leaderboard. */
    class StatsPeriodChanged(period: String, ranked: Boolean) : AnalyticsEvent("stats_period_changed", mapOf("period" to period, "ranked" to ranked))
    // Síň slávy (1.7, docs/hall-of-fame.md). Never the names.
    /** [source]: stats, profile, chat. */
    class HallOfFameOpened(source: String) : AnalyticsEvent("hall_of_fame_opened", mapOf("source" to source))
    /** A badge's detail (Profil) or sheet (chat); [own]: the listener's own badge. */
    class HallOfFameBadgeOpened(source: String, own: Boolean) : AnalyticsEvent("hall_of_fame_badge_opened", mapOf("source" to source, "own" to own))
    /** [kind]: listener_month, chat_month, listener_year, chat_year; [source]: congrats, profile, chat. */
    class HallOfFameStorySaved(kind: String, source: String) : AnalyticsEvent("hall_of_fame_story_saved", mapOf("kind" to kind, "source" to source))
    class HallOfFameHiddenChanged(hidden: Boolean) : AnalyticsEvent("hall_of_fame_hidden_changed", mapOf("hidden" to hidden))

    companion object {
        fun rounded(seconds: Int, step: Int = 10) = maxOf(0, (seconds.toDouble() / step).roundToInt() * step)
    }
}

/** Sends events to PostHog (EU), as the iOS app does with its SDK. */
interface AnalyticsSink {
    suspend fun send(distinctId: String, events: List<Pair<AnalyticsEvent, Instant>>, properties: Map<String, Any>)
}

/**
 * PostHog's capture API without the SDK: no device details, no person
 * profiles, nothing automatic: only the events the iOS app sends.
 */
class PostHogSink(private val client: OkHttpClient, private val host: String = "https://eu.i.posthog.com") : AnalyticsSink {
    override suspend fun send(distinctId: String, events: List<Pair<AnalyticsEvent, Instant>>, properties: Map<String, Any>) = withContext(Dispatchers.IO) {
        val body = buildJsonObject {
            put("api_key", PROJECT_TOKEN)
            put("batch", buildJsonArray {
                for ((event, at) in events) add(buildJsonObject {
                    put("event", event.name)
                    put("timestamp", at.toString())
                    put("properties", buildJsonObject {
                        put("distinct_id", distinctId)
                        put("\$process_person_profile", false)
                        for ((key, value) in properties + event.properties) put(key, json(value))
                    })
                })
            })
        }
        client.newCall(Request.Builder().url("$host/batch/").post(body.toString().toRequestBody("application/json".toMediaType())).build()).execute().use {
            if (!it.isSuccessful) throw java.io.IOException("posthog ${it.code}")
        }
    }

    private fun json(value: Any): JsonElement = when (value) {
        is Boolean -> JsonPrimitive(value)
        is Number -> JsonPrimitive(value)
        else -> JsonPrimitive(value.toString())
    }

    companion object {
        /** The same project as iOS (a write-only public token). */
        const val PROJECT_TOKEN = "phc_wQbQcZR2RkojLQUaCsokAx6wqnkr7sK5XqH37bKoaPUb"
    }
}

/**
 * Product analytics only after the listener agrees, as `Analytics.swift`:
 * asked from the third launch on the home screen, switchable in Settings;
 * saying no drops what is queued and forgets the anonymous id.
 */
class Analytics(
    context: Context,
    private val sink: AnalyticsSink,
    private val scope: CoroutineScope,
    private val language: () -> String,
    private val now: () -> Instant = Instant::now,
) {
    enum class Consent { UNKNOWN, GRANTED, DENIED }

    private val prefs = context.getSharedPreferences("analytics", Context.MODE_PRIVATE)
    private val _consent = MutableStateFlow(runCatching { Consent.valueOf(prefs.getString(CONSENT, "")!!.uppercase()) }.getOrDefault(Consent.UNKNOWN))
    val consent: StateFlow<Consent> = _consent.asStateFlow()
    private val queue = mutableListOf<Pair<AnalyticsEvent, Instant>>()
    private var flushJob: Job? = null
    private var backgroundedAt: Instant? = null

    val isEnabled get() = _consent.value == Consent.GRANTED
    val shouldAskForConsent get() = _consent.value == Consent.UNKNOWN && prefs.getInt(LAUNCHES, 0) >= ASK_FROM_LAUNCH

    private val distinctId: String
        get() = prefs.getString(ID, null) ?: UUID.randomUUID().toString().also { prefs.edit().putString(ID, it).apply() }

    /** Once per process: counts the launch and sends app_opened. */
    fun start() {
        prefs.edit().putInt(LAUNCHES, prefs.getInt(LAUNCHES, 0) + 1).apply()
        track(AnalyticsEvent.AppOpened("cold"))
    }

    fun onBackground() {
        backgroundedAt = now()
        flush()
    }

    /** Back after half an hour or more counts as a new opening. */
    fun onForeground() {
        val since = backgroundedAt ?: return
        backgroundedAt = null
        if (now().epochSecond - since.epochSecond >= REOPEN_AFTER) track(AnalyticsEvent.AppOpened("warm"))
    }

    fun setConsent(granted: Boolean) {
        _consent.value = if (granted) Consent.GRANTED else Consent.DENIED
        prefs.edit().putString(CONSENT, _consent.value.name.lowercase()).apply()
        if (granted) {
            track(AnalyticsEvent.AppOpened("consent"))
        } else {
            synchronized(queue) { queue.clear() }
            prefs.edit().remove(ID).apply()
        }
    }

    fun track(event: AnalyticsEvent) {
        if (!isEnabled) return
        val size = synchronized(queue) { queue += event to now(); queue.size }
        if (size >= FLUSH_AT) flush() else scheduleFlush()
    }

    fun screen(screen: AnalyticsScreen) = track(AnalyticsEvent.ScreenViewed(screen))

    private fun scheduleFlush() {
        if (flushJob?.isActive == true) return
        flushJob = scope.launch {
            delay(FLUSH_INTERVAL_MS)
            flushNow()
        }
    }

    fun flush() {
        scope.launch { flushNow() }
    }

    suspend fun flushNow() {
        if (!isEnabled) return
        val batch = synchronized(queue) { queue.toList().also { queue.clear() } }
        if (batch.isEmpty()) return
        val common = mapOf(
            "language" to language(),
            "schema_version" to SCHEMA_VERSION,
            "platform" to "android",
            "\$os" to "Android",
            "\$os_version" to Build.VERSION.RELEASE,
            "\$app_version" to BuildConfig.VERSION_NAME,
            "\$app_build" to BuildConfig.VERSION_CODE.toString(),
            "\$lib" to "slowdownradijo-android",
        )
        try {
            sink.send(distinctId, batch, common)
        } catch (_: Exception) {
            // Offline: back in the queue (bounded), sent with the next batch.
            synchronized(queue) { queue.addAll(0, batch.takeLast(MAX_QUEUE - queue.size.coerceAtMost(MAX_QUEUE))) }
        }
    }

    private companion object {
        const val CONSENT = "analytics.consent"
        const val LAUNCHES = "analytics.launchCount"
        const val ID = "analytics.distinctId"
        const val ASK_FROM_LAUNCH = 3
        const val REOPEN_AFTER = 30 * 60L
        const val SCHEMA_VERSION = 1
        const val FLUSH_AT = 20
        const val FLUSH_INTERVAL_MS = 30_000L
        const val MAX_QUEUE = 200
    }
}

/** Where the sound goes, with the iOS names (`AudioOutput.swift`). */
object AudioOutput {
    fun kind(context: Context): String = cz.slowdownradijo.app.player.AudioOutputs.current(context).kind
}
