package cz.slowdownradijo.app.shows

import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.zIndex
import coil3.compose.AsyncImage
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.data.RecognizedTrack
import cz.slowdownradijo.app.data.Tracklist
import cz.slowdownradijo.app.data.TracklistBroadcast
import cz.slowdownradijo.app.data.TracklistService
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.ui.components.ListDivider
import cz.slowdownradijo.app.ui.components.LocalAnimationsEnabled
import cz.slowdownradijo.app.ui.components.SecondaryActionButton
import cz.slowdownradijo.app.ui.theme.Theme
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.delay
import java.time.Instant

/** The show page's Tracklist tab: the show's broadcasts and the chosen one's songs. */
data class TracklistUi(
    val isOpen: Boolean = false,
    val broadcasts: List<TracklistBroadcast> = emptyList(),
    val selected: Instant? = null,
    /** `null` until loaded. */
    val tracks: List<RecognizedTrack>? = null,
    val failed: Boolean = false,
) {
    /** The tabs come once there is a tracklist to show. */
    val showsTabs: Boolean get() = isOpen || broadcasts.isNotEmpty()
    val broadcast: TracklistBroadcast? get() = broadcasts.firstOrNull { it.startsAt == selected }
}

class TracklistActions(
    val onTab: (tracklist: Boolean) -> Unit = {},
    val onBroadcast: (TracklistBroadcast) -> Unit = {},
    val onSpotify: (RecognizedTrack) -> Unit = {},
    val onAppleMusic: (RecognizedTrack) -> Unit = {},
    val onRetry: () -> Unit = {},
)

/** Loads one show's [TracklistUi] (`ShowTracklistModel` on iOS). [broadcast]: the airing to open on. */
class ShowTracklistState(private val service: TracklistService, private val showId: String, broadcast: Instant?) {
    var ui by mutableStateOf(TracklistUi(isOpen = broadcast != null, selected = broadcast))
        private set

    fun open(tracklist: Boolean) { ui = ui.copy(isOpen = tracklist) }

    fun select(broadcast: TracklistBroadcast) {
        if (broadcast.startsAt != ui.selected) ui = ui.copy(selected = broadcast.startsAt, tracks = null, failed = false)
    }

    suspend fun loadBroadcasts() {
        val loaded = attempt { service.broadcasts(showId) } ?: return
        ui = ui.copy(broadcasts = loaded, selected = ui.selected ?: loaded.firstOrNull()?.startsAt)
    }

    private suspend fun loadTracks() {
        val startsAt = ui.selected ?: return
        val loaded = attempt { service.tracks(showId, startsAt) }
        // Another broadcast may have been chosen meanwhile.
        if (ui.selected != startsAt) return
        ui = if (loaded != null) ui.copy(tracks = loaded, failed = false) else ui.copy(failed = ui.tracks == null)
    }

    /** Loads the chosen broadcast and, while it's on air, keeps it current. */
    suspend fun follow() {
        ui = ui.copy(failed = false)
        if (ui.broadcasts.isEmpty()) loadBroadcasts()
        loadTracks()
        while (ui.broadcast?.isLive(Instant.now()) == true) {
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
}

/** "O pořadu | Tracklist" with the sliding pill. */
@Composable
fun ShowDetailTabs(tracklist: Boolean, onSelect: (tracklist: Boolean) -> Unit) {
    BoxWithConstraints(Modifier.fillMaxWidth().background(Theme.statsCard, RoundedCornerShape(12.dp)).padding(4.dp)) {
        val half = maxWidth / 2
        val target = if (tracklist) half else 0.dp
        val animated by animateDpAsState(target, label = "tab")
        val offset = if (LocalAnimationsEnabled.current) animated else target
        Box(Modifier.offset(x = offset).width(half).height(TAB_HEIGHT).background(Theme.divider, RoundedCornerShape(9.dp)))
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
        modifier.height(TAB_HEIGHT).clip(RoundedCornerShape(9.dp)).clickable(role = Role.Tab, onClick = onClick).semantics { selected = isSelected },
        contentAlignment = Alignment.Center,
    ) {
        Text(
            title, style = Theme.Typography.manrope(14f, if (isSelected) FontWeight.ExtraBold else FontWeight.SemiBold),
            color = if (isSelected) Theme.textPrimary else Theme.subtleText, maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
    }
}

/** One broadcast's songs, with the picker of other broadcasts above (`ShowTracklistView`). */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ShowTracklist(ui: TracklistUi, now: Instant, actions: TracklistActions) {
    val english = LocalAppLanguage.current.isEnglish
    var choosing by remember { mutableStateOf(false) }
    val isLive = ui.broadcast?.isLive(now) == true
    Column(Modifier.fillMaxWidth()) {
        ui.broadcast?.let { broadcast ->
            val canChoose = ui.broadcasts.size > 1
            val hint = stringResource(R.string.tracklistChooseHint)
            Row(
                Modifier
                    .fillMaxWidth()
                    .then(if (canChoose) Modifier.clickable(onClickLabel = hint, role = Role.Button) { choosing = true } else Modifier)
                    .padding(bottom = 14.dp)
                    .semantics(mergeDescendants = true) {},
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(
                        if (isLive) stringResource(R.string.tracklistNow) else L10nLogic.tracklistDay(english, broadcast.startsAt, now),
                        style = Theme.Typography.Heading.item, color = Theme.textPrimary,
                    )
                    // The songs on screen, once they're here: while on air
                    // the list is newer than the broadcast's own count.
                    val songs = ui.tracks?.size ?: broadcast.songs
                    Text(
                        if (isLive) L10nLogic.tracklistLiveSummary(english, Tracklist.time(broadcast.startsAt), songs)
                        else "${Tracklist.range(broadcast)} · ${L10nLogic.songsCount(english, songs)}",
                        style = Theme.Typography.manrope(13f, FontWeight.SemiBold), color = Theme.subtleText,
                    )
                }
                if (canChoose) Icon(Icons.Rounded.KeyboardArrowDown, null, tint = Theme.textPrimary, modifier = Modifier.size(22.dp))
            }
        }
        val tracks = ui.tracks
        when {
            tracks != null && tracks.isEmpty() -> Message(stringResource(R.string.tracklistEmpty))
            tracks != null -> Songs(tracks, isLive, now, actions)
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
            shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp),
        ) {
            BroadcastPicker(ui.broadcasts, ui.selected, now) { choosing = false; actions.onBroadcast(it) }
        }
    }
}

@Composable
private fun Message(text: String) =
    Text(text, style = Theme.Typography.Copy.body, color = Theme.mutedText, modifier = Modifier.padding(vertical = Theme.Spacing.sm))

@Composable
private fun Songs(tracks: List<RecognizedTrack>, isLive: Boolean, now: Instant, actions: TracklistActions) {
    val playing = if (isLive) tracks.maxByOrNull { it.playedAt }?.takeIf { Tracklist.isPlaying(it, now) } else null
    Tracklist.rows(tracks, newestFirst = isLive).forEach { row ->
        ListDivider()
        when (row) {
            is Tracklist.Row.Song -> SongRow(row.track, row.track == playing, { actions.onSpotify(row.track) }, { actions.onAppleMusic(row.track) })
            is Tracklist.Row.Gap -> GapRow(row.minutes)
        }
    }
    ListDivider()
    Text(
        stringResource(R.string.tracklistNote), style = Theme.Typography.manrope(13f, FontWeight.Normal), color = Theme.subtleText,
        modifier = Modifier.padding(top = 14.dp),
    )
}

/**
 * A song: when it started, its cover, title and artist. Opens a Spotify search,
 * as the song in the home page's header; the note beside it opens Apple Music,
 * which Apple asks for with ShazamKit's songs.
 */
@Composable
private fun SongRow(track: RecognizedTrack, isPlaying: Boolean, onSpotify: () -> Unit, onAppleMusic: () -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        SongLink(track, isPlaying, Modifier.weight(1f), onSpotify)
        IconButton(onClick = onAppleMusic, modifier = Modifier.size(48.dp).offset(x = 14.dp)) {
            Icon(
                Icons.Rounded.MusicNote, "${track.artist}, ${track.title}: ${stringResource(R.string.tracklistAppleMusicHint)}",
                tint = Theme.subtleText, modifier = Modifier.size(20.dp),
            )
        }
    }
}

@Composable
private fun SongLink(track: RecognizedTrack, isPlaying: Boolean, modifier: Modifier, onClick: () -> Unit) {
    val hint = stringResource(R.string.spotifyFindAction)
    Row(
        modifier.clickable(onClickLabel = hint, role = Role.Button, onClick = onClick).padding(vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text(
            Tracklist.time(track.playedAt), style = Theme.Typography.manrope(14f, FontWeight.SemiBold).copy(fontFeatureSettings = "tnum"),
            color = if (isPlaying) Theme.liveRed else Theme.subtleText, maxLines = 1, softWrap = false, modifier = Modifier.widthIn(min = TIME_WIDTH),
        )
        SongCover(track.thumbnailUrl, 52.dp, 4.dp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            if (isPlaying) Text(stringResource(R.string.tracklistPlaying), style = Theme.Typography.manrope(12f, FontWeight.ExtraBold), color = Theme.liveRed)
            Text(track.title, style = Theme.Typography.manrope(15f, FontWeight.Bold), color = Theme.textPrimary, maxLines = 2, overflow = TextOverflow.Ellipsis)
            Text(track.artist, style = Theme.Typography.manrope(13f, FontWeight.Normal), color = Theme.subtleText, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        Image(painterResource(R.drawable.spotify_icon), contentDescription = null, modifier = Modifier.size(19.dp, 19.6.dp))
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
            Text("?", style = Theme.Typography.manrope(17f, FontWeight.Bold), color = Theme.subtleText, textAlign = TextAlign.Center)
        }
        Text(stringResource(R.string.tracklistGap, minutes), style = Theme.Typography.manrope(13f, FontWeight.Normal), color = Theme.subtleText, modifier = Modifier.weight(1f))
    }
}

/** "Vysílání": the show's broadcasts by month. */
@Composable
fun BroadcastPicker(broadcasts: List<TracklistBroadcast>, selected: Instant?, now: Instant, onSelect: (TracklistBroadcast) -> Unit) {
    val english = LocalAppLanguage.current.isEnglish
    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = Theme.Spacing.lg).navigationBarsPadding(),
    ) {
        Text(
            stringResource(R.string.tracklistBroadcastsTitle), style = Theme.Typography.Heading.hero, color = Theme.textPrimary,
            modifier = Modifier.semantics { heading() },
        )
        broadcasts.groupBy { L10nLogic.tracklistMonth(english, it.startsAt) }.forEach { (month, airings) ->
            Text(
                month, style = Theme.Typography.manrope(13f, FontWeight.Bold), color = Theme.subtleText,
                modifier = Modifier.padding(top = Theme.Spacing.lg, bottom = Theme.Spacing.sm).semantics { heading() },
            )
            airings.forEach { broadcast ->
                val isSelected = broadcast.startsAt == selected
                ListDivider()
                Row(
                    Modifier
                        .fillMaxWidth()
                        .heightIn(min = 48.dp)
                        .clickable(role = Role.RadioButton) { onSelect(broadcast) }
                        .semantics { this.selected = isSelected }
                        .padding(vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        Text(
                            if (broadcast.isLive(now)) stringResource(R.string.tracklistNow) else L10nLogic.tracklistShortDay(english, broadcast.startsAt),
                            style = Theme.Typography.manrope(15f, FontWeight.Bold), color = Theme.textPrimary,
                        )
                        Text(
                            "${Tracklist.range(broadcast)} · ${L10nLogic.songsCount(english, broadcast.songs)}",
                            style = Theme.Typography.manrope(13f, FontWeight.Normal), color = Theme.subtleText,
                        )
                    }
                    if (isSelected) Icon(Icons.Rounded.Check, null, tint = Theme.liveRed, modifier = Modifier.size(20.dp))
                }
            }
        }
    }
}

/** A song's cover, or a quiet placeholder. */
@Composable
fun SongCover(url: String?, size: Dp, corner: Dp) {
    Box(Modifier.size(size).clip(RoundedCornerShape(corner)).background(Theme.statsCardRaised), contentAlignment = Alignment.Center) {
        Icon(Icons.Rounded.GraphicEq, null, tint = Theme.subtleText, modifier = Modifier.size(size * 0.42f))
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
                    .border(2.dp, Theme.background, RoundedCornerShape(7.dp))
                    .padding(2.dp),
            ) { SongCover(url, size, 5.dp) }
        }
    }
}

