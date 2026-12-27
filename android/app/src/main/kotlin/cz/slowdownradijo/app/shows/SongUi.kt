package cz.slowdownradijo.app.shows

import android.content.Intent
import android.net.Uri
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.Image
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.analytics.AnalyticsEvent
import cz.slowdownradijo.app.app
import cz.slowdownradijo.app.data.SavedSong
import cz.slowdownradijo.app.data.spotifySearchUrl
import cz.slowdownradijo.app.ui.components.LocalAnimationsEnabled
import cz.slowdownradijo.app.ui.components.LocalReduceMotion
import cz.slowdownradijo.app.ui.components.ToastCenter
import cz.slowdownradijo.app.ui.theme.Theme

/** What a song does wherever it is listed: Spotify, Apple Music and the heart (1.8). */
class SongActions(
    /** The saved songs' keys ([SavedSong.key]). */
    val saved: Set<String> = emptySet(),
    val onSpotify: (SavedSong) -> Unit = {},
    val onAppleMusic: (SavedSong) -> Unit = {},
    val onHeart: (SavedSong) -> Unit = {},
)

/** [source] for analytics: "now_playing", "tracklist", "saved". */
@Composable
fun rememberSongActions(source: String): SongActions {
    val context = LocalContext.current
    val app = context.app
    val haptics = LocalHapticFeedback.current
    val songs by app.savedSongs.songs.collectAsStateWithLifecycle()
    val saved = stringResource(R.string.songSavedToast)
    val show = stringResource(R.string.songSavedShow)
    val unsaved = stringResource(R.string.songUnsavedToast)
    val undo = stringResource(R.string.songUnsavedUndo)
    return remember(songs, source, saved) {
        fun open(url: String) { runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) } }
        SongActions(
            saved = songs.mapTo(HashSet()) { it.key },
            onSpotify = { song ->
                spotifySearchUrl(song.artist, song.title)?.let {
                    app.analytics.track(AnalyticsEvent.SpotifyOpened(song.showId, source))
                    open(it)
                }
            },
            onAppleMusic = { song ->
                app.analytics.track(AnalyticsEvent.AppleMusicOpened(song.showId, source))
                open(song.appleMusicLink)
            },
            onHeart = { song ->
                val removed = app.savedSongs.toggle(song)
                if (removed == null) {
                    haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                    app.analytics.track(AnalyticsEvent.SongSaved(song.showId, source))
                    ToastCenter.show(ToastCenter.Toast(Icons.Rounded.Favorite, saved, show, action = app.savedSongs::requestOpen))
                } else {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    app.analytics.track(AnalyticsEvent.SongUnsaved(removed.showId, source))
                    ToastCenter.show(ToastCenter.Toast(Icons.Rounded.FavoriteBorder, unsaved, undo, action = {
                        // Back to its place in the list, not to the top.
                        app.savedSongs.save(removed)
                        app.analytics.track(AnalyticsEvent.SongSaved(removed.showId, source))
                    }))
                }
            },
        )
    }
}

/** How wide the heart is in the row; its touch area goes on over the page's margin. */
val HEART_WIDTH = 48.dp

/**
 * The heart beside a song. The touch area is far bigger than the heart: 48 dp, as
 * high as the caller lets it be, and over the page's margin to its edge.
 */
@Composable
fun SongHeart(song: SavedSong, actions: SongActions, modifier: Modifier = Modifier) {
    val isSaved = song.key in actions.saved
    val label = "${stringResource(if (isSaved) R.string.songUnsave else R.string.songSave)}, ${song.artist}, ${song.title}"
    val scale = remember { Animatable(1f) }
    val animates = LocalAnimationsEnabled.current && !LocalReduceMotion.current
    var wasSaved by remember(song.key) { mutableStateOf(isSaved) }
    LaunchedEffect(song.key, isSaved) {
        if (isSaved && !wasSaved && animates) {
            scale.snapTo(0.6f)
            scale.animateTo(1f, spring(dampingRatio = 0.45f, stiffness = Spring.StiffnessMediumLow))
        }
        wasSaved = isSaved
    }
    Box(
        modifier
            .layout { measurable, constraints ->
                val over = Theme.Spacing.page.roundToPx()
                val width = HEART_WIDTH.roundToPx()
                val placeable = measurable.measure(constraints.copy(minWidth = width + over, maxWidth = width + over))
                layout(width, placeable.height) { placeable.place(0, 0) }
            }
            .clickable(role = Role.Button) { actions.onHeart(song) }
            .semantics { contentDescription = label }
            .padding(end = Theme.Spacing.page),
        contentAlignment = Alignment.CenterEnd,
    ) {
        Icon(
            if (isSaved) Icons.Rounded.Favorite else Icons.Rounded.FavoriteBorder, null,
            tint = if (isSaved) Theme.liveRed else Theme.subtleText,
            modifier = Modifier.size(24.dp).graphicsLayer { scaleX = scale.value; scaleY = scale.value },
        )
    }
}

/**
 * A song's touch area: a tap searches Spotify, holding it offers Apple Music too,
 * which Apple asks for with the songs ShazamKit recognised.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun SongTouchArea(song: SavedSong, label: String, actions: SongActions, modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    var menu by remember { mutableStateOf(false) }
    val hint = stringResource(R.string.spotifyFindAction)
    val appleMusic = stringResource(R.string.appleMusicOpenAction)
    Box(modifier) {
        Box(
            Modifier
                .fillMaxWidth()
                .combinedClickable(
                    role = Role.Button, onClickLabel = hint, onLongClickLabel = appleMusic,
                    onLongClick = { menu = true }, onClick = { actions.onSpotify(song) },
                )
                .semantics(mergeDescendants = true) { contentDescription = label },
        ) { content() }
        DropdownMenu(menu, onDismissRequest = { menu = false }, containerColor = Theme.statsCardRaised) {
            MenuItem(hint, { Image(painterResource(R.drawable.spotify_icon), null, Modifier.size(20.dp)) }) { menu = false; actions.onSpotify(song) }
            MenuItem(appleMusic, { Icon(Icons.Rounded.MusicNote, null, tint = Theme.textPrimary, modifier = Modifier.size(20.dp)) }) { menu = false; actions.onAppleMusic(song) }
        }
    }
}

@Composable
private fun MenuItem(title: String, icon: @Composable () -> Unit, onClick: () -> Unit) =
    DropdownMenuItem({ Text(title, style = Theme.Typography.Copy.body, color = Theme.textPrimary) }, onClick, leadingIcon = icon)

/** A song in a list: its cover, title, artist and what goes under them, and the heart. */
@Composable
fun SongRow(
    song: SavedSong,
    actions: SongActions,
    /** For TalkBack; the hint says what a tap does. */
    label: String,
    /** Over the title: "Právě hraje". */
    kicker: String? = null,
    /** Under the artist: where a saved song was heard. */
    note: String? = null,
    leading: (@Composable () -> Unit)? = null,
) {
    // The heart takes the row's whole height.
    Row(Modifier.fillMaxWidth().height(IntrinsicSize.Min), verticalAlignment = Alignment.CenterVertically) {
        SongTouchArea(song, label, actions, Modifier.weight(1f)) {
            Row(
                Modifier.fillMaxWidth().padding(vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                leading?.invoke()
                SongCover(song.thumbnailUrl, 52.dp, 4.dp)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    if (kicker != null) Text(kicker, style = Theme.Typography.Copy.captionStrong, color = Theme.liveRed)
                    Text(song.title, style = Theme.Typography.Copy.button, color = Theme.textPrimary, maxLines = 2, overflow = TextOverflow.Ellipsis)
                    Text(song.artist, style = Theme.Typography.Copy.textSmall, color = Theme.subtleText, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    if (!note.isNullOrEmpty()) Text(note, style = Theme.Typography.Copy.textSmall, color = Theme.subtleText, maxLines = 1, overflow = TextOverflow.Ellipsis)
                }
                Image(painterResource(R.drawable.spotify_icon), contentDescription = null, modifier = Modifier.size(19.dp, 19.6.dp))
            }
        }
        SongHeart(song, actions, Modifier.fillMaxHeight())
    }
}
