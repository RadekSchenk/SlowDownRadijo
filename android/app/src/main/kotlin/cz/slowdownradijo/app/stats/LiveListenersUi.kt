package cz.slowdownradijo.app.stats

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.repeatOnLifecycle
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.app
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.ui.theme.Theme
import cz.slowdownradijo.app.home.tabular
import java.time.ZoneId
import java.time.format.DateTimeFormatter

/** What the card and the chip draw; `null` for anyone but admins and the superadmin. */
data class LiveListenersUi(val now: LiveListeners.Snapshot?)

/** Follows the number while an admin has the page on screen. */
@Composable
fun liveListenersUi(): LiveListenersUi? {
    val app = androidx.compose.ui.platform.LocalContext.current.app
    val account by app.account.state.collectAsStateWithLifecycle()
    val snapshot by app.liveListeners.snapshot.collectAsStateWithLifecycle()
    val lifecycle = LocalLifecycleOwner.current
    val canSee = LiveListeners.canSee(account)
    LaunchedEffect(canSee, lifecycle) {
        if (canSee) lifecycle.repeatOnLifecycle(Lifecycle.State.STARTED) { app.liveListeners.follow() }
    }
    return if (canSee) LiveListenersUi(snapshot) else null
}

/**
 * "Právě poslouchá" at the top of Statistiky (`LiveListenersCard`): how many people
 * listen in the apps now, by platform, and the whole station. The yellow dashed edge
 * and "Vidí jen admini" say who sees it.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun LiveListenersCard(ui: LiveListenersUi) {
    val now = ui.now
    val english = LocalAppLanguage.current.isEnglish
    val edge = Theme.sunYellow.copy(alpha = 0.7f)
    Column(
        Modifier
            .fillMaxWidth()
            .background(Theme.statsCardRaised, RoundedCornerShape(Theme.Radius.card))
            .drawWithContent {
                drawContent()
                val line = 1.dp.toPx()
                drawRoundRect(
                    edge, topLeft = Offset(line / 2, line / 2), size = Size(size.width - line, size.height - line),
                    cornerRadius = CornerRadius(Theme.Radius.card.toPx()),
                    style = Stroke(line, pathEffect = PathEffect.dashPathEffect(floatArrayOf(5.dp.toPx(), 4.dp.toPx()))),
                )
            }
            .padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        FlowRow(
            Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween, verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm),
            itemVerticalAlignment = Alignment.CenterVertically,
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
                ListeningDot()
                Text(stringResource(R.string.liveListenersTitle), style = Theme.Typography.Copy.leadStrong, color = Theme.textPrimary)
            }
            AdminsOnlyLabel()
        }
        Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
            Text(now?.total?.toString() ?: "–", style = Theme.Typography.Numeral.display.tabular(), color = Theme.textPrimary, modifier = Modifier.alignByBaseline())
            Text(L10nLogic.liveListenersPeople(english, now?.total ?: 0), style = Theme.Typography.Copy.body, color = Theme.mutedText, modifier = Modifier.alignByBaseline())
        }
        Hairline()
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
            Platform(now?.ios, stringResource(R.string.liveListenersApple), Modifier.weight(1f))
            Platform(now?.android, "Android", Modifier.weight(1f))
            Platform(now?.mac, "Mac", Modifier.weight(1f))
        }
        Hairline()
        Column(verticalArrangement = Arrangement.spacedBy(Theme.Spacing.xs)) {
            val at = now?.stationAt
            if (now?.station != null && at != null) {
                Text(
                    stringResource(R.string.liveListenersStation, now.station.toString(), TIME.format(at.atZone(ZoneId.systemDefault()))),
                    style = Theme.Typography.Copy.label, color = Theme.textPrimary,
                )
            }
            Text(stringResource(R.string.liveListenersNote), style = Theme.Typography.Copy.caption, color = Theme.mutedText)
        }
    }
}

private val TIME = DateTimeFormatter.ofPattern("H:mm")

@Composable
private fun Hairline() = Box(Modifier.fillMaxWidth().height(1.dp).background(Theme.hairline(0.08f)))

@Composable
private fun Platform(count: Int?, name: String, modifier: Modifier) {
    Column(modifier.semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(count?.toString() ?: "–", style = Theme.Typography.Copy.leadStrong, color = Theme.textPrimary)
        Text(name, style = Theme.Typography.Copy.caption, color = Theme.mutedText, maxLines = 1)
    }
}

@Composable
private fun AdminsOnlyLabel() {
    Row(
        Modifier.background(Theme.sunYellow, CircleShape).padding(horizontal = 10.dp, vertical = Theme.Spacing.xs),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.xs),
    ) {
        Icon(Icons.Rounded.Lock, contentDescription = null, tint = Theme.background, modifier = Modifier.size(12.dp))
        Text(stringResource(R.string.liveListenersAdminsOnly), style = Theme.Typography.Copy.captionStrong, color = Theme.background, maxLines = 1)
    }
}

/** The same number on the home page, small, with the admins' yellow lock; opens Statistiky (`LiveListenersChip`). */
@Composable
fun LiveListenersChip(now: LiveListeners.Snapshot, onOpen: () -> Unit, modifier: Modifier = Modifier) {
    val english = LocalAppLanguage.current.isEnglish
    val label = "${stringResource(R.string.liveListenersTitle)}: ${now.total} ${L10nLogic.liveListenersPeople(english, now.total)}. ${stringResource(R.string.liveListenersAdminsOnly)}"
    Row(
        modifier
            .clip(CircleShape)
            .background(Theme.hairline(0.12f))
            .clickable(onClickLabel = stringResource(R.string.liveListenersOpenHint), onClick = onOpen)
            .semantics(mergeDescendants = true) { contentDescription = label }
            .padding(horizontal = 12.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(Icons.Rounded.Lock, contentDescription = null, tint = Theme.sunYellow, modifier = Modifier.size(14.dp))
        Text(now.total.toString(), style = Theme.Typography.Copy.labelStrong.tabular(), color = Theme.textPrimary, modifier = Modifier.clearAndSetSemantics {})
    }
}
