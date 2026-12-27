package cz.slowdownradijo.app.home

import androidx.compose.material.icons.rounded.Smartphone
import androidx.compose.material.icons.rounded.TabletMac
import androidx.compose.material.icons.rounded.LaptopMac
import androidx.compose.material.icons.Icons
import androidx.compose.ui.draw.clip
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.mutableStateOf
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.runtime.LaunchedEffect
import cz.slowdownradijo.app.ui.components.Motion
import cz.slowdownradijo.app.ui.components.OnAirBadge
import cz.slowdownradijo.app.data.RecentSong
import cz.slowdownradijo.app.data.SavedSong
import cz.slowdownradijo.app.shows.HEART_WIDTH
import cz.slowdownradijo.app.shows.SongActions
import cz.slowdownradijo.app.shows.SongHeart
import cz.slowdownradijo.app.shows.SongTouchArea
import androidx.compose.foundation.layout.requiredHeight
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.ui.layout.layout
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import cz.slowdownradijo.app.l10n.AppLanguage
import kotlinx.coroutines.delay
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.shrinkVertically
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.windowInsetsTopHeight
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.material3.Icon
import androidx.compose.ui.semantics.Role
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.data.SongLine
import cz.slowdownradijo.app.player.AudioOutputInfo
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.player.PlaybackState
import cz.slowdownradijo.app.ui.components.Hamburger
import cz.slowdownradijo.app.ui.components.LocalAnimationsEnabled
import cz.slowdownradijo.app.winter.WinterBauble
import cz.slowdownradijo.app.winter.winterSnow
import cz.slowdownradijo.app.ui.components.LocalReduceMotion
import cz.slowdownradijo.app.ui.theme.Theme
import java.time.Duration
import java.time.Instant
import cz.slowdownradijo.app.ui.theme.contentColumn

/** Everything the home screen draws, so screenshot tests can set it. */
data class HomeUi(
    val onAir: OnAir,
    val playback: PlaybackState,
    val sleepTimerFireAt: Instant?,
    val now: Instant,
    val output: AudioOutputInfo = AudioOutputInfo.phone,
    /** The songs before the one playing now from the stream's log, newest first (`RecentSongs`), when [OnAir.songLine] has none itself. */
    val earlierSongs: List<RecentSong> = emptyList(),
    /** "Zimní vzhled" ([cz.slowdownradijo.app.winter.WinterSeason]): snow in the header, the bauble on the logo. */
    val winter: Boolean = false,
    /** "Budík s rádiem", for the line under the sleep timer. */
    val alarm: cz.slowdownradijo.app.alarm.RadioAlarmSettings = cz.slowdownradijo.app.alarm.RadioAlarmSettings(),
    /** Another device of the account that plays (its kind: iphone, mac…), 1.6. */
    val playingElsewhere: String? = null,
    /** How many listen now (1.8); set for admins only. */
    val liveListeners: cz.slowdownradijo.app.stats.LiveListeners.Snapshot? = null,
    /** A show's name by its id, for the songs saved from the header. */
    val showNames: Map<String, String> = emptyMap(),
)

class HomeActions(
    val togglePlay: () -> Unit = {},
    val openSleepTimer: () -> Unit = {},
    /** The song's: Spotify, Apple Music, the heart. */
    val songs: SongActions = SongActions(),
    val openMenu: () -> Unit = {},
    val openStats: () -> Unit = {},
    val openOutputPicker: () -> Unit = {},
    val openAlarm: () -> Unit = {},
    /** The show on air's page (1.5). */
    val openShow: (cz.slowdownradijo.app.data.Show) -> Unit = {},
    /** "Pustit tady" (1.6). */
    val listenHere: () -> Unit = {},
)

/**
 * The home screen, as `HomeView.swift`. Phase 1: the header (Figma
 * "Homepage — kompaktní seznam"): the menu and ON-AIR, the logo, the
 * compact player (cover with equalizer, the show and host, the song) and
 * the player controls, with the clouds drifting behind.
 */
@Composable
fun HomeScreen(ui: HomeUi, actions: HomeActions, below: @Composable ColumnScope.() -> Unit = {}) {
    val isPlaying = ui.playback == PlaybackState.Playing
    Box(
        Modifier
            .fillMaxSize()
            .background(Theme.background)
    ) {
        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .headerClouds(isPlaying)
                // In front of the clouds, behind everything else.
                .winterSnow(ui.winter)
                .contentColumn()
                .padding(horizontal = Theme.Spacing.page)
                .navigationBarsPadding()
                .padding(bottom = Theme.Spacing.xl),
        ) {
            Spacer(Modifier.windowInsetsTopHeight(WindowInsets.statusBars))
            NowPlayingHeader(ui, actions)
            below()
        }
    }
}

@Composable
private fun NowPlayingHeader(ui: HomeUi, actions: HomeActions) {
    val show = ui.onAir.show
    val isPlaying = ui.playback == PlaybackState.Playing
    Column {
        // The 66-high header bar, the logo hanging 22 below its top between the pills.
        Box(Modifier.fillMaxWidth()) {
            AppHeader(hostedShowOnAir = show?.hostName != null, onMenu = actions.openMenu)
            Image(
                painterResource(R.drawable.brand_logo), contentDescription = null,
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .padding(top = Theme.Spacing.lg)
                    .size(80.dp, 67.dp),
            )
            // Admins only. Under ON-AIR when it's there; the logo leaves no room beside it.
            ui.liveListeners?.let {
                cz.slowdownradijo.app.stats.LiveListenersChip(
                    it, actions.openStats,
                    Modifier.align(Alignment.TopEnd).padding(top = if (show?.hostName != null) 54.dp else Theme.Spacing.md),
                )
            }
            if (ui.winter) {
                WinterBauble(
                    Modifier
                        .align(Alignment.TopCenter)
                        .padding(top = Theme.Spacing.lg)
                        .size(80.dp, 67.dp),
                )
            }
        }
        Spacer(Modifier.height(22.dp + 67.dp + 10.dp - 66.dp))

        ShowRow(ui, actions.openShow)

        AnimatedVisibility(
            visible = ui.onAir.songLine != null,
            enter = fadeIn() + expandVertically(),
            exit = fadeOut() + shrinkVertically(),
        ) {
            ui.onAir.songLine?.let { line ->
                SongHistoryLine(line, line.earlier ?: ui.earlierSongs, ui.now, Modifier.padding(top = Theme.Spacing.md), actions.songs) { song ->
                    // A song from the stream's titles is the show's on air.
                    val showId = song.showId ?: ui.onAir.show?.id
                    val name = ui.showNames[showId] ?: ui.onAir.show?.takeIf { it.id == showId }?.displayTitle
                    SavedSong(song.artist, song.title, song.artworkUrl, song.appleMusicUrl, showId, name, song.playedAt)
                }
            }
        }

        Column(Modifier.padding(top = Theme.Spacing.md), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            if (show != null) ShowProgressBar(show, ui.onAir.progress, isPlaying)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(20.dp)) {
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
                    if (show != null) {
                        Text(
                            remainingLabel(ui.onAir.showEnd, ui.now),
                            style = Theme.Typography.Copy.body.tabular(),
                            color = Theme.mutedText, maxLines = 1,
                        )
                    }
                    SleepTimerLink(ui.sleepTimerFireAt, ui.now, actions.openSleepTimer)
                    cz.slowdownradijo.app.alarm.RadioAlarmLink(ui.alarm, actions.openAlarm)
                }
                // Where it plays, next to whether it plays.
                Row(horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.md)) {
                    OutputPickerButton(ui.output, actions.openOutputPicker)
                    PlayButton(ui.playback, actions.togglePlay)
                }
            }
            StatusLabel(ui.playback)

            // Another of the listener's devices plays (1.6).
            val elsewhere = ui.playingElsewhere.takeIf { ui.playback != PlaybackState.Playing && ui.playback != PlaybackState.Connecting }
            AnimatedVisibility(
                visible = elsewhere != null,
                enter = fadeIn() + expandVertically(),
                exit = fadeOut() + shrinkVertically(),
            ) {
                var shown by remember { mutableStateOf(elsewhere) }
                if (elsewhere != null) shown = elsewhere
                shown?.let { PlayingElsewhere(it, actions.listenHere) }
            }
        }
    }
}

/**
 * "Hraje na tvém Macu · Pustit tady" (`PlayingElsewhereView.swift`): another
 * device of the account plays, this one doesn't.
 */
@Composable
private fun PlayingElsewhere(kind: String, onListenHere: () -> Unit) {
    val label = stringResource(
        when (kind) {
            "iphone" -> R.string.listeningOnIPhone
            "ipad" -> R.string.listeningOnIPad
            "mac" -> R.string.listeningOnMac
            "android_phone" -> R.string.listeningOnAndroidPhone
            "android_tablet" -> R.string.listeningOnAndroidTablet
            else -> R.string.listeningOnOtherDevice
        },
    )
    val icon = when (kind) {
        "mac" -> Icons.Rounded.LaptopMac
        "ipad", "android_tablet" -> Icons.Rounded.TabletMac
        else -> Icons.Rounded.Smartphone
    }
    val hint = stringResource(R.string.listenHereHint)
    Row(
        Modifier
            .fillMaxWidth()
            .clip(CircleShape)
            .background(Theme.hairline(0.08f))
            .padding(start = 14.dp, end = 6.dp, top = 6.dp, bottom = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        androidx.compose.material3.Icon(icon, contentDescription = null, tint = Theme.liveRed, modifier = Modifier.size(16.dp))
        Text(label, style = Theme.Typography.Copy.labelBold, color = Theme.textPrimary, maxLines = 1, modifier = Modifier.weight(1f))
        Text(
            stringResource(R.string.listenHere),
            style = Theme.Typography.Copy.captionStrong,
            color = androidx.compose.ui.graphics.Color.White,
            modifier = Modifier
                .clip(CircleShape)
                .background(Theme.liveRed)
                .clickable(onClick = onListenHere)
                .semantics { contentDescription = hint }
                .padding(horizontal = 12.dp, vertical = 6.dp),
        )
    }
}

/** MENU on the left, ON-AIR on the right while a hosted show is on (`AppHeaderView.swift`). */
@Composable
fun AppHeader(hostedShowOnAir: Boolean, onMenu: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 66.dp)
            .padding(vertical = Theme.Spacing.md),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        MenuButton(onMenu)
        Spacer(Modifier.weight(1f))
        if (hostedShowOnAir) OnAirBadge(filled = false)
    }
}

@Composable
private fun remainingLabel(end: Instant?, now: Instant): String {
    val english = LocalAppLanguage.current.isEnglish
    val minutes = end?.let { (Duration.between(now, it).toMillis() + 59_999) / 60_000 } ?: 0
    if (minutes <= 0) return stringResource(R.string.showEndingNow)
    return stringResource(R.string.showEndsIn, L10nLogic.remaining(english, (minutes / 60).toInt(), (minutes % 60).toInt()))
}

/** The cover with its equalizer, 14, then the show's own title and host. */
@Composable
private fun ShowRow(ui: HomeUi, openShow: (cz.slowdownradijo.app.data.Show) -> Unit = {}) {
    val show = ui.onAir.show
    val english = LocalAppLanguage.current.isEnglish
    val openLabel = stringResource(R.string.showOpenHint)
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        NowPlayingCover(show, ui.playback == PlaybackState.Playing)
        Column(
            Modifier.weight(1f).heightIn(min = 48.dp).then(
                if (show != null) Modifier.clickable(onClickLabel = openLabel) { openShow(show) } else Modifier,
            ),
            verticalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Text(
                show?.displayTitle ?: show?.localizedName(english) ?: NowPlayingModel.STATION,
                style = Theme.Typography.Heading.hero.copy(lineHeight = 25.2.sp),
                color = Theme.textPrimary, maxLines = 3, overflow = TextOverflow.Ellipsis,
            )
            show?.hostName?.let { host ->
                Text(
                    "${stringResource(R.string.hostedByKicker)} $host",
                    style = Theme.Typography.Copy.label, color = Theme.mutedText, maxLines = 2,
                )
            }
            ui.onAir.airing?.let { cz.slowdownradijo.app.ui.components.OnAirAiringLine(it, ui.onAir.rerunOf, ui.now) }
        }
    }
}

/**
 * The song line under the show (`SongHistoryLine.swift`, compact): the
 * song playing now and, swiped sideways, the ones before it, each opening
 * its own Spotify search, with how long ago it played under it. After the
 * last one a note says there are no earlier ones here. Swiping right goes
 * back in time; left alone for 10 seconds it slides back to the song
 * playing now. When nothing is recognised right now it stays on the last
 * song, with how long ago it played. A pager, so sideways swipes are told apart from the page's
 * vertical scroll and a swipe never counts as a tap.
 */
@Composable
private fun SongHistoryLine(
    line: SongLine,
    earlier: List<RecentSong>,
    now: Instant,
    modifier: Modifier,
    actions: SongActions,
    saved: (RecentSong) -> SavedSong,
) {
    /** The height of each page's song without "před 6 min", for the heart beside it. */
    val songHeights = remember { mutableStateMapOf<Int, Int>() }
    val pages = if (earlier.isEmpty()) 1 else earlier.size + 2
    val pager = rememberPagerState { pages }
    // A new song playing now: back to it.
    LaunchedEffect(line.song.track) { if (pager.currentPage != 0) pager.scrollToPage(0) }
    LaunchedEffect(pager.settledPage) {
        if (pager.settledPage == 0) return@LaunchedEffect
        delay(10_000)
        pager.animateScrollToPage(0, animationSpec = Motion.smoothOut(Motion.VERY_SLOW))
    }
    Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.Top) {
        HorizontalPager(
            state = pager,
            // Page 0, the song playing now, on the right; the oldest on the left.
            reverseLayout = true,
            userScrollEnabled = earlier.isNotEmpty(),
            verticalAlignment = Alignment.Top,
            modifier = Modifier.weight(1f).overhang(SONG_TOUCH_PADDING).animateContentSize(),
        ) { page ->
            when {
                page == 0 && line.isPlaying -> SongLink(saved(line.song), actions, SONG_TOUCH_PADDING) { songHeights[page] = it }
                page <= earlier.size -> {
                    val song = if (page == 0) line.song else earlier[page - 1]
                    val english = LocalAppLanguage.current == AppLanguage.EN
                    Column {
                        SongLink(saved(song), actions, Theme.Spacing.xs) { songHeights[page] = it }
                        Text(
                            L10nLogic.playedAgo(english, Duration.between(song.playedAt, now).toMinutes().toInt()),
                            style = Theme.Typography.Copy.label,
                            color = Theme.mutedText,
                            modifier = Modifier.padding(bottom = SONG_TOUCH_PADDING),
                        )
                    }
                }
                else -> Text(
                    stringResource(R.string.noEarlierSongs),
                    style = Theme.Typography.Copy.body.copy(lineHeight = 20.3.sp),
                    color = Theme.mutedText,
                    modifier = Modifier.fillMaxWidth().padding(vertical = SONG_TOUCH_PADDING),
                )
            }
        }
        // The heart of the song showing. Beside the pages, not in them: a page is
        // cut to its line of text, and the heart needs more to be easy to hit.
        val page = pager.currentPage
        val shown = if (page == 0) line.song else earlier.getOrNull(page - 1)
        if (shown == null) {
            Spacer(Modifier.width(HEART_WIDTH))
        } else {
            val height = songHeights[page]?.let { with(LocalDensity.current) { it.toDp() } } ?: 20.dp
            Box(Modifier.height(height), contentAlignment = Alignment.Center) { SongHeart(saved(shown), actions, Modifier.requiredHeight(48.dp)) }
        }
    }
}

/** Above and below the song line, so one line of text is 48 dp to the touch. */
private val SONG_TOUCH_PADDING = 14.dp

/** Lets the content be higher by [by] above and below without taking the room. */
private fun Modifier.overhang(by: Dp) = layout { measurable, constraints ->
    val placeable = measurable.measure(constraints)
    val over = by.roundToPx()
    layout(placeable.width, (placeable.height - 2 * over).coerceAtLeast(0)) { placeable.place(0, -over) }
}

/** "Artist – Title" and the Spotify mark; opens a Spotify search. */
@Composable
private fun SongLink(song: SavedSong, actions: SongActions, below: Dp, onHeight: (Int) -> Unit) {
    val name = "${song.artist} – ${song.title}"
    SongTouchArea(song, name, actions) {
        Row(
            Modifier.fillMaxWidth().padding(top = SONG_TOUCH_PADDING, bottom = below).onSizeChanged { onHeight(it.height) },
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm),
        ) {
            Text(
                name,
                style = Theme.Typography.Copy.body.copy(lineHeight = 20.3.sp),
                color = Theme.textPrimary, maxLines = 2, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f),
            )
            Image(painterResource(R.drawable.spotify_icon), contentDescription = null, modifier = Modifier.size(19.dp, 19.6.dp))
        }
    }
}

@Composable
private fun StatusLabel(state: PlaybackState) {
    val style = Theme.Typography.Copy.caption
    when (state) {
        PlaybackState.Error -> Text(stringResource(R.string.streamInterrupted), style = style, color = Theme.statusError)
        PlaybackState.Connecting -> Text(stringResource(R.string.connecting), style = style, color = Theme.lavender)
        else -> Unit
    }
}

@Composable
private fun MenuButton(onClick: () -> Unit) {
    val label = stringResource(R.string.hubTitle)
    Row(
        Modifier
            .clickable(onClick = onClick)
            .semantics { contentDescription = label }
            .padding(start = 12.dp, end = 10.dp, top = Theme.Spacing.sm, bottom = Theme.Spacing.sm),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Hamburger(Theme.textPrimary)
        Text(label.uppercase(), style = Theme.Typography.Copy.labelStrong, color = Theme.textPrimary)
    }
}
