package cz.slowdownradijo.app.shows

import android.content.Intent
import android.net.Uri
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBackIos
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.repeatOnLifecycle
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.analytics.AnalyticsEvent
import cz.slowdownradijo.app.app
import cz.slowdownradijo.app.data.Reruns
import cz.slowdownradijo.app.data.ScheduleDay
import cz.slowdownradijo.app.data.SharedImages
import cz.slowdownradijo.app.data.Show
import cz.slowdownradijo.app.data.ShowInfo
import cz.slowdownradijo.app.data.ShowSlots
import cz.slowdownradijo.app.data.spotifySearchUrl
import cz.slowdownradijo.app.home.ReminderBell
import cz.slowdownradijo.app.home.ShowArtwork
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.ui.components.AiringTag
import cz.slowdownradijo.app.ui.components.HeaderIconButton
import cz.slowdownradijo.app.ui.components.ListDivider
import cz.slowdownradijo.app.ui.components.ListRowChevron
import cz.slowdownradijo.app.ui.components.ToastHost
import cz.slowdownradijo.app.ui.theme.Theme
import kotlinx.coroutines.launch
import java.time.Instant

/** A page in the show sheet: the show, or a host opened from it (and their shows from there). */
private sealed interface ShowPage {
    class OfShow(val show: Show, val tracklist: ShowTracklistState) : ShowPage
    data class OfHost(val host: ShowInfo.Host) : ShowPage
}

/**
 * The show's page (1.5) as a full-height sheet, as `ShowDetailView.swift` on iOS: a show
 * opens a host's profile and a host one of their shows, back goes back through them.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ShowSheet(
    show: Show,
    followed: Set<String>,
    onBell: (Show) -> Unit,
    /** Opens on the tracklist of the broadcast that started then (1.8). */
    tracklistOf: Instant? = null,
    onDismiss: () -> Unit,
) {
    val context = LocalContext.current
    val app = context.app
    val days by app.schedule.days.collectAsStateWithLifecycle()
    fun page(of: Show, broadcast: Instant? = null) = ShowPage.OfShow(of, ShowTracklistState(app.tracklists, of.id, broadcast))
    val stack = remember(show.id, tracklistOf) { mutableStateListOf<ShowPage>(page(show, tracklistOf)) }
    LaunchedEffect(Unit) { if (tracklistOf != null) app.analytics.track(AnalyticsEvent.TracklistOpened(show.id, "home")) }
    val back: () -> Unit = { if (stack.size > 1) stack.removeAt(stack.lastIndex) else onDismiss() }
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Theme.background,
        shape = RoundedCornerShape(topStart = Theme.Radius.sheet, topEnd = Theme.Radius.sheet),
    ) {
        BackHandler(enabled = stack.size > 1, onBack = back)
        ToastHost {
            Box(Modifier.fillMaxHeight(0.94f)) {
                when (val page = stack.last()) {
                    is ShowPage.OfShow -> {
                        LaunchedEffect(page.show.id) { app.analytics.track(AnalyticsEvent.ShowOpened(page.show.id)) }
                        val tracklist = page.tracklist
                        val lifecycle = LocalLifecycleOwner.current.lifecycle
                        var attempt by remember(page) { mutableIntStateOf(0) }
                        val scope = rememberCoroutineScope()
                        LaunchedEffect(page) { if (!tracklist.ui.isOpen) tracklist.loadBroadcasts() }
                        // Only while on screen: the radio keeps the app running in the background.
                        LaunchedEffect(page, tracklist.ui.isOpen, tracklist.ui.day, attempt) {
                            if (tracklist.ui.isOpen) lifecycle.repeatOnLifecycle(Lifecycle.State.STARTED) { tracklist.follow() }
                        }
                        ShowDetailContent(
                            page.show, app.showInfo, days, Instant.now(),
                            isOnAir = app.schedule.currentShow()?.id == page.show.id,
                            isFollowing = page.show.id in followed,
                            onBell = { onBell(page.show) },
                            onHost = { stack.add(ShowPage.OfHost(it)) },
                            isRoot = stack.size == 1,
                            onClose = back,
                            tracklist = tracklist.ui,
                            tracklistActions = TracklistActions(
                                onTab = { open ->
                                    if (open && !tracklist.ui.isOpen) app.analytics.track(AnalyticsEvent.TracklistOpened(page.show.id, "tab"))
                                    tracklist.open(open)
                                },
                                onDay = tracklist::select,
                                onToggle = tracklist::toggle,
                                onCalendar = { scope.launch { tracklist.loadAll() } },
                                onRetry = { attempt++ },
                                songs = rememberSongActions("tracklist"),
                            ),
                        )
                    }
                    is ShowPage.OfHost -> {
                        LaunchedEffect(page.host.id) { app.analytics.track(AnalyticsEvent.HostOpened(page.host.id)) }
                        HostProfileContent(
                            page.host, app.showInfo, days,
                            onShow = { stack.add(page(it)) },
                            onLink = { link ->
                                app.analytics.track(AnalyticsEvent.LinkOpened("host_${link.kind}"))
                                runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(link.url))) }
                            },
                            onBack = back,
                        )
                    }
                }
            }
        }
    }
}

/** The show's page: photo and name, when it's next on and the bell, what it's about, when it's on, who makes it. */
@Composable
fun ShowDetailContent(
    show: Show,
    info: ShowInfo,
    days: List<ScheduleDay>,
    now: Instant,
    isOnAir: Boolean,
    isFollowing: Boolean,
    onBell: () -> Unit,
    onHost: (ShowInfo.Host) -> Unit,
    isRoot: Boolean = true,
    onClose: () -> Unit = {},
    tracklist: TracklistUi = TracklistUi(),
    tracklistActions: TracklistActions = TracklistActions(),
) {
    val english = LocalAppLanguage.current.isEnglish
    val today = stringResource(R.string.showToday)
    val tomorrow = stringResource(R.string.showTomorrow)
    PageColumn {
        if (isRoot) {
            Row { Spacer(Modifier.weight(1f)); HeaderIconButton(Icons.Rounded.Close, stringResource(R.string.close), onClose) }
        } else {
            HeaderIconButton(Icons.AutoMirrored.Rounded.ArrowBackIos, stringResource(R.string.close), onClose)
        }

        Row(horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.md)) {
            ShowArtwork(show, Modifier.size(112.dp).clip(RoundedCornerShape(Theme.Radius.toast)))
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(show.displayTitle, style = Theme.Typography.Heading.page, color = Theme.textPrimary, modifier = Modifier.semantics { heading() })
                show.hostName?.let { Text(it, style = Theme.Typography.Copy.row, color = Theme.mutedText) }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.weight(1f)) {
                        if (isOnAir) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                Box(Modifier.size(8.dp).background(Theme.liveRed, CircleShape))
                                Text(stringResource(R.string.showOnAirNow), style = Theme.Typography.Copy.labelStrong, color = Theme.liveText)
                            }
                        } else {
                            ShowSlots.nextAiring(show.id, days, now, today, tomorrow, english)?.let {
                                Text(stringResource(R.string.showNextAiring, it), style = Theme.Typography.Copy.labelBold, color = Theme.subtleText)
                            }
                        }
                    }
                    ReminderBell(show, isFollowing, onBell)
                }
            }
        }

        if (tracklist.showsTabs) ShowDetailTabs(tracklist.isOpen, tracklistActions.onTab)
        if (tracklist.isOpen) {
            ShowTracklist(show.displayTitle, tracklist, now, tracklistActions)
            return@PageColumn
        }

        info.about(show, english)?.let {
            Text(it, style = Theme.Typography.Copy.reading.copy(lineHeight = 24.sp), color = Theme.textPrimary.copy(alpha = 0.92f))
        }

        val slots = ShowSlots.slots(show.id, days)
        if (slots.isNotEmpty()) {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                SectionTitle(stringResource(R.string.showWhenTitle))
                if (slots.size > 4) {
                    Text(stringResource(R.string.showEveryDay), style = Theme.Typography.Copy.body, color = Theme.mutedText)
                } else {
                    Column(Modifier.fillMaxWidth().background(Theme.statsCard, RoundedCornerShape(Theme.Radius.toast))) {
                        slots.forEachIndexed { index, slot ->
                            Row(
                                Modifier.fillMaxWidth().heightIn(min = 44.dp).padding(horizontal = 14.dp).semantics(mergeDescendants = true) {},
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Row(Modifier.weight(1f), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    Text(ShowSlots.daysLabel(slot.weekdays, english), style = Theme.Typography.Copy.row, color = Theme.textPrimary)
                                    // Only when the slot is the same on all its days.
                                    slot.weekdays.map { Reruns.shared.airing(show.id, Reruns.Slot(it, slot.start)) }.distinct().singleOrNull()?.let { AiringTag(it) }
                                }
                                Text(ShowSlots.timeLabel(slot), style = Theme.Typography.Copy.row.copy(fontFeatureSettings = "tnum"), color = Theme.mutedText)
                            }
                            if (index < slots.size - 1) HorizontalDivider(color = Theme.statsCardRaised)
                        }
                    }
                }
            }
        }

        val hosts = info.hosts(show)
        if (hosts.isNotEmpty()) {
            Column {
                SectionTitle(stringResource(R.string.showHostsTitle), Modifier.padding(bottom = Theme.Spacing.xs))
                val hint = stringResource(R.string.hostOpenHint)
                hosts.forEach { host ->
                    ListDivider()
                    Row(
                        Modifier.fillMaxWidth().clickable(onClickLabel = hint, role = Role.Button) { onHost(host) }.padding(vertical = 14.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.md),
                    ) {
                        HostAvatar(host, 52.dp)
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Theme.Spacing.xs)) {
                            Text(host.name, style = Theme.Typography.Heading.item, color = Theme.textPrimary)
                            Text(host.role.text(english), style = Theme.Typography.Copy.text, color = Theme.subtleText)
                        }
                        ListRowChevron()
                    }
                }
                ListDivider()
            }
        }
    }
}

/** A host's profile: photo, name, what they do, a few lines about them, their links and shows. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun HostProfileContent(
    host: ShowInfo.Host,
    info: ShowInfo,
    days: List<ScheduleDay>,
    onShow: (Show) -> Unit,
    onLink: (ShowInfo.Link) -> Unit,
    onBack: () -> Unit,
) {
    val english = LocalAppLanguage.current.isEnglish
    PageColumn {
        HeaderIconButton(Icons.AutoMirrored.Rounded.ArrowBackIos, stringResource(R.string.close), onBack)
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.md)) {
            HostAvatar(host, 96.dp)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Theme.Spacing.xs)) {
                Text(host.name, style = Theme.Typography.Heading.page, color = Theme.textPrimary, modifier = Modifier.semantics { heading() })
                Text(host.role.text(english), style = Theme.Typography.Copy.row, color = Theme.mutedText)
            }
        }
        host.bio?.let {
            Text(it.text(english), style = Theme.Typography.Copy.reading.copy(lineHeight = 24.sp), color = Theme.textPrimary.copy(alpha = 0.92f))
        }
        if (host.links.isNotEmpty()) {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                SectionTitle(stringResource(R.string.hostLinksTitle))
                FlowRow(horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm), verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
                    host.links.forEach { link ->
                        Row(
                            Modifier
                                .heightIn(min = 48.dp)
                                .clip(CircleShape)
                                .background(Theme.statsCardRaised)
                                .clickable(role = Role.Button) { onLink(link) }
                                .padding(horizontal = 14.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            Text(link.title, style = Theme.Typography.Copy.link, color = Theme.textPrimary)
                            Icon(Icons.AutoMirrored.Rounded.OpenInNew, contentDescription = null, tint = Theme.textPrimary, modifier = Modifier.size(14.dp))
                        }
                    }
                }
            }
        }
        val shows = info.shows(host, days)
        if (shows.isNotEmpty()) {
            Column {
                SectionTitle(stringResource(R.string.hostShowsTitle), Modifier.padding(bottom = Theme.Spacing.xs))
                val hint = stringResource(R.string.showOpenHint)
                val everyDay = stringResource(R.string.showEveryDay)
                shows.forEach { show ->
                    ListDivider()
                    Row(
                        Modifier.fillMaxWidth().clickable(onClickLabel = hint, role = Role.Button) { onShow(show) }.padding(vertical = 14.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.md),
                    ) {
                        ShowArtwork(show, Modifier.size(56.dp).clip(RoundedCornerShape(Theme.Radius.tile)))
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Theme.Spacing.xs)) {
                            Text(show.displayTitle, style = Theme.Typography.Heading.item, color = Theme.textPrimary)
                            val slots = ShowSlots.slots(show.id, days)
                            Text(
                                if (slots.size > 4) everyDay else slots.joinToString(" · ") { "${ShowSlots.daysLabel(it.weekdays, english)} ${ShowSlots.timeLabel(it)}" },
                                style = Theme.Typography.Copy.text, color = Theme.subtleText, maxLines = 2,
                            )
                        }
                        ListRowChevron()
                    }
                }
                ListDivider()
            }
        }
    }
}

/** The host's photo in a circle, or their initials where there's none. */
@Composable
fun HostAvatar(host: ShowInfo.Host, size: Dp) {
    val image = SharedImages.drawable(host.imageName)
    if (image != null) {
        Image(painterResource(image), contentDescription = null, contentScale = ContentScale.Crop, modifier = Modifier.size(size).clip(CircleShape))
    } else {
        Box(Modifier.size(size).clip(CircleShape).background(Theme.liveRed.copy(alpha = 0.35f)), contentAlignment = Alignment.Center) {
            Text(host.initials, style = Theme.Typography.manrope(size.value * 0.34f, FontWeight.ExtraBold), color = Theme.textPrimary)
        }
    }
}

@Composable
private fun SectionTitle(text: String, modifier: Modifier = Modifier) {
    Text(text, style = Theme.Typography.Heading.section, color = Theme.textPrimary, modifier = modifier.semantics { heading() })
}

@Composable
private fun PageColumn(content: @Composable () -> Unit) {
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = Theme.Spacing.page)
            .padding(top = Theme.Spacing.xs, bottom = Theme.Spacing.xl)
            .navigationBarsPadding(),
        verticalArrangement = Arrangement.spacedBy(Theme.Spacing.lg),
    ) { content() }
}
