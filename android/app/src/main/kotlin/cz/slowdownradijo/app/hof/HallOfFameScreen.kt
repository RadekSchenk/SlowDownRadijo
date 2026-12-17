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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsTopHeight
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.stats.StatsFormat
import cz.slowdownradijo.app.ui.theme.Theme
import cz.slowdownradijo.app.ui.theme.contentColumn
import java.time.Duration
import java.time.Instant
import java.time.LocalDate

/**
 * "Síň slávy" under the leaderboard in Statistiky (Main.dc.html): the last month's
 * Posluchač and Diskutující, "Všichni vítězové ›". Nothing before the first winners.
 */
@Composable
fun HallOfFamePreview(hall: HallOfFame, onOpen: () -> Unit) {
    val (listener, chatter) = hall.latestMonthWinners() ?: return
    if (listener == null && chatter == null) return
    val period = (listener ?: chatter)!!.day
    val seeAll = stringResource(R.string.hofSeeAll)
    val cardLabel = stringResource(R.string.hofTitle) + ", " + periodTitle(period, year = false)
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(Modifier.fillMaxWidth().padding(top = 12.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(
                stringResource(R.string.hofTitle), style = Theme.Typography.manrope(20f, FontWeight.ExtraBold), color = Theme.textPrimary,
                modifier = Modifier.weight(1f).semantics { heading() },
            )
            Text(
                "$seeAll ›", style = Theme.Typography.manrope(14f, FontWeight.Bold), color = Theme.mutedText,
                modifier = Modifier.heightIn(min = 48.dp).clickable(role = Role.Button, onClick = onOpen)
                    .semantics { contentDescription = seeAll }.padding(vertical = 14.dp),
            )
        }
        Column(
            Modifier.fillMaxWidth().background(Theme.statsCard, RoundedCornerShape(16.dp)).clickable(role = Role.Button, onClick = onOpen)
                .semantics { contentDescription = cardLabel }.padding(horizontal = 20.dp, vertical = 4.dp),
        ) {
            val rows = listOfNotNull(listener, chatter)
            rows.forEachIndexed { index, award ->
                if (index > 0) Box(Modifier.fillMaxWidth().height(1.dp).background(Theme.divider))
                WinnerRow(award)
            }
        }
    }
}

@Composable
private fun WinnerRow(award: HofAward) {
    val kind = award.type ?: return
    Row(Modifier.fillMaxWidth().padding(vertical = 14.dp).semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        PlaceChip(1, 28)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(kindTitle(kind, award.day), style = Theme.Typography.manrope(12f, FontWeight.SemiBold), color = Theme.mutedText, maxLines = 1)
            Text(award.name ?: stringResource(R.string.hofHiddenName), style = Theme.Typography.manrope(17f, FontWeight.ExtraBold), color = Theme.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        Text(shortValue(kind, award.value), style = Theme.Typography.manrope(15f, FontWeight.Bold), color = Theme.mutedText, maxLines = 1)
    }
}

@Composable
private fun PlaceChip(place: Int, size: Int) {
    Box(
        Modifier.size(size.dp).background(if (place == 1) Theme.liveRed else HofTheme.tabSelected, CircleShape),
        contentAlignment = Alignment.Center,
    ) {
        Text("$place", style = Theme.Typography.manrope(if (size >= 28) 13f else 12f, FontWeight.ExtraBold), color = Theme.textPrimary)
    }
}

/** What the Síň slávy page shows. */
data class HallOfFameUi(
    val hall: HallOfFame?,
    val loadFailed: Boolean,
    /** Signed in with an account. */
    val signedIn: Boolean,
    val hasNickname: Boolean,
    val mine: MyHallOfFame?,
    val now: Instant = Instant.now(),
)

/**
 * The Síň slávy page over everything (opened from Statistiky, Profil or the chat), with
 * the back link to where it came from.
 */
@Composable
fun HallOfFamePage(ui: HallOfFameUi, source: String, onBack: () -> Unit) {
    BackHandler(onBack = onBack)
    Column(
        Modifier
            .fillMaxSize()
            .background(Theme.background)
            .verticalScroll(rememberScrollState())
            .contentColumn()
            .padding(horizontal = 20.dp)
            .navigationBarsPadding()
            .padding(bottom = 40.dp),
    ) {
        Spacer(Modifier.windowInsetsTopHeight(WindowInsets.statusBars))
        val back = stringResource(
            when (source) {
                "profile" -> R.string.profileTitle
                "chat" -> R.string.chatTitle
                else -> R.string.statsTitle
            }
        )
        Text(
            "‹ $back", style = Theme.Typography.manrope(15f, FontWeight.Bold), color = Theme.mutedText,
            modifier = Modifier.heightIn(min = 48.dp).clickable(role = Role.Button, onClick = onBack).padding(vertical = 14.dp, horizontal = 2.dp),
        )
        HallOfFameContent(ui)
    }
}

private enum class HofCategory { LISTENERS, CHAT }

/**
 * Síň slávy (HallOfFame.dc.html): Posluchači / Diskutující; "Ty a rok 2026" with the
 * listener's races; in January the year's hero; with years behind, "Posluchači roku";
 * the months of a year as cards with the top 3 ("NOVĚ" for 7 days); older years as rows.
 */
@Composable
fun HallOfFameContent(ui: HallOfFameUi) {
    val english = LocalAppLanguage.current.isEnglish
    var categoryName by rememberSaveable { mutableStateOf(HofCategory.LISTENERS.name) }
    val category = HofCategory.valueOf(categoryName)
    val monthKind = if (category == HofCategory.LISTENERS) HofKind.LISTENER_MONTH else HofKind.CHAT_MONTH
    val yearKind = if (category == HofCategory.LISTENERS) HofKind.LISTENER_YEAR else HofKind.CHAT_YEAR
    val hall = ui.hall
    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(stringResource(R.string.hofTitle), style = Theme.Typography.manrope(30f, FontWeight.ExtraBold), color = Theme.textPrimary, modifier = Modifier.semantics { heading() })
            Text(stringResource(R.string.hofMonthAnnounced), style = Theme.Typography.manrope(15f, FontWeight.Medium).copy(lineHeight = 21.sp), color = Theme.mutedText)
        }
        CategoryPicker(category) { categoryName = it.name }

        // Whether the listener can be named at all.
        val note = when {
            !ui.signedIn || !ui.hasNickname -> R.string.hofNeedsNickname
            ui.mine?.hidden == true -> R.string.hofHiddenNote
            else -> null
        }
        note?.let { Note(stringResource(it)) }

        if (hall == null) {
            Note(stringResource(if (ui.loadFailed) R.string.hofLoadFailed else R.string.hofEmpty))
            return@Column
        }

        // The year's hero in January, after its announcement.
        val latestYear = hall.years.firstOrNull()
        val yearAnnounced = latestYear?.let { HofLogic.announcedAt(yearKind, it) }
        val heroTime = yearAnnounced != null && !ui.now.isBefore(yearAnnounced) && Duration.between(yearAnnounced, ui.now) < Duration.ofDays(31)
        if (heroTime && latestYear != null) {
            val places = hall.places(yearKind, latestYear)
            if (places.isNotEmpty()) YearHero(yearKind, latestYear, places)
        }

        // "Ty a rok 2026": this month's and this year's race.
        val races = ui.mine?.race
        if (ui.signedIn && ui.mine?.eligible == true && races != null) {
            RaceCard(races, monthKind, yearKind, english)
        }

        // "Posluchači roku" once the hero is over.
        val yearRows = hall.years.mapNotNull { year -> hall.places(yearKind, year).firstOrNull { it.place == 1 } }
        if (yearRows.isNotEmpty() && !heroTime) {
            SectionTitle(stringResource(if (category == HofCategory.LISTENERS) R.string.hofListenersOfYear else R.string.hofChattersOfYear))
            Card(vertical = 4) {
                yearRows.forEachIndexed { index, award ->
                    if (index > 0) Hairline()
                    Row(Modifier.fillMaxWidth().padding(vertical = 14.dp).semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                        Text("${award.day.year}", style = Theme.Typography.manrope(15f, FontWeight.ExtraBold), color = Theme.mutedText, modifier = Modifier.width(44.dp))
                        Text(award.name ?: stringResource(R.string.hofHiddenName), style = Theme.Typography.manrope(17f, FontWeight.ExtraBold), color = Theme.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                        Text(shortValue(yearKind, award.value), style = Theme.Typography.manrope(14f, FontWeight.Bold), color = Theme.mutedText, maxLines = 1)
                    }
                }
            }
        }

        // Months, by year.
        val months = hall.months.filter { hall.places(monthKind, it).isNotEmpty() }
        if (months.isEmpty() && yearRows.isEmpty()) {
            Note(stringResource(R.string.hofEmpty))
            return@Column
        }
        val years = months.map { it.year }.distinct()
        var shownYear by rememberSaveable { mutableStateOf<Int?>(null) }
        val year = shownYear?.takeIf { it in years } ?: years.firstOrNull()
        if (year != null) {
            SectionTitle(stringResource(R.string.hofMonthsOf, year))
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                months.filter { it.year == year }.forEach { month ->
                    MonthCard(monthKind, month, hall.places(monthKind, month), HofLogic.isNew(hall.announcedAt(month), ui.now))
                }
            }
        }
        val older = years.filter { it != year }
        if (older.isNotEmpty()) {
            SectionTitle(stringResource(R.string.hofOlderYears))
            Card(vertical = 4) {
                older.forEachIndexed { index, other ->
                    if (index > 0) Hairline()
                    Row(
                        Modifier.fillMaxWidth().heightIn(min = 52.dp).clickable(role = Role.Button) { shownYear = other },
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(stringResource(R.string.hofMonthsOf, other), style = Theme.Typography.manrope(16f, FontWeight.Bold), color = Theme.textPrimary, modifier = Modifier.weight(1f))
                        Text("›", style = Theme.Typography.manrope(18f, FontWeight.Normal), color = Theme.mutedText)
                    }
                }
            }
        }
    }
}

@Composable
private fun CategoryPicker(selected: HofCategory, onSelect: (HofCategory) -> Unit) {
    Row(
        Modifier.fillMaxWidth().background(Color.White.copy(alpha = 0.05f), RoundedCornerShape(12.dp)).padding(4.dp),
        horizontalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        HofCategory.entries.forEach { category ->
            val isSelected = category == selected
            Box(
                Modifier
                    .weight(1f)
                    .heightIn(min = 40.dp)
                    .background(if (isSelected) HofTheme.tabSelected else Color.Transparent, RoundedCornerShape(9.dp))
                    .clickable(role = Role.Tab) { onSelect(category) }
                    .semantics { this.selected = isSelected },
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    stringResource(if (category == HofCategory.LISTENERS) R.string.hofTabListeners else R.string.hofTabChat),
                    style = Theme.Typography.manrope(13f, if (isSelected) FontWeight.ExtraBold else FontWeight.SemiBold),
                    color = if (isSelected) Theme.textPrimary else Theme.mutedText, maxLines = 1,
                )
            }
        }
    }
}

@Composable
private fun Note(text: String) {
    Text(
        text, style = Theme.Typography.manrope(14f, FontWeight.SemiBold).copy(lineHeight = 20.sp), color = Theme.mutedText,
        modifier = Modifier.fillMaxWidth().background(Theme.statsCard, RoundedCornerShape(16.dp)).padding(horizontal = 20.dp, vertical = 16.dp),
    )
}

@Composable
private fun SectionTitle(text: String) {
    Text(text, style = Theme.Typography.manrope(20f, FontWeight.ExtraBold), color = Theme.textPrimary, modifier = Modifier.padding(top = 12.dp).semantics { heading() })
}

@Composable
private fun Card(vertical: Int = 16, content: @Composable () -> Unit) {
    Column(Modifier.fillMaxWidth().background(Theme.statsCard, RoundedCornerShape(16.dp)).padding(horizontal = 20.dp, vertical = vertical.dp)) { content() }
}

@Composable
private fun Hairline() = Box(Modifier.fillMaxWidth().height(1.dp).background(Theme.divider))

/** The year's winner, announced on 1 January, with 2nd and 3rd under it. */
@Composable
private fun YearHero(kind: HofKind, year: LocalDate, places: List<HofAward>) {
    val winner = places.firstOrNull { it.place == 1 } ?: return
    val shape = RoundedCornerShape(24.dp)
    Column(
        Modifier
            .fillMaxWidth()
            .background(Brush.linearGradient(listOf(Color(0xFF4A2C8F), Color(0xFF2A1B52), Color(0xFF1A1535)), start = Offset(0f, 0f), end = Offset(400f, 900f)), shape)
            .background(Brush.radialGradient(listOf(Theme.liveRed.copy(alpha = 0.5f), Color.Transparent), center = Offset(1000f, 0f), radius = 700f), shape)
            .border(1.dp, Color.White.copy(alpha = 0.08f), shape)
            .padding(start = 22.dp, end = 22.dp, top = 22.dp, bottom = 24.dp)
            .semantics(mergeDescendants = true) {},
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Row(
            Modifier.background(Color.White.copy(alpha = 0.08f), RoundedCornerShape(50)).padding(horizontal = 12.dp, vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Box(Modifier.size(7.dp).background(Theme.liveRed, CircleShape))
            Text(stringResource(R.string.hofAnnouncedJanuary).uppercase(), style = Theme.Typography.manrope(12f, FontWeight.Bold).copy(letterSpacing = 1.2.sp), color = HofTheme.pinkLabel)
        }
        Text(kindTitle(kind, year), style = Theme.Typography.manrope(15f, FontWeight.SemiBold), color = HofTheme.lilac)
        Text(winner.name ?: stringResource(R.string.hofHiddenName), style = Theme.Typography.manrope(36f, FontWeight.ExtraBold).copy(lineHeight = 38.sp), color = Theme.textPrimary)
        Text(longValue(kind, winner.value), style = Theme.Typography.manrope(18f, FontWeight.Bold), color = HofTheme.lilac)
        val runners = places.filter { it.place > 1 }
        if (runners.isNotEmpty()) {
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Box(Modifier.fillMaxWidth().height(1.dp).background(Color.White.copy(alpha = 0.12f)))
                Spacer(Modifier.height(6.dp))
                runners.forEach { award ->
                    Row(Modifier.fillMaxWidth()) {
                        Text("${award.place}. ${award.name ?: stringResource(R.string.hofHiddenName)}", style = Theme.Typography.manrope(14f, FontWeight.SemiBold), color = HofTheme.lilac, modifier = Modifier.weight(1f), maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(shortValue(kind, award.value), style = Theme.Typography.manrope(14f, FontWeight.SemiBold), color = HofTheme.lilac)
                    }
                }
            }
        }
    }
}

/** "Ty a rok 2026 · průběžně": this month's and this year's place, and what the next one needs. */
@Composable
private fun RaceCard(races: MyHallOfFame.Races, monthKind: HofKind, yearKind: HofKind, english: Boolean) {
    val monthDay = races.month?.let(::parseDay) ?: return
    val yearDay = races.year?.let(::parseDay) ?: monthDay.withDayOfYear(1)
    val rows = listOfNotNull(
        races.of(monthKind)?.let { Triple(L10nLogic.hofMonth(english, monthDay.monthValue, genitive = false).replaceFirstChar { c -> c.uppercase() }, it, monthKind) },
        races.of(yearKind)?.let { Triple(stringResource(R.string.hofYearPeriod, yearDay.year).replaceFirstChar { c -> c.uppercase() }, it, yearKind) },
    )
    if (rows.isEmpty()) return
    Card {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(verticalAlignment = Alignment.Bottom) {
                Text(stringResource(R.string.hofYouAndYear, yearDay.year), style = Theme.Typography.manrope(16f, FontWeight.ExtraBold), color = Theme.textPrimary, modifier = Modifier.weight(1f))
                Text(stringResource(R.string.hofSoFar), style = Theme.Typography.manrope(13f, FontWeight.SemiBold), color = Theme.mutedText)
            }
            rows.forEach { (label, race, kind) -> RaceRow(label, race, kind) }
            Text(
                stringResource(if (monthDay.monthValue == 12) R.string.hofYearAnnounced else R.string.hofMonthAnnounced),
                style = Theme.Typography.manrope(12f, FontWeight.SemiBold).copy(lineHeight = 17.sp), color = Theme.subtleText,
            )
        }
    }
}

@Composable
fun RaceRow(label: String, race: HofRace, kind: HofKind) {
    Row(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("#${race.rank}", style = Theme.Typography.manrope(20f, FontWeight.ExtraBold), color = Theme.liveRed, modifier = Modifier.width(48.dp), maxLines = 1)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(label, style = Theme.Typography.manrope(14f, FontWeight.SemiBold), color = Theme.mutedText)
            Text(gapText(race, kind), style = Theme.Typography.manrope(14f, FontWeight.Bold), color = Theme.textPrimary)
        }
    }
}

/** "Na 1. místo ti chybí 3 h 10 m." (10 % rule), or "Jsi 1." in the lead. */
@Composable
fun gapText(race: HofRace, kind: HofKind): String {
    val gap = HofLogic.gap(race) ?: return stringResource(R.string.hofYouAre, race.rank)
    return stringResource(R.string.statsGapToPlace, gap.place, gapAmount(kind, gap.missing))
}

/** A gap: time for listening, messages for the chat. */
@Composable
fun gapAmount(kind: HofKind, missing: Long): String {
    val english = LocalAppLanguage.current.isEnglish
    return if (kind.isListening) StatsFormat.gapDuration(english, missing.toInt())
    else "${StatsFormat.number(english, missing.toInt())} ${L10nLogic.memberMessages(english, missing.toInt())}"
}

@Composable
private fun MonthCard(kind: HofKind, month: LocalDate, places: List<HofAward>, isNew: Boolean) {
    Card {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(periodTitle(month, year = false), style = Theme.Typography.manrope(15f, FontWeight.ExtraBold), color = Theme.textPrimary, modifier = Modifier.semantics { heading() })
                if (isNew) {
                    Text(
                        stringResource(R.string.hofNew), style = Theme.Typography.manrope(10f, FontWeight.ExtraBold).copy(letterSpacing = 1.sp), color = HofTheme.pinkLabel,
                        modifier = Modifier.background(Theme.liveRed.copy(alpha = 0.18f), CircleShape).border(1.dp, Theme.liveRed.copy(alpha = 0.5f), CircleShape).padding(horizontal = 8.dp, vertical = 3.dp),
                    )
                }
            }
            places.forEach { award ->
                val first = award.place == 1
                Row(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    PlaceChip(award.place, 26)
                    Text(
                        award.name ?: stringResource(R.string.hofHiddenName),
                        style = Theme.Typography.manrope(if (first) 17f else 15f, if (first) FontWeight.ExtraBold else FontWeight.SemiBold),
                        color = if (first) Theme.textPrimary else HofTheme.lilac, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f),
                    )
                    Text(shortValue(kind, award.value), style = Theme.Typography.manrope(13f, FontWeight.SemiBold), color = Theme.mutedText, maxLines = 1)
                }
            }
        }
    }
}
