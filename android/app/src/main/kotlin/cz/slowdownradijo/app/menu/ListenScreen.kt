package cz.slowdownradijo.app.menu

import android.content.Intent
import android.net.Uri
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.rounded.Apps
import androidx.compose.material.icons.rounded.CellTower
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.DirectionsCar
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.PlayCircle
import androidx.compose.material.icons.rounded.Radio
import androidx.compose.material.icons.rounded.Tv
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.ui.components.BackHeader
import cz.slowdownradijo.app.ui.components.ListDivider
import cz.slowdownradijo.app.ui.components.ListRow
import cz.slowdownradijo.app.ui.components.ListRowIcon
import cz.slowdownradijo.app.ui.components.ToastCenter
import cz.slowdownradijo.app.ui.theme.Theme
import cz.slowdownradijo.app.ui.theme.contentColumn

/** A place that carries the stream (`ListenLink` on iOS). [id] is also the `link_opened` target. */
data class ListenLink(val id: String, val title: String, val kind: Kind, val icon: ImageVector, val url: String) {
    enum class Kind(val label: Int) { WEB(R.string.listenLinkWeb), APP(R.string.listenLinkApp), STATION(R.string.listenLinkStation) }

    companion object {
        val ALL = listOf(
            ListenLink("playcz", "Play.cz", Kind.WEB, Icons.Rounded.PlayCircle, "https://listen.play.cz/player?format&shortcut=radio-slowdown"),
            ListenLink("playcz_app", "Play.cz", Kind.APP, Icons.Rounded.Apps, "https://aplikace.play.cz/"),
            ListenLink("tunein", "TuneIn", Kind.STATION, Icons.Rounded.Radio, "https://tunein.com/radio/Slow-Down-Radio-s334543/"),
            ListenLink("apple_music", "Apple Music", Kind.STATION, Icons.Rounded.MusicNote, "https://music.apple.com/cz/station/slow-down-radio/ra.1774860528?l=cs"),
            ListenLink("ceskaradiaonline", "Česká rádia online", Kind.WEB, Icons.Rounded.Language, "https://ceskaradiaonline.cz/slow-down/"),
            ListenLink("radiohub", "Radiohub", Kind.WEB, Icons.Rounded.Language, "https://radiohub.cz/radio/slow-down-radijo"),
        )
        const val STREAM_ADDRESS = "http://icecast9.play.cz/slowdown.mp3"
    }
}

/** A DAB+ transmitter on the coverage map, [x] and [y] relative to the image (`DabTransmitter` on iOS). */
data class DabTransmitter(val name: String, val x: Float, val y: Float) {
    companion object {
        val ALL = listOf(
            DabTransmitter("Praha", 0.3511f, 0.3983f),
            DabTransmitter("Brno", 0.6966f, 0.6760f),
            DabTransmitter("Ostrava", 0.9000f, 0.4850f),
            DabTransmitter("Ústí nad Labem", 0.3193f, 0.1635f),
            DabTransmitter("České Budějovice", 0.3262f, 0.8710f),
            DabTransmitter("Liberec", 0.4293f, 0.1393f),
            DabTransmitter("Trutnov", 0.5393f, 0.1708f),
            DabTransmitter("Klínovec", 0.1337f, 0.2766f),
            DabTransmitter("Jihlava", 0.5088f, 0.6642f),
            DabTransmitter("Třebíč", 0.5611f, 0.7291f),
            DabTransmitter("Jemnice", 0.5155f, 0.8065f),
        )
    }
}

/**
 * Menu → "Jak nás pustit" (1.5), as `ListenView.swift`: the web page
 * slowdownradijo.cz/jak-si-nas-pustit as a screen. DAB+ with the coverage map and its
 * transmitters, the car (Android Auto here, CarPlay on iOS), home devices, the other
 * services that carry the stream, and the stream address to copy.
 */
@Composable
fun ListenScreen(back: () -> Unit, onLinkOpened: (String) -> Unit = {}) {
    val context = LocalContext.current
    val clipboard = LocalClipboardManager.current
    val haptics = LocalHapticFeedback.current
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .contentColumn()
            .padding(horizontal = 20.dp)
            .padding(top = 20.dp, bottom = Theme.Spacing.xl),
        verticalArrangement = Arrangement.spacedBy(Theme.Spacing.lg),
    ) {
        BackHeader(stringResource(R.string.listenTitle), stringResource(R.string.close), back)
        Text(stringResource(R.string.listenIntro), style = Theme.Typography.Copy.body, color = Theme.mutedText)

        ListenSection(stringResource(R.string.listenDabTitle), Icons.Rounded.CellTower, stringResource(R.string.listenDabText))
        DabCoverageMap()
        ListenSection(stringResource(R.string.listenCarTitle), Icons.Rounded.DirectionsCar, stringResource(R.string.listenCarText))
        ListenSection(stringResource(R.string.listenHomeTitle), Icons.Rounded.Tv, stringResource(R.string.listenHomeText))

        Column {
            Text(
                stringResource(R.string.listenLinksTitle), style = Theme.Typography.Heading.section, color = Theme.textPrimary,
                modifier = Modifier.padding(top = Theme.Spacing.sm, bottom = 4.dp).semantics { heading() },
            )
            ListenLink.ALL.forEach { link ->
                ListDivider()
                ListRow(
                    link.title, stringResource(link.kind.label),
                    onClick = {
                        onLinkOpened(link.id)
                        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(link.url))) }
                    },
                    leading = { ListRowIcon(link.icon) },
                ) {
                    Icon(Icons.AutoMirrored.Rounded.OpenInNew, contentDescription = null, tint = Theme.textPrimary, modifier = Modifier.size(20.dp))
                }
            }
            ListDivider()
        }

        Column(Modifier.padding(top = Theme.Spacing.sm), verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
            Text(stringResource(R.string.listenStreamTitle), style = Theme.Typography.Heading.section, color = Theme.textPrimary, modifier = Modifier.semantics { heading() })
            Text(stringResource(R.string.listenStreamText), style = Theme.Typography.Copy.body, color = Theme.mutedText)
            val copied = stringResource(R.string.listenCopied)
            Row(
                Modifier.fillMaxWidth().heightIn(min = 48.dp).background(Theme.statsCard, RoundedCornerShape(12.dp)).padding(start = 14.dp, end = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    ListenLink.STREAM_ADDRESS, style = Theme.Typography.manrope(14f, FontWeight.SemiBold), color = Theme.textPrimary,
                    maxLines = 1, overflow = TextOverflow.MiddleEllipsis, modifier = Modifier.weight(1f),
                )
                Row(
                    Modifier
                        .height(36.dp)
                        .clip(CircleShape)
                        .background(Theme.statsCardRaised)
                        .clickable(role = Role.Button) {
                            clipboard.setText(AnnotatedString(ListenLink.STREAM_ADDRESS))
                            onLinkOpened("stream_copied")
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            ToastCenter.show(ToastCenter.Toast(Icons.Rounded.ContentCopy, copied))
                        }
                        .padding(horizontal = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Icon(Icons.Rounded.ContentCopy, contentDescription = null, tint = Theme.textPrimary, modifier = Modifier.size(16.dp))
                    Text(stringResource(R.string.listenCopy), style = Theme.Typography.Copy.link, color = Theme.textPrimary)
                }
            }
        }
    }
}

@Composable
private fun ListenSection(title: String, icon: ImageVector, text: String) {
    Column(Modifier.padding(top = Theme.Spacing.sm), verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Box(Modifier.size(32.dp).background(Theme.liveRed.copy(alpha = 0.15f), RoundedCornerShape(8.dp)), contentAlignment = Alignment.Center) {
                Icon(icon, contentDescription = null, tint = Theme.liveRed, modifier = Modifier.size(18.dp))
            }
            Text(title, style = Theme.Typography.Heading.section, color = Theme.textPrimary, modifier = Modifier.semantics { heading() })
        }
        Text(text, style = Theme.Typography.Copy.body, color = Theme.mutedText)
    }
}

private const val MAP_ASPECT = 1400f / 802f
private val goodColor = Color(0xFFDB304E)
private val weakColor = Color(0xFF8E2E58)

/** The coverage map with its transmitters: tap a pin (or a name below) and it lights up with its name. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun DabCoverageMap(initiallySelected: String? = null) {
    var selected by rememberSaveable { mutableStateOf(initiallySelected) }
    val haptics = LocalHapticFeedback.current
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        BoxWithConstraints(
            Modifier
                .fillMaxWidth()
                .background(Theme.statsCard, RoundedCornerShape(14.dp))
                .padding(12.dp)
                .aspectRatio(MAP_ASPECT),
        ) {
            val mapDescription = stringResource(R.string.listenMapA11y)
            Image(
                painterResource(R.drawable.dab_coverage), contentDescription = mapDescription,
                contentScale = ContentScale.Fit, modifier = Modifier.fillMaxSize(),
            )
            DabTransmitter.ALL.forEach { transmitter ->
                val isSelected = selected == transmitter.name
                val pin = if (isSelected) 26.dp else 20.dp
                val label = stringResource(R.string.listenTransmitterA11y, transmitter.name)
                Box(
                    Modifier
                        .offset(x = maxWidth * transmitter.x - 22.dp, y = maxHeight * transmitter.y - 22.dp)
                        .size(44.dp)
                        .clip(CircleShape)
                        .clickable {
                            selected = if (isSelected) null else transmitter.name
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        }
                        .semantics {
                            contentDescription = label
                            this.selected = isSelected
                            role = Role.Button
                        },
                    contentAlignment = Alignment.Center,
                ) {
                    Box(
                        Modifier
                            .size(pin)
                            .shadow(3.dp, CircleShape)
                            .background(if (isSelected) Color.White else Theme.background, CircleShape)
                            .then(if (isSelected) Modifier else Modifier.border(1.5.dp, Color.White.copy(alpha = 0.85f), CircleShape)),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            Icons.Rounded.CellTower, contentDescription = null,
                            tint = if (isSelected) Theme.liveRed else Theme.textPrimary,
                            modifier = Modifier.size(if (isSelected) 15.dp else 12.dp),
                        )
                    }
                }
            }
            val current = DabTransmitter.ALL.firstOrNull { it.name == selected }
            AnimatedVisibility(current != null, enter = fadeIn(), exit = fadeOut()) {
                if (current != null) {
                    val x = (maxWidth * current.x).coerceIn(70.dp, maxWidth - 70.dp) - 70.dp
                    val y = (maxHeight * current.y - 44.dp).coerceAtLeast(0.dp)
                    Box(Modifier.offset(x = x, y = y).size(140.dp, 26.dp), contentAlignment = Alignment.Center) {
                        Text(
                            current.name, style = Theme.Typography.manrope(13f, FontWeight.ExtraBold), color = Theme.background, maxLines = 1,
                            modifier = Modifier.shadow(4.dp, CircleShape).background(Color.White, CircleShape).padding(horizontal = 10.dp, vertical = 4.dp),
                        )
                    }
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            Legend(goodColor, stringResource(R.string.listenMapGood))
            Legend(weakColor, stringResource(R.string.listenMapWeak))
        }
        Text(stringResource(R.string.listenMapCaption), style = Theme.Typography.Copy.label, color = Theme.subtleText)
        Text(stringResource(R.string.listenTransmittersTitle), style = Theme.Typography.manrope(14f, FontWeight.Bold), color = Theme.textPrimary)
        FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            DabTransmitter.ALL.forEach { transmitter ->
                val isSelected = selected == transmitter.name
                Box(
                    Modifier
                        .height(30.dp)
                        .clip(CircleShape)
                        .background(if (isSelected) Theme.liveRed.copy(alpha = 0.22f) else Theme.statsCard)
                        .then(if (isSelected) Modifier.border(1.dp, Theme.liveRed.copy(alpha = 0.7f), CircleShape) else Modifier)
                        .clickable { selected = if (isSelected) null else transmitter.name }
                        .semantics { this.selected = isSelected }
                        .padding(horizontal = 10.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        transmitter.name, style = Theme.Typography.manrope(13f, FontWeight.SemiBold),
                        color = if (isSelected) Theme.textPrimary else Theme.mutedText,
                    )
                }
            }
        }
    }
}

@Composable
private fun Legend(color: Color, text: String) {
    Row(Modifier.semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Box(Modifier.size(14.dp).background(color, RoundedCornerShape(3.dp)))
        Text(text, style = Theme.Typography.Copy.label, color = Theme.mutedText)
    }
}
