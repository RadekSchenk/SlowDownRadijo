package cz.slowdownradijo.app.menu

import android.content.Intent
import android.net.Uri
import androidx.annotation.StringRes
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
    }
}

/**
 * A DAB+ transmitter on the coverage map, [x] and [y] relative to the image (`DabTransmitter`
 * on iOS). Seven in the Play.cz network and seven in Fiera touch. Two at the same [place] are
 * too close for two pins: they share one and differ by [site].
 */
data class DabTransmitter(val place: String, val x: Float, val y: Float, val site: Site? = null) {
    enum class Site(private val properName: String?, @param:StringRes private val label: Int?) {
        KLET("Kleť", null),
        TOWN(null, R.string.listenSiteTown),
        CERNA_HORA("Černá hora", null),
        CABLE_CAR(null, R.string.listenSiteCableCar);

        val text: String @Composable get() = properName ?: stringResource(label!!)
    }

    val id: String get() = if (site == null) place else "$place-${site.name}"
    val name: String @Composable get() = if (site == null) place else "$place – ${site.text}"

    companion object {
        val ALL = listOf(
            // Play.cz
            DabTransmitter("Praha", 0.3511f, 0.3983f),
            DabTransmitter("Brno", 0.6966f, 0.6760f),
            DabTransmitter("Ostrava", 0.9000f, 0.4850f),
            DabTransmitter("Ústí nad Labem", 0.3193f, 0.1635f),
            DabTransmitter("Liberec", 0.4293f, 0.1393f),
            DabTransmitter("České Budějovice", 0.3262f, 0.8710f, Site.KLET),
            // Fiera touch
            DabTransmitter("České Budějovice", 0.3567f, 0.8223f, Site.TOWN),
            DabTransmitter("Tábor", 0.3847f, 0.6562f),
            // Play.cz
            DabTransmitter("Trutnov", 0.5393f, 0.1708f, Site.CERNA_HORA),
            // Fiera touch
            DabTransmitter("Trutnov", 0.5393f, 0.1708f, Site.CABLE_CAR),
            DabTransmitter("Klínovec", 0.1337f, 0.2766f),
            DabTransmitter("Jihlava", 0.5088f, 0.6642f),
            DabTransmitter("Třebíč", 0.5611f, 0.7291f),
            DabTransmitter("Jemnice", 0.5155f, 0.8065f),
        )

        /** The pins: the transmitters of each place, in the order of [ALL]. */
        val PINS: List<List<DabTransmitter>> = ALL.groupBy { it.place }.values.toList()

        /** What a tap on a pin selects: its transmitters one after another, then none. */
        fun next(pin: List<DabTransmitter>, selected: String?): String? =
            pin.getOrNull(pin.indexOfFirst { it.id == selected } + 1)?.id
    }
}

/**
 * Menu → "Jak nás pustit" (1.5), as `ListenView.swift`: the web page
 * slowdownradijo.cz/jak-si-nas-pustit as a screen. DAB+ with the coverage map and its
 * transmitters, the car (Android Auto here, CarPlay on iOS), home devices, the other
 * services that carry the stream.
 */
@Composable
fun ListenScreen(back: () -> Unit, onLinkOpened: (String) -> Unit = {}) {
    val context = LocalContext.current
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
    }
}

@Composable
private fun ListenSection(title: String, icon: ImageVector, text: String) {
    Column(Modifier.padding(top = Theme.Spacing.sm), verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Box(Modifier.size(32.dp).background(Theme.liveRed.copy(alpha = 0.15f), RoundedCornerShape(Theme.Radius.tile)), contentAlignment = Alignment.Center) {
                Icon(icon, contentDescription = null, tint = Theme.liveRed, modifier = Modifier.size(18.dp))
            }
            Text(title, style = Theme.Typography.Heading.section, color = Theme.textPrimary, modifier = Modifier.semantics { heading() })
        }
        Text(text, style = Theme.Typography.Copy.body, color = Theme.mutedText)
    }
}

private const val MAP_ASPECT = 1400f / 802f
private val goodColor = Theme.liveRed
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
                .background(Theme.statsCard, RoundedCornerShape(Theme.Radius.option))
                .padding(12.dp)
                .aspectRatio(MAP_ASPECT),
        ) {
            val mapDescription = stringResource(R.string.listenMapA11y)
            Image(
                painterResource(R.drawable.dab_coverage), contentDescription = mapDescription,
                contentScale = ContentScale.Fit, modifier = Modifier.fillMaxSize(),
            )
            DabTransmitter.PINS.forEach { transmitters ->
                val transmitter = transmitters.firstOrNull { it.id == selected } ?: transmitters.first()
                val isSelected = selected == transmitter.id
                val pin = if (isSelected) 26.dp else 20.dp
                val label = stringResource(R.string.listenTransmitterA11y, transmitter.name)
                Box(
                    Modifier
                        .offset(x = maxWidth * transmitter.x - 22.dp, y = maxHeight * transmitter.y - 22.dp)
                        .size(44.dp)
                        .clip(CircleShape)
                        .clickable {
                            selected = DabTransmitter.next(transmitters, selected)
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
            val current = DabTransmitter.ALL.firstOrNull { it.id == selected }
            run {
                if (current != null) {
                    // Half the callout's width: names with a site are longer.
                    val half = if (current.site == null) 70.dp else 105.dp
                    val x = (maxWidth * current.x).coerceIn(half, maxWidth - half) - half
                    val y = (maxHeight * current.y - 44.dp).coerceAtLeast(0.dp)
                    Box(Modifier.offset(x = x, y = y).size(half * 2, 26.dp), contentAlignment = Alignment.Center) {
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
                val isSelected = selected == transmitter.id
                Box(
                    Modifier
                        .height(30.dp)
                        .clip(CircleShape)
                        .background(if (isSelected) Theme.liveRed.copy(alpha = 0.22f) else Theme.statsCard)
                        .then(if (isSelected) Modifier.border(1.dp, Theme.liveRed.copy(alpha = 0.7f), CircleShape) else Modifier)
                        .clickable { selected = if (isSelected) null else transmitter.id }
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
