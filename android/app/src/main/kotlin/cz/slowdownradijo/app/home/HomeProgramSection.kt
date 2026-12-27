package cz.slowdownradijo.app.home

import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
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
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.data.Airing
import cz.slowdownradijo.app.data.RecognizedTrack
import cz.slowdownradijo.app.data.Reruns
import cz.slowdownradijo.app.data.ScheduleDay
import cz.slowdownradijo.app.data.ScheduleStore.Companion.STATION_ZONE
import cz.slowdownradijo.app.data.ScheduleStore.Companion.weekdaySundayFirst
import cz.slowdownradijo.app.data.SharedImages
import cz.slowdownradijo.app.data.Show
import cz.slowdownradijo.app.data.Tracklist
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.shows.TracklistCovers
import cz.slowdownradijo.app.ui.components.AiringTag
import cz.slowdownradijo.app.ui.components.ListDivider
import cz.slowdownradijo.app.ui.theme.Theme
import java.time.Instant

/**
 * "Pořady" on the home screen, as `HomeProgramSection.swift`: the next
 * seven days to pick from, then the day's shows with time, reminder bell,
 * title, host, photo and description. On today, the shows already over
 * fold away under "Co dnes hrálo" (1.8), with who played in them.
 */
@Composable
fun HomeProgramSection(
    days: List<ScheduleDay>,
    currentShow: Show?,
    now: Instant,
    followed: Set<String>,
    onBell: (Show) -> Unit,
    modifier: Modifier = Modifier,
    /** The day picked at first (Sunday-first weekday); today when `null`. Store screenshots. */
    initialWeekday: Int? = null,
    /** Tapping a show opens its page (1.5). */
    onOpen: (Show) -> Unit = {},
    /** Songs recognised in today's broadcasts (1.8). */
    todayTracks: List<RecognizedTrack> = emptyList(),
    /** "Hráli …" opens the show on the tracklist of the broadcast that started then. */
    onOpenTracklist: (Show, Instant) -> Unit = { _, _ -> },
    /** Tests: "Co dnes hrálo" open from the start. */
    initiallyShowingPast: Boolean = false,
) {
    val english = LocalAppLanguage.current.isEnglish
    val today = now.atZone(STATION_ZONE).toLocalDate()
    val todayWeekday = now.atZone(STATION_ZONE).weekdaySundayFirst()
    var selected by rememberSaveable { mutableIntStateOf(initialWeekday ?: todayWeekday) }
    var showingPast by rememberSaveable(selected) { mutableStateOf(initiallyShowingPast) }

    val shows = days.firstOrNull { it.weekday == selected }?.shows.orEmpty()
    val currentIndex = if (selected == todayWeekday && currentShow != null) {
        shows.indexOfFirst { it.id == currentShow.id && it.start == currentShow.start }.takeIf { it >= 0 }
    } else null
    val past = currentIndex?.let { shows.subList(0, it) }.orEmpty()
    val upcoming = currentIndex?.let { shows.subList(it + 1, shows.size) } ?: shows
    val tracksOf: (Show) -> List<RecognizedTrack> = { show ->
        val start = Tracklist.startOf(show, today)
        todayTracks.filter { it.showId == show.id && it.startsAt == start }
    }

    Column(modifier.animateContentSize()) {
        Column(verticalArrangement = Arrangement.spacedBy(Theme.Spacing.lg)) {
            Text(stringResource(R.string.homeProgramHeading), style = Theme.Typography.Heading.section, color = Theme.textPrimary)
            Row(horizontalArrangement = Arrangement.spacedBy(2.dp)) {
                for (offset in 0L until 7L) {
                    val date = today.plusDays(offset)
                    val weekday = date.atStartOfDay(STATION_ZONE).weekdaySundayFirst()
                    DayChip(
                        label = if (offset == 0L) stringResource(R.string.today) else L10nLogic.shortDayName(english, weekday),
                        day = date.dayOfMonth,
                        isSelected = weekday == selected,
                        modifier = Modifier.weight(1f),
                    ) { selected = weekday }
                }
            }
            ListDivider()
        }

        if (past.isNotEmpty()) {
            // Covers from the shows that were on last.
            val covers = past.asReversed().flatMap { Tracklist.covers(tracksOf(it)) }.distinct().take(3)
            PlayedTodayRow(showingPast, Tracklist.showsCount(past), covers) { showingPast = !showingPast }
            ListDivider()
            if (showingPast) {
                past.forEachIndexed { index, show ->
                    val tracks = tracksOf(show)
                    ShowRow(
                        show, english, Reruns.shared.airing(show, selected), isFollowing = false, onOpen = { onOpen(show) }, isPast = true, tracks = tracks,
                        onOpenTracklist = { Tracklist.startOf(show, today)?.let { onOpenTracklist(show, it) } },
                    ) {}
                    if (index < past.size - 1) ListDivider()
                }
                if (upcoming.isNotEmpty()) {
                    ListDivider()
                    Text(
                        stringResource(R.string.tracklistStillToday), style = Theme.Typography.Copy.labelBold, color = Theme.subtleText,
                        modifier = Modifier.padding(vertical = 14.dp).semantics { heading() },
                    )
                    ListDivider()
                }
            }
        }

        // Today, the show on air may simply be the day's last one: then
        // nothing is left to list, but there's no "no programme" to say.
        if (upcoming.isEmpty() && currentIndex == null) {
            Text(
                stringResource(R.string.noProgramForDay), style = Theme.Typography.Copy.textSmall,
                color = Theme.lavender, modifier = Modifier.padding(vertical = Theme.Spacing.md),
            )
        } else {
            upcoming.forEachIndexed { index, show ->
                ShowRow(show, english, Reruns.shared.airing(show, selected), isFollowing = show.id in followed, onOpen = { onOpen(show) }) { onBell(show) }
                if (index < upcoming.size - 1) ListDivider()
            }
        }
    }
}

@Composable
private fun DayChip(label: String, day: Int, isSelected: Boolean, modifier: Modifier, onClick: () -> Unit) {
    Column(
        modifier
            .heightIn(min = 58.dp)
            .clip(RoundedCornerShape(Theme.Radius.tile))
            .background(if (isSelected) Theme.selectedFillSubtle else Color.Transparent)
            .clickable(role = Role.Tab, onClick = onClick)
            .semantics { selected = isSelected },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Text(
            label,
            style = (if (isSelected) Theme.Typography.Copy.captionStrong else Theme.Typography.Copy.caption),
            color = if (isSelected) Theme.textPrimary else Theme.subtleText, maxLines = 1,
        )
        Text(
            "$day",
            style = (if (isSelected) Theme.Typography.Numeral.dayStrong else Theme.Typography.Numeral.day).copy(lineHeight = 28.sp),
            color = if (isSelected) Theme.textPrimary else Theme.dayUnselected,
        )
    }
}

@Composable
private fun PlayedTodayRow(expanded: Boolean, count: Int, covers: List<String>, onClick: () -> Unit) {
    val rotation by animateFloatAsState(if (expanded) 180f else 0f, label = "chevron")
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .clickable(onClick = onClick)
            .padding(vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f).heightIn(min = 32.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(stringResource(R.string.tracklistTodayTitle), style = Theme.Typography.Copy.button, color = Theme.textPrimary)
            Text(L10nLogic.showsCount(LocalAppLanguage.current.isEnglish, count), style = Theme.Typography.Copy.textSmall, color = Theme.subtleText)
        }
        if (!expanded && covers.isNotEmpty()) {
            TracklistCovers(covers)
            Spacer(Modifier.width(Theme.Spacing.sm))
        }
        Icon(Icons.Rounded.KeyboardArrowDown, null, tint = Theme.textPrimary, modifier = Modifier.size(20.dp).rotate(rotation))
    }
}

@Composable
private fun ShowRow(
    show: Show,
    english: Boolean,
    airing: Airing?,
    isFollowing: Boolean,
    onOpen: () -> Unit = {},
    /** Already on today: no bell, and who played in place of the description once enough was recognised. */
    isPast: Boolean = false,
    tracks: List<RecognizedTrack> = emptyList(),
    onOpenTracklist: () -> Unit = {},
    onBell: () -> Unit,
) {
    val openLabel = stringResource(R.string.showOpenHint)
    // The bell keeps its own tap; the rest of the row opens the show (1.5).
    Column(
        Modifier.fillMaxWidth().clickable(onClickLabel = openLabel, onClick = onOpen).padding(vertical = Theme.Spacing.md),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        show.start, style = Theme.Typography.Numeral.day.copy(lineHeight = 28.sp),
                        color = Theme.textPrimary,
                    )
                    if (!isPast) ReminderBell(show, isFollowing, onBell)
                }
                Column(verticalArrangement = Arrangement.spacedBy(Theme.Spacing.xs)) {
                    Text(show.displayTitle, style = Theme.Typography.Heading.item.copy(lineHeight = 22.sp), color = Theme.textPrimary)
                    if (airing != null || show.hostName != null) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                            airing?.let { AiringTag(it) }
                            show.hostName?.let { Text(it, style = Theme.Typography.Copy.label, color = Theme.textPrimary) }
                        }
                    }
                }
            }
            ShowArtwork(show, Modifier.size(80.dp).clip(RoundedCornerShape(Theme.Radius.tile)))
        }
        val artists = if (isPast) Tracklist.leadArtists(tracks) else null
        if (artists != null) PlayedLine(artists, Tracklist.covers(tracks), onOpenTracklist)
        else show.localizedSummary(english)?.let {
            Text(it, style = Theme.Typography.Copy.body.copy(lineHeight = 20.sp), color = Theme.mutedText, maxLines = 2)
        }
    }
}

/** "Hráli Donald Byrd, Prodigy, Redman a další" with the covers. */
@Composable
private fun PlayedLine(artists: List<String>, covers: List<String>, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .clickable(onClickLabel = stringResource(R.string.tracklistOpenHint), role = Role.Button, onClick = onClick),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        if (covers.isNotEmpty()) TracklistCovers(covers)
        val lead = stringResource(R.string.tracklistArtistsLead)
        val more = stringResource(R.string.tracklistArtistsMore)
        Text(
            buildAnnotatedString {
                append("$lead ")
                withStyle(SpanStyle(color = Theme.textPrimary, fontWeight = FontWeight.Bold)) { append(artists.joinToString(", ")) }
                append(" $more")
            },
            style = Theme.Typography.Copy.body.copy(lineHeight = 20.sp), color = Theme.mutedText, maxLines = 2, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )
    }
}

/** The bell after a show's time: red and filled when the show's start is announced (`ReminderBellButton`). */
@Composable
fun ReminderBell(show: Show, isOn: Boolean, onClick: () -> Unit) {
    val label = stringResource(R.string.reminderBellLabel, show.displayTitle)
    Box(
        Modifier
            // A 48 dp touch target around the 19 dp glyph.
            .size(48.dp)
            .clickable(role = Role.Switch, onClick = onClick)
            .semantics { contentDescription = label; selected = isOn },
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            if (isOn) Icons.Rounded.Notifications else Icons.Rounded.NotificationsNone, null,
            tint = if (isOn) Theme.liveRed else Theme.mutedText, modifier = Modifier.size(19.dp),
        )
    }
}

/** The show's bundled photo, else its photo from the web, else the brand placeholder (`ShowArtworkView`). */
@Composable
fun ShowArtwork(show: Show, modifier: Modifier) {
    val bundled = SharedImages.drawable(show.artworkName)
    when {
        bundled != null -> Image(painterResource(bundled), null, modifier, contentScale = ContentScale.Crop)
        show.imageURL != null -> AsyncImage(show.imageURL, null, modifier.background(Theme.brandPurple), contentScale = ContentScale.Crop)
        else -> ShowArtworkPlaceholder(modifier)
    }
}
