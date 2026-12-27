package cz.slowdownradijo.app.shows

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import coil3.compose.AsyncImage
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.data.RecognizedTrack
import cz.slowdownradijo.app.data.Reruns
import cz.slowdownradijo.app.data.SavedSong
import cz.slowdownradijo.app.data.ScheduleStore.Companion.STATION_ZONE
import cz.slowdownradijo.app.data.ScheduleStore.Companion.weekdaySundayFirst
import cz.slowdownradijo.app.data.ShowSlots
import cz.slowdownradijo.app.data.Tracklist
import cz.slowdownradijo.app.data.TracklistBroadcast
import cz.slowdownradijo.app.data.TracklistEpisode
import cz.slowdownradijo.app.data.TracklistService
import cz.slowdownradijo.app.data.TracklistSong
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.ui.components.AiringTag
import cz.slowdownradijo.app.ui.components.ListDivider
import cz.slowdownradijo.app.ui.components.LocalAnimationsEnabled
import cz.slowdownradijo.app.ui.components.SecondaryActionButton
import cz.slowdownradijo.app.ui.theme.Theme
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.delay
import java.time.Instant
import java.time.LocalDate

/** The show page's Tracklist tab: its days with songs, the chosen day's broadcasts and their songs. */
data class TracklistUi(
    val isOpen: Boolean = false,
    /** Newest first; a broadcast that only repeats an earlier one belongs to that one ([Tracklist.episodes]). */
    val episodes: List<TracklistEpisode> = emptyList(),
    val day: LocalDate? = null,
    /** The broadcast of the day whose songs are listed; the others are closed. */
    val open: Instant? = null,
    /** The chosen day's songs; `null` until loaded. */
    val tracks: List<RecognizedTrack>? = null,
    val failed: Boolean = false,
) {
    /** The tabs come once there is a tracklist to show. */
    val showsTabs: Boolean get() = isOpen || episodes.isNotEmpty()

    /** The days with an episode, newest first. */
    val days: List<LocalDate> get() = episodes.map { it.day }.distinct()

    /** The days beside the calendar: the last ones, and the chosen one when it's older. */
    val shownDays: List<LocalDate>
        get() = days.take(RECENT_DAYS).let { recent -> if (day == null || day in recent) recent else recent + day }

    val dayEpisodes: List<TracklistEpisode> get() = episodes.filter { it.day == day }

    fun tracksOf(episode: TracklistEpisode): List<RecognizedTrack> = tracks.orEmpty().filter { it.startsAt == episode.startsAt }

    /** While on air the list is newer than the broadcast's own count. */
    fun songs(episode: TracklistEpisode): Int = if (tracks == null) episode.broadcast.songs else tracksOf(episode).size

    companion object {
        /** Older days are only in the calendar. */
        const val RECENT_DAYS = 14
    }
}

class TracklistActions(
    val onTab: (tracklist: Boolean) -> Unit = {},
    val onDay: (LocalDate) -> Unit = {},
    val onToggle: (TracklistEpisode) -> Unit = {},
    /** The calendar was opened: it needs every day there is. */
    val onCalendar: () -> Unit = {},
    val onRetry: () -> Unit = {},
    val songs: SongActions = SongActions(),
)

/** Loads one show's [TracklistUi] (`ShowTracklistModel` on iOS). [requested]: the airing to open on, until its day is known. */
class ShowTracklistState(
    private val service: TracklistService,
    private val showId: String,
    private var requested: Instant?,
    private val rules: Reruns = Reruns.shared,
) {
    var ui by mutableStateOf(TracklistUi(isOpen = requested != null))
        private set
    private val broadcasts = mutableMapOf<Instant, TracklistBroadcast>()
    private val songs = mutableMapOf<Instant, Set<String>>()
    private var hasAll = false

    fun open(tracklist: Boolean) { ui = ui.copy(isOpen = tracklist) }

    fun select(day: LocalDate) {
        if (day != ui.day) ui = ui.showing(day, ui.episodes.firstOrNull { it.day == day }?.startsAt)
    }

    /** Opens a broadcast of the day, or closes the open one. */
    fun toggle(episode: TracklistEpisode) { ui = ui.copy(open = episode.startsAt.takeIf { it != ui.open }) }

    private fun TracklistUi.showing(newDay: LocalDate, open: Instant?): TracklistUi =
        if (newDay == day) copy(open = open) else copy(day = newDay, open = open, tracks = null, failed = false)

    suspend fun loadBroadcasts() {
        val loaded = attempt { service.broadcasts(showId, RECENT_BROADCASTS) } ?: return
        // Without them the repeats are only not put together.
        add(loaded, if (rules.repeats(showId)) attempt { service.songs(showId) }.orEmpty() else emptyList())
    }

    /** Everything there is, for the calendar. */
    suspend fun loadAll() {
        if (hasAll) return
        val all = attempt { pages { service.broadcasts(showId, page = it) } } ?: return
        val heard = if (rules.repeats(showId)) attempt { pages { service.songs(showId, page = it) } } ?: return else emptyList()
        hasAll = true
        add(all, heard)
    }

    private suspend fun <T> pages(load: suspend (Int) -> List<T>): List<T> = buildList {
        var page = 0
        do {
            val rows = load(page++)
            addAll(rows)
        } while (rows.size == TracklistService.PAGE_SIZE)
    }

    private fun add(loaded: List<TracklistBroadcast>, heard: List<TracklistSong>) {
        loaded.associateByTo(broadcasts) { it.startsAt }
        heard.groupBy { it.startsAt }.forEach { (startsAt, rows) ->
            songs[startsAt] = songs[startsAt].orEmpty() + rows.map { Tracklist.key(it.artist, it.title) }
        }
        val episodes = Tracklist.episodes(showId, broadcasts.values, songs, rules, Instant.now())
        val next = ui.copy(episodes = episodes)
        val asked = requested?.let { at -> episodes.firstOrNull { it.startsAt == at } ?: episodes.firstOrNull { at in it.reruns } }
        requested = null
        val shown = asked ?: episodes.firstOrNull().takeIf { next.dayEpisodes.isEmpty() }
        ui = if (shown == null) next else next.showing(shown.day, shown.startsAt)
    }

    private suspend fun loadTracks() {
        val day = ui.day ?: return
        val loaded = attempt { service.tracks(showId, day) }
        // Another day may have been chosen meanwhile.
        if (ui.day != day) return
        ui = if (loaded != null) ui.copy(tracks = loaded, failed = false) else ui.copy(failed = ui.tracks == null)
    }

    /** Loads the chosen day and, while one of its broadcasts is on air, keeps it current. */
    suspend fun follow() {
        ui = ui.copy(failed = false)
        if (ui.episodes.isEmpty()) {
            loadBroadcasts()
            if (ui.episodes.isEmpty()) ui = ui.copy(failed = true)
            // Followed again with the day that is chosen now.
            return
        }
        loadTracks()
        while (ui.dayEpisodes.any { it.broadcast.isLive(Instant.now()) }) {
            delay(30_000)
            loadBroadcasts()
            loadTracks()
        }
    }

    private suspend fun <T> attempt(load: suspend () -> T): T? = try {
        load()
    } catch (e: CancellationException) {
        throw e
    } catch (_: Exception) {
        null
    }

    private companion object {
        /** Enough for the recent days of The Best of Slow Down, on up to six times a day. */
        const val RECENT_BROADCASTS = 100
    }
}

/** "O pořadu | Tracklist" with the sliding pill. */
@Composable
fun ShowDetailTabs(tracklist: Boolean, onSelect: (tracklist: Boolean) -> Unit) {
    BoxWithConstraints(Modifier.fillMaxWidth().background(Theme.statsCard, RoundedCornerShape(Theme.Radius.toast)).padding(Theme.Spacing.xs)) {
        val half = maxWidth / 2
        val target = if (tracklist) half else 0.dp
        val animated by animateDpAsState(target, label = "tab")
        val offset = if (LocalAnimationsEnabled.current) animated else target
        Box(Modifier.offset(x = offset).width(half).height(TAB_HEIGHT).background(Theme.divider, RoundedCornerShape(Theme.Radius.tile)))
        Row {
            Tab(stringResource(R.string.showTabAbout), !tracklist, Modifier.weight(1f)) { onSelect(false) }
            Tab(stringResource(R.string.showTabTracklist), tracklist, Modifier.weight(1f)) { onSelect(true) }
        }
    }
}

private val TAB_HEIGHT = 48.dp

@Composable
private fun Tab(title: String, isSelected: Boolean, modifier: Modifier, onClick: () -> Unit) {
    Box(
        modifier.height(TAB_HEIGHT).clip(RoundedCornerShape(Theme.Radius.tile)).clickable(role = Role.Tab, onClick = onClick).semantics { selected = isSelected },
        contentAlignment = Alignment.Center,
    ) {
        Text(
            title, style = if (isSelected) Theme.Typography.Copy.bodyStrong else Theme.Typography.Copy.body,
            color = if (isSelected) Theme.textPrimary else Theme.subtleText, maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
    }
}

/**
 * The show's days with songs, and the chosen day's broadcasts under them: one
 * is listed right away, several (The Best of Slow Down) fold (`ShowTracklistView`).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ShowTracklist(showName: String, ui: TracklistUi, now: Instant, actions: TracklistActions) {
    var choosing by remember { mutableStateOf(false) }
    val episodes = ui.dayEpisodes
    Column(Modifier.fillMaxWidth()) {
        if (ui.day != null) {
            DayPicker(ui, now, actions.onDay) { actions.onCalendar(); choosing = true }
            Header(ui, episodes, ui.day, now)
        }
        when {
            ui.tracks != null -> {
                val only = episodes.singleOrNull()
                if (only != null && ui.tracksOf(only).isEmpty()) {
                    Message(stringResource(R.string.tracklistEmpty))
                } else {
                    if (only != null) Songs(showName, ui.tracksOf(only), only.broadcast.isLive(now), now, actions.songs)
                    else episodes.forEach { Block(showName, ui, it, now, actions) }
                    ListDivider()
                    Text(
                        stringResource(R.string.tracklistNote), style = Theme.Typography.Copy.textSmall, color = Theme.subtleText,
                        modifier = Modifier.padding(top = 14.dp),
                    )
                }
            }
            ui.failed -> Column(verticalArrangement = Arrangement.spacedBy(Theme.Spacing.md)) {
                Message(stringResource(R.string.tracklistFailed))
                SecondaryActionButton(stringResource(R.string.statsRetry), onClick = actions.onRetry)
            }
            else -> Box(Modifier.fillMaxWidth().padding(vertical = Theme.Spacing.xl), contentAlignment = Alignment.Center) {
                CircularProgressIndicator(color = Theme.mutedText, modifier = Modifier.size(28.dp))
            }
        }
    }
    if (choosing) {
        ModalBottomSheet(
            onDismissRequest = { choosing = false }, containerColor = Theme.statsCard,
            shape = RoundedCornerShape(topStart = Theme.Radius.sheet, topEnd = Theme.Radius.sheet),
        ) {
            TracklistCalendar(ui.days, ui.day, now) { choosing = false; actions.onDay(it) }
        }
    }
}

private fun LocalDate.midnight(): Instant = atStartOfDay(STATION_ZONE).toInstant()

/** The last days with songs in a row that scrolls to the page's edge, and the calendar with all of them. */
@Composable
private fun DayPicker(ui: TracklistUi, now: Instant, onDay: (LocalDate) -> Unit, onCalendar: () -> Unit) {
    val english = LocalAppLanguage.current.isEnglish
    val today = now.atZone(STATION_ZONE).toLocalDate()
    val days = ui.shownDays
    val list = rememberLazyListState(initialFirstVisibleItemIndex = days.indexOf(ui.day).coerceAtLeast(0))
    // One picked in the calendar may be out of sight.
    LaunchedEffect(ui.day, days.size) {
        val index = days.indexOf(ui.day)
        if (index >= 0 && list.layoutInfo.visibleItemsInfo.none { it.index == index }) list.animateScrollToItem(index)
    }
    Row(Modifier.fillMaxWidth().padding(bottom = 20.dp), verticalAlignment = Alignment.CenterVertically) {
        LazyRow(Modifier.weight(1f), list, horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.xs)) {
            items(days, key = { it.toString() }) { day ->
                val isSelected = day == ui.day
                val label = L10nLogic.tracklistDay(english, day.midnight(), now)
                Column(
                    Modifier
                        .widthIn(min = 54.dp)
                        .heightIn(min = 50.dp)
                        .clip(RoundedCornerShape(Theme.Radius.control))
                        .background(if (isSelected) Theme.liveRed else Color.Transparent)
                        .clickable(role = Role.Tab) { onDay(day) }
                        .clearAndSetSemantics { contentDescription = label; selected = isSelected; role = Role.Tab; onClick { onDay(day); true } },
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(2.dp, Alignment.CenterVertically),
                ) {
                    Text(
                        if (day == today) stringResource(R.string.today) else L10nLogic.shortDayName(english, day.atStartOfDay(STATION_ZONE).weekdaySundayFirst()),
                        style = Theme.Typography.Copy.labelStrong, color = Theme.textPrimary, maxLines = 1,
                    )
                    Text(
                        L10nLogic.tracklistDate(english, day.midnight()),
                        style = Theme.Typography.Copy.micro, color = if (isSelected) Theme.textPrimary else Theme.subtleText, maxLines = 1,
                    )
                }
            }
        }
        Box(Modifier.width(1.dp).height(50.dp).background(Theme.divider))
        val label = stringResource(R.string.tracklistOtherDay)
        Box(
            Modifier.size(56.dp, 50.dp).clickable(role = Role.Button, onClick = onCalendar).semantics { contentDescription = label },
            contentAlignment = Alignment.Center,
        ) { Icon(Icons.Rounded.CalendarMonth, null, tint = Theme.mutedText, modifier = Modifier.size(24.dp)) }
    }
}

/** The day; for its only broadcast also when it was, how many songs and when it repeats. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Header(ui: TracklistUi, episodes: List<TracklistEpisode>, day: LocalDate, now: Instant) {
    val english = LocalAppLanguage.current.isEnglish
    val only = episodes.singleOrNull()
    val isLive = only?.broadcast?.isLive(now) == true
    Column(
        Modifier.fillMaxWidth().padding(bottom = 14.dp).semantics(mergeDescendants = true) { heading() },
        verticalArrangement = Arrangement.spacedBy(Theme.Spacing.xs),
    ) {
        // The label beside the day, or under it when the text is large.
        FlowRow(
            horizontalArrangement = Arrangement.spacedBy(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp),
            itemVerticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                if (isLive) stringResource(R.string.tracklistNow) else L10nLogic.tracklistDay(english, day.midnight(), now),
                style = Theme.Typography.Heading.item, color = Theme.textPrimary,
            )
            only?.airing?.let { AiringTag(it) }
        }
        if (only == null) {
            Detail(L10nLogic.songsCount(english, episodes.sumOf { ui.songs(it) }))
        } else {
            Detail(
                if (isLive) L10nLogic.tracklistLiveSummary(english, Tracklist.time(only.startsAt), ui.songs(only))
                else "${Tracklist.range(only.broadcast)} · ${L10nLogic.songsCount(english, ui.songs(only))}",
            )
            only.rerunOf?.let { Detail("${stringResource(R.string.airingRerun)} ${L10nLogic.airingRerunFrom(english, it, now)}") }
            if (only.reruns.isNotEmpty()) {
                Detail(stringResource(R.string.tracklistReruns, only.reruns.joinToString(", ") { L10nLogic.airingTime(english, it, only.startsAt) }))
            }
        }
    }
}

@Composable
private fun Detail(text: String) = Text(text, style = Theme.Typography.Copy.label, color = Theme.subtleText)

/** One of the day's broadcasts: closed its time, count and covers, open its songs. */
@Composable
private fun Block(showName: String, ui: TracklistUi, episode: TracklistEpisode, now: Instant, actions: TracklistActions) {
    val english = LocalAppLanguage.current.isEnglish
    val isOpen = ui.open == episode.startsAt
    val isLive = episode.broadcast.isLive(now)
    val tracks = ui.tracksOf(episode)
    val state = stringResource(if (isOpen) R.string.tracklistBlockOpen else R.string.tracklistBlockClosed)
    ListDivider()
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 60.dp)
            .clickable(role = Role.Button) { actions.onToggle(episode) }
            .semantics { stateDescription = state }
            .padding(vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm),
    ) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
                Text(
                    if (isLive) stringResource(R.string.tracklistNow) else Tracklist.range(episode.broadcast),
                    style = Theme.Typography.Copy.button.copy(fontFeatureSettings = "tnum"), color = Theme.textPrimary,
                )
                episode.airing?.let { AiringTag(it) }
            }
            Text(
                if (isLive) L10nLogic.tracklistLiveSummary(english, Tracklist.time(episode.startsAt), tracks.size) else L10nLogic.songsCount(english, tracks.size),
                style = Theme.Typography.Copy.textSmall, color = Theme.subtleText,
            )
        }
        if (!isOpen) TracklistCovers(Tracklist.covers(tracks))
        Icon(Icons.Rounded.KeyboardArrowDown, null, tint = Theme.textPrimary, modifier = Modifier.size(22.dp).rotate(if (isOpen) 180f else 0f))
    }
    if (isOpen) Songs(showName, tracks, isLive, now, actions.songs)
}

@Composable
private fun Message(text: String) =
    Text(text, style = Theme.Typography.Copy.body, color = Theme.mutedText, modifier = Modifier.padding(vertical = Theme.Spacing.sm))

@Composable
private fun Songs(showName: String, tracks: List<RecognizedTrack>, isLive: Boolean, now: Instant, actions: SongActions) {
    val playing = if (isLive) tracks.maxByOrNull { it.playedAt }?.takeIf { Tracklist.isPlaying(it, now) } else null
    Tracklist.rows(tracks, newestFirst = isLive).forEach { row ->
        when (row) {
            is Tracklist.Row.Song -> { ListDivider(); TracklistSongRow(row.track, showName, row.track == playing, actions) }
            is Tracklist.Row.Gap -> { ListDivider(); GapRow(row.minutes) }
            is Tracklist.Row.Hour -> Text(
                "${row.hour}:00", style = Theme.Typography.Copy.labelBold.copy(fontFeatureSettings = "tnum"), color = Theme.subtleText,
                modifier = Modifier.padding(top = 14.dp, bottom = Theme.Spacing.sm).semantics { heading() },
            )
        }
    }
}

/** A song: when it started, its cover, title and artist, and the heart. */
@Composable
private fun TracklistSongRow(track: RecognizedTrack, showName: String, isPlaying: Boolean, actions: SongActions) {
    val playing = stringResource(R.string.tracklistPlaying)
    val time = Tracklist.time(track.playedAt)
    SongRow(
        SavedSong(track, showName), actions,
        label = listOf(if (isPlaying) playing else time, track.artist, track.title).joinToString(", "),
        kicker = playing.takeIf { isPlaying },
    ) {
        Text(
            time, style = Theme.Typography.Copy.body.copy(fontFeatureSettings = "tnum"),
            color = if (isPlaying) Theme.liveRed else Theme.subtleText, maxLines = 1, softWrap = false, modifier = Modifier.widthIn(min = TIME_WIDTH),
        )
    }
}

private val TIME_WIDTH = 40.dp

@Composable
private fun GapRow(minutes: Int) {
    Row(
        Modifier.fillMaxWidth().padding(vertical = 10.dp).semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Spacer(Modifier.width(TIME_WIDTH))
        Box(Modifier.size(52.dp, 36.dp).background(Theme.statsCard, RoundedCornerShape(4.dp)), contentAlignment = Alignment.Center) {
            Text("?", style = Theme.Typography.Heading.item, color = Theme.subtleText, textAlign = TextAlign.Center)
        }
        Text(stringResource(R.string.tracklistGap, minutes), style = Theme.Typography.Copy.textSmall, color = Theme.subtleText, modifier = Modifier.weight(1f))
    }
}

/** "Vyber den": every day with songs, by month, newest month first (`TracklistCalendarSheet`). */
@Composable
fun TracklistCalendar(days: List<LocalDate>, selected: LocalDate?, now: Instant, onSelect: (LocalDate) -> Unit) {
    val english = LocalAppLanguage.current.isEnglish
    val withSongs = days.toSet()
    val today = now.atZone(STATION_ZONE).toLocalDate()
    LazyColumn(
        Modifier.fillMaxWidth().navigationBarsPadding(),
        contentPadding = PaddingValues(start = Theme.Spacing.page, end = Theme.Spacing.page, bottom = Theme.Spacing.lg),
    ) {
        item {
            Text(
                stringResource(R.string.tracklistCalendarTitle), style = Theme.Typography.Heading.hero, color = Theme.textPrimary,
                modifier = Modifier.semantics { heading() },
            )
            Text(
                stringResource(R.string.tracklistCalendarNote), style = Theme.Typography.Copy.label, color = Theme.subtleText,
                modifier = Modifier.padding(top = Theme.Spacing.xs),
            )
        }
        items(Tracklist.months(days.minOrNull() ?: today, today)) { month ->
            Text(
                L10nLogic.tracklistMonth(english, month.midnight()), style = Theme.Typography.Copy.button, color = Theme.textPrimary,
                modifier = Modifier.padding(top = Theme.Spacing.lg, bottom = Theme.Spacing.sm).semantics { heading() },
            )
            Row(horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.xs)) {
                ShowSlots.WEEK_ORDER.forEach { weekday ->
                    Text(
                        L10nLogic.shortDayName(english, weekday), style = Theme.Typography.Copy.caption, color = Theme.subtleText,
                        textAlign = TextAlign.Center, modifier = Modifier.weight(1f).clearAndSetSemantics {},
                    )
                }
            }
            val cells = List<LocalDate?>(month.dayOfWeek.value - 1) { null } + (0L until month.lengthOfMonth()).map { month.plusDays(it) }
            cells.chunked(7).forEach { week ->
                Row(Modifier.padding(top = Theme.Spacing.xs), horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.xs)) {
                    repeat(7) { index -> CalendarDay(week.getOrNull(index), withSongs, selected, english, Modifier.weight(1f), onSelect) }
                }
            }
        }
    }
}

@Composable
private fun CalendarDay(day: LocalDate?, withSongs: Set<LocalDate>, selected: LocalDate?, english: Boolean, modifier: Modifier, onSelect: (LocalDate) -> Unit) {
    val hasSongs = day != null && day in withSongs
    val isSelected = day != null && day == selected
    Box(
        modifier.height(48.dp).then(
            if (day == null || !hasSongs) Modifier.clearAndSetSemantics {} else {
                val label = L10nLogic.tracklistShortDay(english, day.midnight())
                Modifier
                    .clip(RoundedCornerShape(Theme.Radius.control))
                    .background(if (isSelected) Theme.liveRed else Theme.divider)
                    .clickable(role = Role.Button) { onSelect(day) }
                    .semantics { contentDescription = label; this.selected = isSelected }
            },
        ),
        contentAlignment = Alignment.Center,
    ) {
        if (day != null) Text(
            "${day.dayOfMonth}", style = if (hasSongs) Theme.Typography.Copy.bodyStrong else Theme.Typography.Copy.body,
            color = if (hasSongs) Theme.textPrimary else Theme.dayUnselected,
            // Said by the day's own label.
            modifier = Modifier.clearAndSetSemantics {},
        )
    }
}

/** A song's cover, or a quiet placeholder; without a [size] as big as its place. */
@Composable
fun SongCover(url: String?, size: Dp?, corner: Dp) {
    Box((if (size == null) Modifier.fillMaxSize() else Modifier.size(size)).clip(RoundedCornerShape(corner)).background(Theme.statsCardRaised), contentAlignment = Alignment.Center) {
        Icon(Icons.Rounded.GraphicEq, null, tint = Theme.subtleText, modifier = Modifier.size((size ?: 60.dp) * 0.42f))
        if (url != null) AsyncImage(url, null, Modifier.matchParentSize(), contentScale = ContentScale.Crop)
    }
}

/** Up to three covers laid over each other (`TracklistCovers`). */
@Composable
fun TracklistCovers(urls: List<String>, size: Dp = 28.dp) {
    Row(horizontalArrangement = Arrangement.spacedBy(-size * 0.36f)) {
        // The first on top, as on iOS: later ones are drawn under it.
        urls.forEachIndexed { index, url ->
            Box(
                Modifier
                    .zIndex((urls.size - index).toFloat())
                    .border(2.dp, Theme.background, RoundedCornerShape(Theme.Radius.badge))
                    .padding(2.dp),
            ) { SongCover(url, size, 4.dp) }
        }
    }
}

