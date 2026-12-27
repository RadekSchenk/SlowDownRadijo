package cz.slowdownradijo.app.profile

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.FavoriteBorder
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.data.SavedSong
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.shows.SongActions
import cz.slowdownradijo.app.shows.SongCover
import cz.slowdownradijo.app.shows.SongRow
import cz.slowdownradijo.app.ui.components.BackHeader
import cz.slowdownradijo.app.ui.components.ListDivider
import cz.slowdownradijo.app.ui.theme.Theme
import cz.slowdownradijo.app.ui.theme.contentColumn

private const val COVERS = 4

/**
 * Profil's "Uložené skladby" (1.8): how many, and the covers of the last four.
 * Shown without an account too. As `SavedSongsView.swift`.
 */
@Composable
fun SavedSongsSection(songs: List<SavedSong>, onOpen: () -> Unit) {
    val title = stringResource(R.string.savedSongsTitle)
    val hint = stringResource(R.string.savedSongsHint)
    val label = if (songs.isEmpty()) "$title. $hint" else "$title, ${L10nLogic.songsCount(LocalAppLanguage.current.isEnglish, songs.size)}"
    Column(
        Modifier.fillMaxWidth().clickable(role = Role.Button, onClick = onOpen).semantics { contentDescription = label }.padding(vertical = Theme.Spacing.sm),
        verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm),
    ) {
        Column(Modifier.clearAndSetSemantics {}, verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(title, style = Theme.Typography.Heading.section, color = Theme.textPrimary, modifier = Modifier.weight(1f))
                if (songs.isNotEmpty()) Text("${songs.size}", style = Theme.Typography.Copy.body, color = Theme.mutedText)
                Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, tint = Theme.subtleText, modifier = Modifier.size(24.dp))
            }
            if (songs.isEmpty()) {
                Text(hint, style = Theme.Typography.Copy.textSmall, color = Theme.mutedText)
            } else {
                Row(horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
                    for (index in 0 until COVERS) {
                        Box(Modifier.weight(1f).aspectRatio(1f).clip(RoundedCornerShape(Theme.Radius.badge))) {
                            songs.getOrNull(index)?.let { SongCover(it.thumbnailUrl, null, Theme.Radius.badge) }
                        }
                    }
                }
            }
        }
    }
}

/** The saved songs, the last one first. [onSignIn] is set without an account. */
@Composable
fun SavedSongsScreen(songs: List<SavedSong>, actions: SongActions, onSignIn: (() -> Unit)?, back: () -> Unit) {
    val english = LocalAppLanguage.current.isEnglish
    LazyColumn(
        Modifier.fillMaxSize().statusBarsPadding().contentColumn(),
        contentPadding = PaddingValues(start = Theme.Spacing.page, end = Theme.Spacing.page, top = Theme.Spacing.md, bottom = 36.dp),
    ) {
        item {
            Box(Modifier.padding(bottom = Theme.Spacing.lg)) { BackHeader(stringResource(R.string.savedSongsTitle), stringResource(R.string.close), back) }
        }
        if (songs.isEmpty()) {
            item { Empty() }
        } else {
            if (onSignIn != null) item { OnDeviceNote(onSignIn) }
            items(songs, key = { it.key }) { song ->
                Column(Modifier.animateItem()) {
                    ListDivider()
                    val heard = L10nLogic.savedSongHeard(english, song.showName, song.playedAt)
                    SongRow(song, actions, label = listOf(song.artist, song.title, heard).filter { it.isNotEmpty() }.joinToString(", "), note = heard)
                }
            }
            item { ListDivider() }
        }
    }
}

@Composable
private fun OnDeviceNote(onSignIn: () -> Unit) {
    Column(
        Modifier
            .fillMaxWidth()
            .padding(bottom = Theme.Spacing.lg)
            .clip(RoundedCornerShape(Theme.Radius.toast))
            .background(Theme.statsCard)
            .clickable(role = Role.Button, onClick = onSignIn)
            .padding(Theme.Spacing.md),
        verticalArrangement = Arrangement.spacedBy(Theme.Spacing.xs),
    ) {
        Text(stringResource(R.string.savedSongsOnDevice), style = Theme.Typography.Copy.textSmall, color = Theme.mutedText)
        Text(stringResource(R.string.savedSongsSignIn), style = Theme.Typography.Copy.labelBold, color = Theme.liveText)
    }
}

@Composable
private fun Empty() {
    Column(
        Modifier.fillMaxWidth().padding(horizontal = Theme.Spacing.lg).padding(top = 72.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm),
    ) {
        Icon(Icons.Rounded.FavoriteBorder, null, tint = Theme.subtleText, modifier = Modifier.padding(bottom = Theme.Spacing.xs).size(36.dp))
        Text(stringResource(R.string.savedSongsEmptyTitle), style = Theme.Typography.Heading.item, color = Theme.textPrimary, textAlign = TextAlign.Center)
        Text(stringResource(R.string.savedSongsEmptyBody), style = Theme.Typography.Copy.body, color = Theme.mutedText, textAlign = TextAlign.Center)
    }
}
