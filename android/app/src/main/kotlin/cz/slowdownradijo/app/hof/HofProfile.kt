package cz.slowdownradijo.app.hof

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsTopHeight
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.ui.theme.Theme
import cz.slowdownradijo.app.ui.theme.contentColumn

/** The four badges in the order Profil shows them. */
val PROFILE_BADGES = listOf(HofKind.LISTENER_MONTH, HofKind.CHAT_MONTH, HofKind.LISTENER_YEAR, HofKind.CHAT_YEAR)

/**
 * "Ocenění" in Profil (Badges.dc.html): the four hexagons, "×3" on the won ones, grey
 * while not won; "Síň slávy ›". A 1st place counts as a win.
 */
@Composable
fun HofAwardsSection(mine: MyHallOfFame, onOpenBadge: (HofKind) -> Unit, onOpenHallOfFame: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(14.dp), modifier = Modifier.padding(top = 4.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(stringResource(R.string.hofAwards), style = Theme.Typography.manrope(18f, FontWeight.ExtraBold), color = Theme.textPrimary, modifier = Modifier.weight(1f).semantics { heading() })
            Text(
                stringResource(R.string.hofTitle) + " ›", style = Theme.Typography.manrope(14f, FontWeight.Bold), color = Theme.mutedText,
                modifier = Modifier.heightIn(min = 48.dp).clickable(role = Role.Button, onClick = onOpenHallOfFame).padding(vertical = 14.dp),
            )
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            PROFILE_BADGES.forEach { kind ->
                val count = mine.wins(kind).size
                val title = kindTitle(kind)
                val label = title + ", " + if (count > 0) stringResource(R.string.hofEarnedTimes, count) else stringResource(R.string.hofNotYet)
                Column(
                    Modifier.weight(1f).clickable(role = Role.Button) { onOpenBadge(kind) }.clearAndSetSemantics { contentDescription = label },
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Box {
                        HofMedal(kind, "#1", 72.dp, colors = if (count > 0) HofColors.of(kind) else HofColors.locked, kickerSize = 8f, bigSize = 17f)
                        if (count > 0) CountChip(count, Modifier.align(Alignment.BottomEnd).offset(x = 4.dp, y = (-2).dp))
                    }
                    Text(
                        title, style = Theme.Typography.manrope(12f, FontWeight.Bold).copy(lineHeight = 15.sp), textAlign = TextAlign.Center,
                        color = if (count > 0) Theme.textPrimary else Theme.hofLockedText,
                    )
                }
            }
        }
    }
}

@Composable
private fun CountChip(count: Int, modifier: Modifier = Modifier) {
    Box(
        modifier
            .heightIn(min = 22.dp)
            .widthIn(min = 26.dp)
            .background(Theme.liveRed, RoundedCornerShape(11.dp))
            .border(2.dp, Theme.background, RoundedCornerShape(11.dp))
            .padding(horizontal = 6.dp, vertical = 2.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text("×$count", style = Theme.Typography.manrope(12f, FontWeight.ExtraBold), color = Theme.textPrimary, maxLines = 1)
    }
}

/**
 * A badge from Profil (BadgeDetail.dc.html): the big hexagon, the title, "Získáno 3×",
 * what it's for, the wins, this month's and this year's race with the gap, and the
 * story of the latest win.
 */
@Composable
fun HofBadgeDetail(kind: HofKind, mine: MyHallOfFame, onBack: () -> Unit, onSaveStory: (HofAward) -> Unit) {
    BackHandler(onBack = onBack)
    val english = LocalAppLanguage.current.isEnglish
    val wins = mine.wins(kind)
    val colors = if (wins.isNotEmpty()) HofColors.of(kind) else HofColors.locked
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).contentColumn().padding(horizontal = 20.dp).navigationBarsPadding().padding(bottom = 40.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp),
    ) {
        Spacer(Modifier.windowInsetsTopHeight(WindowInsets.statusBars))
        Text(
            "‹ " + stringResource(R.string.profileTitle), style = Theme.Typography.manrope(15f, FontWeight.Bold), color = Theme.textPrimary,
            modifier = Modifier.heightIn(min = 48.dp).clickable(role = Role.Button, onClick = onBack).padding(vertical = 14.dp, horizontal = 2.dp),
        )
        Column(Modifier.fillMaxWidth().padding(horizontal = 12.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(12.dp)) {
            HofMedal(kind, "#1", 160.dp, colors = colors, kickerSize = 14f, bigSize = 38f, pop = wins.isNotEmpty(), shine = wins.isNotEmpty(), description = kindTitle(kind))
            Text(kindTitle(kind), style = Theme.Typography.manrope(26f, FontWeight.ExtraBold), color = Theme.textPrimary, textAlign = TextAlign.Center, modifier = Modifier.semantics { heading() })
            Text(
                if (wins.isNotEmpty()) stringResource(R.string.hofEarnedTimes, wins.size) else stringResource(R.string.hofNotYet),
                style = Theme.Typography.manrope(15f, FontWeight.Bold), color = if (wins.isNotEmpty()) colors.fill else Theme.mutedText,
            )
            Text(aboutText(kind), style = Theme.Typography.manrope(14f, FontWeight.SemiBold).copy(lineHeight = 20.sp), color = Theme.mutedText, textAlign = TextAlign.Center)
        }
        if (wins.isNotEmpty()) {
            Column(Modifier.fillMaxWidth().background(Theme.statsCard, RoundedCornerShape(20.dp)).padding(horizontal = 20.dp, vertical = 6.dp)) {
                wins.forEachIndexed { index, win ->
                    if (index > 0) Box(Modifier.fillMaxWidth().height(1.dp).background(Theme.divider))
                    Row(Modifier.fillMaxWidth().padding(vertical = 14.dp).semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                        HofHexIcon(kind, 28.dp)
                        Text(periodTitle(win.day, kind.isYear), style = Theme.Typography.manrope(16f, FontWeight.ExtraBold), color = Theme.textPrimary, modifier = Modifier.weight(1f))
                        Text(shortValue(kind, win.value), style = Theme.Typography.manrope(14f, FontWeight.SemiBold), color = Theme.mutedText)
                    }
                }
            }
        }
        // The race for this title now: the month's (for a month's badge) and the year's.
        val races = mine.race
        if (mine.eligible && races != null) {
            val month = races.month?.let(::parseDay)
            val year = races.year?.let(::parseDay) ?: month?.withDayOfYear(1)
            if (!kind.isYear && month != null) {
                races.of(kind)?.let { race ->
                    Column(
                        Modifier.fillMaxWidth().background(Theme.statsCardRaised, RoundedCornerShape(16.dp)).padding(16.dp).semantics(mergeDescendants = true) {},
                        verticalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        val monthName = L10nLogic.hofMonth(english, month.monthValue, genitive = false)
                        Text(
                            "$monthName ${month.year} · ${stringResource(R.string.hofSoFar)}".uppercase(),
                            style = Theme.Typography.manrope(12f, FontWeight.Bold).copy(letterSpacing = 0.8.sp), color = HofColors.of(kind).fill,
                        )
                        Text(
                            stringResource(R.string.hofYouAre, race.rank) + (HofLogic.gap(race)?.let { " " + gapText(race, kind) } ?: ""),
                            style = Theme.Typography.manrope(14f, FontWeight.SemiBold).copy(lineHeight = 20.sp), color = Theme.textPrimary,
                        )
                    }
                }
            }
            val yearKind = if (kind.isListening) HofKind.LISTENER_YEAR else HofKind.CHAT_YEAR
            if (year != null) races.of(yearKind)?.let { race ->
                Column(
                    Modifier.fillMaxWidth().background(Theme.statsCard, RoundedCornerShape(16.dp)).padding(16.dp).semantics(mergeDescendants = true) {},
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Row(verticalAlignment = Alignment.Bottom) {
                        Text(stringResource(R.string.hofYearPeriod, year.year).uppercase(), style = Theme.Typography.manrope(12f, FontWeight.Bold).copy(letterSpacing = 0.8.sp), color = Theme.mutedText, modifier = Modifier.weight(1f))
                        Text(shortValue(yearKind, race.value), style = Theme.Typography.manrope(13f, FontWeight.SemiBold), color = Theme.mutedText)
                    }
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                        Text("#${race.rank}", style = Theme.Typography.manrope(32f, FontWeight.ExtraBold), color = Theme.liveRed, maxLines = 1)
                        Text(
                            gapText(race, yearKind) + " " + stringResource(R.string.hofYearAnnounced),
                            style = Theme.Typography.manrope(14f, FontWeight.SemiBold).copy(lineHeight = 20.sp), color = Theme.textPrimary,
                        )
                    }
                }
            }
        }
        wins.firstOrNull()?.let { latest ->
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                WhiteButton(stringResource(R.string.hofSaveStoryFor, periodInSentence(kind, latest.day))) { onSaveStory(latest) }
                Text(stringResource(R.string.hofSaveStoryHint), style = Theme.Typography.manrope(13f, FontWeight.Medium).copy(lineHeight = 18.sp), color = Theme.mutedText, textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
            }
        }
    }
}
