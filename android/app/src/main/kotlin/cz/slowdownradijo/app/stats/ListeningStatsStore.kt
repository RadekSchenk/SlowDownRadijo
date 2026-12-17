package cz.slowdownradijo.app.stats

import android.content.SharedPreferences
import cz.slowdownradijo.app.data.ScheduleStore
import cz.slowdownradijo.app.l10n.L10nLogic
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.emptyFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.serialization.json.Json
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/** What the stats screens show, as `ListeningStatsSummary`. */
data class StatsSummary(
    val todaySeconds: Int = 0,
    val totalSeconds: Int = 0,
    val communitySeconds: Int = 0,
    val rank: Int? = null,
    val rankedListeners: Int = 0,
    val aheadSeconds: Int? = null,
    val behindSeconds: Int? = null,
    val listeningDays: Int = 0,
    val bars: List<DayBar> = emptyList(),
    val weekSeconds: Int = 0,
    val weekStart: LocalDate? = null,
    val weekEnd: LocalDate? = null,
    val shows: List<ShowShare> = emptyList(),
    val showsSeconds: Int = 0,
    /** The leaderboard for this week, this month, this year (1.7) and all time (Statistiky 1.4). */
    val periods: Map<StatsPeriod, PeriodStanding> = emptyMap(),
    /** Days in a row with the radio, up to today or yesterday. */
    val streakDays: Int = 0,
    val lastWeekSeconds: Int = 0,
    val lastWeekRank: Int? = null,
) {
    fun period(period: StatsPeriod): PeriodStanding =
        periods[period] ?: PeriodStanding(seconds = if (period == StatsPeriod.ALL) totalSeconds else 0)

    data class DayBar(val day: String, val weekday: Int, val seconds: Int, val isPeak: Boolean)

    data class ShowShare(
        val id: String,
        /** `null`: a show the app doesn't know any more. */
        val name: String?,
        val hostName: String?,
        val imageURL: String?,
        val artworkName: String?,
        val seconds: Int,
        val fraction: Double,
    )
}

/** The leaderboard's periods: weeks Monday to Sunday, calendar months and years (1.7), in Prague time. */
enum class StatsPeriod(val id: String) { WEEK("week"), MONTH("month"), YEAR("year"), ALL("all");
    companion object { fun fromId(id: String?) = entries.firstOrNull { it.id == id } ?: WEEK }
}

/** The listener in one period, as `PeriodStanding` on iOS: no `rank` when not ranked or when the period has too few listeners (`isOpen` false). */
data class PeriodStanding(
    val seconds: Int,
    val previousSeconds: Int? = null,
    val rank: Int? = null,
    val ranked: Int = 0,
    val isOpen: Boolean = false,
    val aheadSeconds: Int? = null,
    val behindSeconds: Int? = null,
)

/** The listener's numbers, as `ListeningStatsStore.swift`: the server's snapshot plus what this phone hasn't sent yet. */
class ListeningStatsStore(
    private val api: StatsApi,
    private val tracker: ListeningTracker,
    private val schedule: ScheduleStore,
    private val prefs: SharedPreferences,
    private val scope: CoroutineScope,
    private val isEnabled: () -> Boolean,
    private val zone: () -> ZoneId = ZoneId::systemDefault,
    private val now: () -> Instant = Instant::now,
    /** The account's user id once known (`chat_me`), null before and without an account. */
    accountUserId: Flow<String?> = emptyFlow(),
) {
    private val json = Json { ignoreUnknownKeys = true; explicitNulls = false }

    private val _snapshot = MutableStateFlow(prefs.getString(SNAPSHOT, null)?.let { runCatching { json.decodeFromString<StatsSnapshot>(it) }.getOrNull() })
    val snapshot: StateFlow<StatsSnapshot?> = _snapshot.asStateFlow()
    private val _public = MutableStateFlow(prefs.getString(PUBLIC, null)?.let { runCatching { json.decodeFromString<PublicStats>(it) }.getOrNull() })
    val publicStats: StateFlow<PublicStats?> = _public.asStateFlow()
    private val _loadFailed = MutableStateFlow(false)
    val loadFailed: StateFlow<Boolean> = _loadFailed.asStateFlow()

    /** Bumps whenever the numbers change, so screens recompute the summary. */
    private val _version = MutableStateFlow(0)
    val version: StateFlow<Int> = _version.asStateFlow()

    private var loading = false
    private var lastRefresh = Instant.EPOCH

    init {
        scope.launch {
            tracker.events.collect { event ->
                when (event) {
                    ListeningTracker.Event.ACCRUED -> _version.value++
                    ListeningTracker.Event.SYNCED -> refresh(force = true)
                    ListeningTracker.Event.DELETED -> clearLocal()
                }
            }
        }
        // Signing in to an existing account (a second phone) switches this
        // phone to another user: the cached numbers are the old user's, so
        // they go and the new user's are loaded at once.
        scope.launch {
            accountUserId.distinctUntilChanged().collect { accountChanged(it) }
        }
    }

    /** See `init`. Null (not known yet, or no account) changes nothing. */
    private suspend fun accountChanged(userId: String?) {
        if (userId == null) return
        val previous = prefs.getString(SNAPSHOT_USER, null)
        if (previous == userId) return
        prefs.edit().putString(SNAPSHOT_USER, userId).apply()
        if (previous != null) {
            _snapshot.value = null
            prefs.edit().remove(SNAPSHOT).apply()
            _version.value++
        }
        lastRefresh = Instant.EPOCH
        refresh(force = true)
    }

    val communityUnlocked: Boolean get() = _public.value?.available ?: _snapshot.value?.available ?: false

    suspend fun refreshAll(force: Boolean = false) {
        refreshPublic()
        refresh(force)
    }

    private suspend fun refreshPublic() {
        val stats = runCatching { api.fetchPublicStats() }.getOrNull() ?: return
        _public.value = stats
        prefs.edit().putString(PUBLIC, json.encodeToString(PublicStats.serializer(), stats)).apply()
        _version.value++
    }

    suspend fun refresh(force: Boolean = false) {
        if (!isEnabled() || loading) return
        if (!force && now().epochSecond - lastRefresh.epochSecond < MIN_REFRESH_GAP) return
        // Settle an unconfirmed upload first; its SYNCED refreshes.
        if (tracker.hasUnconfirmedBatch) {
            tracker.retryUnconfirmedBatch()
            return
        }
        loading = true
        try {
            api.fetchMyStats()?.let { fresh ->
                _snapshot.value = fresh
                prefs.edit().putString(SNAPSHOT, json.encodeToString(StatsSnapshot.serializer(), fresh)).apply()
            }
            _loadFailed.value = false
            lastRefresh = now()
        } catch (_: Exception) {
            _loadFailed.value = true
        } finally {
            loading = false
            _version.value++
        }
    }

    private fun clearLocal() {
        _snapshot.value = null
        prefs.edit().remove(SNAPSHOT).remove(SNAPSHOT_USER).apply()
        lastRefresh = Instant.EPOCH
        _version.value++
        scope.launch { refreshPublic() }
    }

    fun summary(at: Instant = now()): StatsSummary {
        val unsynced = tracker.unsyncedRows
        val unsyncedSeconds = unsynced.sumOf { it.seconds }
        val snapshot = _snapshot.value

        val perDay = mutableMapOf<String, MutableMap<String, Int>>()
        for (row in snapshot?.daily.orEmpty()) perDay.getOrPut(row.day) { mutableMapOf() }.merge(row.showId, row.seconds, Int::plus)
        for (row in unsynced) perDay.getOrPut(row.day) { mutableMapOf() }.merge(row.showId, row.seconds, Int::plus)

        val today = at.atZone(zone()).toLocalDate()
        val days = (6 downTo 0).map { today.minusDays(it.toLong()) }
        val daySeconds = days.map { perDay[it.toString()]?.values?.sum() ?: 0 }
        val peak = daySeconds.maxOrNull() ?: 0
        val peakIndex = if (peak > 0) daySeconds.indexOf(peak) else -1
        val bars = days.mapIndexed { i, date ->
            StatsSummary.DayBar(date.toString(), date.dayOfWeek.value % 7 + 1, daySeconds[i], i == peakIndex)
        }

        // Shows over all time: the server's totals plus the unsent; without them, the snapshot's recent days.
        val allTime = mutableMapOf<String, Int>()
        val totals = snapshot?.shows
        if (totals != null) {
            totals.forEach { allTime.merge(it.showId, it.seconds, Int::plus) }
            unsynced.forEach { allTime.merge(it.showId, it.seconds, Int::plus) }
        } else {
            perDay.values.forEach { shows -> shows.forEach { (id, s) -> allTime.merge(id, s, Int::plus) } }
        }
        val showsSeconds = allTime.values.sum()
        val shows = allTime.filter { it.value > 0 }
            .entries.sortedWith(compareByDescending<Map.Entry<String, Int>> { it.value }.thenBy { it.key })
            .map { (id, seconds) ->
                val show = schedule.knownShow(id)
                StatsSummary.ShowShare(
                    id, show?.displayTitle, show?.hostName, show?.imageURL, show?.artworkName, seconds,
                    if (showsSeconds > 0) seconds.toDouble() / showsSeconds else 0.0,
                )
            }

        val totalSeconds = (snapshot?.totalSeconds ?: 0) + unsyncedSeconds
        val periods = periods(at, perDay, unsynced, snapshot, totalSeconds)
        val streak = streak(today, perDay, snapshot)

        return StatsSummary(
            todaySeconds = perDay[today.toString()]?.values?.sum() ?: 0,
            totalSeconds = totalSeconds,
            communitySeconds = (snapshot?.communitySeconds ?: _public.value?.communitySeconds ?: 0) + unsyncedSeconds,
            rank = snapshot?.rank,
            rankedListeners = snapshot?.rankedListeners ?: _public.value?.rankedListeners ?: 0,
            aheadSeconds = snapshot?.aheadSeconds,
            behindSeconds = snapshot?.behindSeconds,
            listeningDays = run {
                // The server's count plus days only this phone knows yet, as iOS.
                val local = perDay.filter { it.value.values.sum() > 0 }.keys
                val server = snapshot?.listeningDays ?: return@run local.size
                server + (local - snapshot.daily.filter { it.seconds > 0 }.map { it.day }.toSet()).size
            },
            bars = bars,
            weekSeconds = daySeconds.sum(),
            weekStart = days.first(),
            weekEnd = days.last(),
            shows = shows,
            showsSeconds = showsSeconds,
            periods = periods,
            streakDays = streak,
            lastWeekSeconds = snapshot?.lastWeek?.seconds ?: 0,
            lastWeekRank = snapshot?.lastWeek?.rank,
        )
    }

    /** The server's standing per period plus what this phone hasn't sent yet; without it (an older server), unranked times from the snapshot's days, as iOS. */
    private fun periods(
        at: Instant,
        perDay: Map<String, Map<String, Int>>,
        unsynced: List<ListeningRow>,
        snapshot: StatsSnapshot?,
        totalSeconds: Int,
    ): Map<StatsPeriod, PeriodStanding> {
        val pragueToday = at.atZone(PRAGUE).toLocalDate()
        val weekKey = pragueToday.with(java.time.temporal.TemporalAdjusters.previousOrSame(java.time.DayOfWeek.MONDAY)).toString()
        val monthKey = pragueToday.withDayOfMonth(1).toString()
        val yearKey = pragueToday.withDayOfYear(1).toString()
        fun unsyncedSince(key: String) = unsynced.filter { it.day >= key }.sumOf { it.seconds }
        fun localSince(key: String) = perDay.filterKeys { it >= key }.values.sumOf { it.values.sum() }
        fun standing(rank: StatsSnapshot.PeriodRank, seconds: Int) = PeriodStanding(
            seconds, rank.previousSeconds, rank.rank, rank.ranked ?: 0, rank.open ?: false, rank.aheadSeconds, rank.behindSeconds,
        )
        val server = snapshot?.periods ?: return mapOf(
            StatsPeriod.WEEK to PeriodStanding(localSince(weekKey)),
            StatsPeriod.MONTH to PeriodStanding(localSince(monthKey)),
            StatsPeriod.YEAR to PeriodStanding(localSince(yearKey)),
            StatsPeriod.ALL to PeriodStanding(
                totalSeconds, rank = snapshot?.rank, ranked = snapshot?.rankedListeners ?: 0, isOpen = snapshot?.rank != null,
                aheadSeconds = snapshot?.aheadSeconds, behindSeconds = snapshot?.behindSeconds,
            ),
        )
        return buildMap {
            server.week?.let { put(StatsPeriod.WEEK, standing(it, it.seconds + unsyncedSince(weekKey))) }
            server.month?.let { put(StatsPeriod.MONTH, standing(it, it.seconds + unsyncedSince(monthKey))) }
            server.year?.let { put(StatsPeriod.YEAR, standing(it, it.seconds + unsyncedSince(yearKey))) }
            server.all?.let { put(StatsPeriod.ALL, standing(it, totalSeconds)) }
        }
    }

    /** Days in a row up to today or yesterday, as iOS: the server's run plus today when only this phone knows it. */
    private fun streak(today: LocalDate, perDay: Map<String, Map<String, Int>>, snapshot: StatsSnapshot?): Int {
        val listenedToday = (perDay[today.toString()]?.values?.sum() ?: 0) > 0
        val days = snapshot?.streakDays
        if (days != null) {
            val through = snapshot.streakThrough
            if (through == today.toString() || !listenedToday) return if (through == null) 0 else days
            return if (through == today.minusDays(1).toString()) days + 1 else 1
        }
        var count = 0
        var day = if (listenedToday) today else today.minusDays(1)
        while ((perDay[day.toString()]?.values?.sum() ?: 0) > 0) { count++; day = day.minusDays(1) }
        return count
    }

    private companion object {
        val PRAGUE: ZoneId = ZoneId.of("Europe/Prague")
        const val SNAPSHOT = "stats.snapshot"
        const val PUBLIC = "stats.publicStats"
        /** The user whose numbers [SNAPSHOT] holds. */
        const val SNAPSHOT_USER = "stats.snapshotUser"
        const val MIN_REFRESH_GAP = 20L
    }
}

/** Numbers and durations in the app's language, as `StatsFormat.swift`. */
object StatsFormat {
    private fun locale(english: Boolean) = if (english) java.util.Locale.US else java.util.Locale.forLanguageTag("cs-CZ")

    fun number(english: Boolean, value: Int): String = java.text.NumberFormat.getIntegerInstance(locale(english)).format(value)

    data class Parts(val days: Int, val hours: Int, val minutes: Int)

    fun parts(seconds: Int): Parts {
        val totalMinutes = maxOf(seconds, 0) / 60
        val totalHours = totalMinutes / 60
        return Parts(totalHours / 24, totalHours % 24, totalMinutes % 60)
    }

    fun duration(english: Boolean, seconds: Int): String {
        val (days, hours, minutes) = parts(seconds)
        val mm = "%02d".format(minutes)
        return when {
            days > 0 -> "${number(english, days)} d $hours h $mm m"
            hours == 0 -> "$minutes m"
            else -> "$hours h $mm m"
        }
    }

    /** As iOS: a gap to a place, rounded up; whole hours from 10 h, never days. */
    fun gapDuration(english: Boolean, seconds: Int): String {
        val minutes = maxOf(1, (maxOf(seconds, 0) + 59) / 60)
        return when {
            minutes < 60 -> "$minutes m"
            minutes >= 600 -> "${number(english, (minutes + 59) / 60)} h"
            minutes % 60 == 0 -> "${minutes / 60} h"
            else -> "${minutes / 60} h ${minutes % 60} m"
        }
    }

    fun compactDuration(english: Boolean, seconds: Int): String {
        if (seconds < 60) return "0"
        val minutes = seconds / 60
        if (minutes < 60) return "$minutes m"
        val format = java.text.NumberFormat.getNumberInstance(locale(english)).apply { maximumFractionDigits = 2; minimumFractionDigits = 0 }
        return "${format.format(minutes / 60.0)} h"
    }

    fun percent(fraction: Double) = "${Math.round(fraction * 100)} %"

    fun dateRange(english: Boolean, from: LocalDate, to: LocalDate): String {
        val pattern = java.time.format.DateTimeFormatter.ofPattern(if (english) "MMM d" else "d. M.", locale(english))
        return "${from.format(pattern)} – ${to.format(pattern)}"
    }

    fun shortDay(english: Boolean, weekday: Int) = L10nLogic.shortDayName(english, weekday)
}
