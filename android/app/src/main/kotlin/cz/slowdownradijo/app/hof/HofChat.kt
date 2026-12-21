package cz.slowdownradijo.app.hof

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.ui.components.AnimatedBrandLogo
import cz.slowdownradijo.app.ui.components.LocalAnimationsEnabled
import cz.slowdownradijo.app.ui.components.LocalReduceMotion
import cz.slowdownradijo.app.ui.components.frameClock
import cz.slowdownradijo.app.ui.theme.Theme
import kotlin.math.PI

/** "Vítězové listopadu" or "Vítězové roku 2026". */
@Composable
private fun winnersTitle(card: HofAnnouncement): String =
    if (card.withYear) stringResource(R.string.hofWinnersOfYear, card.day.year)
    else stringResource(R.string.hofWinnersOf, L10nLogic.hofMonth(LocalAppLanguage.current.isEnglish, card.day.monthValue, genitive = true))

/**
 * The winners' card in the chat (ChatMonth.dc.html / ChatYear.dc.html): brand purple, the
 * logo with its shine, the slanted headline, the winners with their medals, "Jsi to ty!
 * Ulož si story" for a winner, and "Gratulujeme, Slowriders!" with "Síň slávy ›". It
 * rises in, the medals pop in and catch the light; a warm glow and a few stars behind.
 * On 1 January the year's winners lead and December's follow.
 */
@Composable
fun HofChatCard(
    card: HofAnnouncement,
    viewerId: String?,
    onSaveStory: (HofAward) -> Unit,
    onOpenHallOfFame: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val animate = LocalAnimationsEnabled.current && !LocalReduceMotion.current
    val rise = remember { Animatable(if (animate) 0f else 1f) }
    if (animate) LaunchedEffect(card.key) { rise.animateTo(1f, tween(600)) }
    val clock = frameClock(animate)
    val start = remember { System.nanoTime() / 1e9 }
    val year = card.withYear
    val leading = if (year) card.yearWinners else card.monthWinners
    val own = (card.yearWinners + card.monthWinners).firstOrNull { viewerId != null && it.userId == viewerId }
    val shape = RoundedCornerShape(20.dp)
    val periodLabel = if (year) periodTitle(card.day.withDayOfYear(1), year = true) else periodTitle(card.day, year = false)
    val sectionLabel = winnersTitle(card) + " " + card.day.year
    Column(
        modifier
            .fillMaxWidth()
            .graphicsLayer {
                alpha = rise.value
                translationY = (1 - rise.value) * 18.dp.toPx()
                val s = 0.97f + 0.03f * rise.value
                scaleX = s; scaleY = s
            }
            .clip(shape)
            .background(Theme.brandPurple)
            .drawBehind { drawGlowAndStars(if (animate) clock.value - start else 2.0) }
            .semantics { contentDescription = sectionLabel }
            .padding(start = 18.dp, end = 18.dp, top = 16.dp, bottom = 4.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            AnimatedBrandLogo(Modifier.size(56.dp, 46.dp), delay = 1.0, period = 6.0, sweep = 1.8)
            Row(Modifier.height(36.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.width(1.dp).height(36.dp).background(Color.White.copy(alpha = 0.22f)))
                Column(Modifier.padding(start = 12.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(stringResource(R.string.hofTitle).uppercase(), style = Theme.Typography.manrope(11f, FontWeight.ExtraBold).copy(letterSpacing = 1.4.sp), color = Theme.sunYellow)
                    Text(periodLabel, style = Theme.Typography.manrope(13f, FontWeight.SemiBold), color = Theme.hofLabel)
                }
            }
        }
        SlantedHeadline(winnersTitle(card), Modifier.padding(top = 18.dp, bottom = 8.dp))
        Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
            leading.forEachIndexed { index, award ->
                val kind = award.type ?: return@forEachIndexed
                Row(Modifier.semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    HofMedal(
                        kind, medalBig(kind, award.day, yearNumber = true), if (year) 72.dp else 64.dp,
                        bigSize = if (year) 16f else 20f, kickerSize = 9f,
                        pop = true, popDelay = 350 + index * 150, shine = true, shineDelay = 1.75 + index * 0.15,
                        description = kindTitle(kind),
                    )
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                        Text(
                            kindTitle(kind).uppercase(), style = Theme.Typography.manrope(11f, FontWeight.ExtraBold).copy(letterSpacing = 1.4.sp),
                            color = if (kind.isListening) Theme.hofGoldLight else Theme.hofRedLight, maxLines = 1,
                        )
                        Text(award.name ?: stringResource(R.string.hofHiddenName), style = Theme.Typography.manrope(16f, FontWeight.ExtraBold), color = Theme.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(if (kind.isListening) longValue(kind, award.value) else shortValue(kind, award.value), style = Theme.Typography.manrope(13f, FontWeight.SemiBold), color = Theme.hofLabel, maxLines = 1)
                    }
                }
            }
        }
        if (own != null) {
            WhiteButton(stringResource(R.string.hofItsYouSaveStory), minHeight = 46.dp) { onSaveStory(own) }
        }
        if (year && card.monthWinners.isNotEmpty()) {
            Box(Modifier.fillMaxWidth().height(1.dp).background(Color.White.copy(alpha = 0.16f)))
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                val english = LocalAppLanguage.current.isEnglish
                Text(
                    stringResource(R.string.hofAndForMonth, L10nLogic.hofMonth(english, card.day.monthValue, genitive = false), card.day.year).uppercase(),
                    style = Theme.Typography.manrope(11f, FontWeight.ExtraBold).copy(letterSpacing = 1.4.sp), color = Theme.sunYellow,
                )
                card.monthWinners.forEach { award ->
                    val kind = award.type ?: return@forEach
                    Row(Modifier.semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        HofHexIcon(kind, 16.dp)
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(1.dp)) {
                            Text(kindTitle(kind).uppercase(), style = Theme.Typography.manrope(11f, FontWeight.ExtraBold).copy(letterSpacing = 1.4.sp), color = Theme.hofLabel, maxLines = 1)
                            Text(award.name ?: stringResource(R.string.hofHiddenName), style = Theme.Typography.manrope(16f, FontWeight.ExtraBold), color = Theme.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                        Text(shortValue(kind, award.value), style = Theme.Typography.manrope(13f, FontWeight.SemiBold), color = Theme.hofLabel, maxLines = 1)
                    }
                }
            }
        }
        Box(Modifier.fillMaxWidth().height(1.dp).background(Color.White.copy(alpha = 0.16f)))
        Row(Modifier.fillMaxWidth().heightIn(min = 48.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(
                if (year) stringResource(R.string.hofThanksForYear, card.day.year) else stringResource(R.string.hofCongratsSlowriders),
                style = Theme.Typography.manrope(16f, FontWeight.Bold), color = Theme.textPrimary, modifier = Modifier.weight(1f),
            )
            Text(
                stringResource(R.string.hofTitle) + " ›", style = Theme.Typography.manrope(13f, FontWeight.Bold), color = Theme.textPrimary,
                modifier = Modifier.heightIn(min = 48.dp).clickable(role = Role.Button, onClick = onOpenHallOfFame).padding(start = 12.dp, top = 15.dp, bottom = 15.dp),
            )
        }
    }
}

/** The headline at −4° with the yellow dash before it. */
@Composable
fun SlantedHeadline(text: String, modifier: Modifier = Modifier, size: Float = 26f) {
    Row(
        modifier.graphicsLayer {
            rotationZ = -4f
            transformOrigin = TransformOrigin(0f, 0.5f)
        }.semantics { heading() },
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Box(Modifier.size(22.dp, 3.dp).background(Theme.sunYellow))
        Text(
            text.uppercase(), maxLines = 2,
            style = Theme.Typography.manrope(size, FontWeight.ExtraBold).copy(
                letterSpacing = (-0.3).sp, lineHeight = (size * 1.05f).sp,
                shadow = androidx.compose.ui.graphics.Shadow(Color(0x59120E25), Offset(0f, 5f), 0f),
            ),
            color = Theme.textPrimary,
        )
    }
}

/** A white button with purple text and the download arrow (save the story). */
@Composable
fun WhiteButton(title: String, minHeight: Dp = 52.dp, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Row(
        modifier
            .fillMaxWidth()
            .heightIn(min = minHeight)
            .clip(RoundedCornerShape(12.dp))
            .background(Color.White)
            .clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = 12.dp),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Rounded.Download, contentDescription = null, tint = Theme.brandPurple, modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(8.dp))
        Text(title, style = Theme.Typography.manrope(16f, FontWeight.ExtraBold), color = Theme.brandPurple, textAlign = TextAlign.Center)
    }
}

/** The warm radial glow behind the medals and five 4-point stars twinkling (the design's `fx`). */
private fun DrawScope.drawGlowAndStars(time: Double) {
    val unit = size.width / 350f
    val glowCenter = Offset(size.width + 60.dp.toPx() - 130.dp.toPx(), 60.dp.toPx() + 130.dp.toPx())
    val radius = 130.dp.toPx()
    drawCircle(
        Brush.radialGradient(
            0f to Color(0x52FAB817), 0.57f to Color(0x29E8652B), 1f to Color(0x00433785),
            center = glowCenter, radius = radius,
        ),
        radius = radius, center = glowCenter,
    )
    stars.forEach { star ->
        val phase = ((time + star.delay) % star.period) / star.period
        val wave = (1 - kotlin.math.cos(2 * PI * phase)) / 2 // 0 → 1 → 0
        val opacity = (0.25 + 0.75 * wave).toFloat()
        val scale = (0.7 + 0.3 * wave).toFloat()
        drawStar(Offset(star.x * unit, star.y * unit), star.r * unit * scale, star.color.copy(alpha = opacity))
    }
}

private data class Star(val x: Float, val y: Float, val r: Float, val color: Color, val period: Double, val delay: Double)

private val stars = listOf(
    Star(300f, 128f, 7f, Theme.hofGoldLight, 2.2, 0.0),
    Star(262f, 96f, 4f, Color.White, 1.8, 0.7),
    Star(318f, 176f, 4f, Theme.sunYellow, 2.6, 1.3),
    Star(250f, 250f, 5f, Theme.hofGoldLight, 2.4, 0.4),
    Star(312f, 300f, 3.5f, Color.White, 1.9, 1.1),
)

/** A 4-point star, as the design's path (points at ±r, the waist at 0.3 r). */
private fun DrawScope.drawStar(center: Offset, r: Float, color: Color) {
    val w = r * 0.3f
    val path = Path().apply {
        moveTo(center.x, center.y - r)
        lineTo(center.x + w, center.y - w)
        lineTo(center.x + r, center.y)
        lineTo(center.x + w, center.y + w)
        lineTo(center.x, center.y + r)
        lineTo(center.x - w, center.y + w)
        lineTo(center.x - r, center.y)
        lineTo(center.x - w, center.y - w)
        close()
    }
    drawPath(path, color)
}

/**
 * The small badge next to a winner's name in the chat (one per Slowrider). Tapping it
 * opens the badge sheet.
 */
@Composable
fun HofNameBadge(kind: HofKind, onClick: () -> Unit) {
    val label = kindTitle(kind)
    Box(
        Modifier
            .clip(RoundedCornerShape(6.dp))
            .clickable(role = Role.Button, onClick = onClick)
            .semantics { contentDescription = label }
            .padding(horizontal = 4.dp, vertical = 2.dp),
    ) {
        HofHexIcon(kind, 14.dp)
    }
}

/**
 * The home screen's chat preview row for a card (HomeChat.dc.html): a purple strip, the
 * small gold hexagon, "Síň slávy" and "Vítězové listopadu: a a b ›" ("ty" for the winner).
 */
@Composable
fun HofHomeRow(card: HofAnnouncement, viewerId: String?, onOpen: () -> Unit, modifier: Modifier = Modifier) {
    val winners = (if (card.withYear) card.yearWinners else card.monthWinners).ifEmpty { card.monthWinners }
    val you = stringResource(R.string.hofYouLower)
    val hidden = stringResource(R.string.hofHiddenName)
    val names = winners.map { if (viewerId != null && it.userId == viewerId) you else it.name ?: hidden }
    val list = when (names.size) {
        0 -> ""
        1 -> names[0]
        else -> stringResource(R.string.hofTwoNames, names[0], names[1])
    }
    val text = winnersTitle(card) + if (list.isNotEmpty()) ": $list" else ""
    val title = stringResource(R.string.hofTitle)
    val label = "$title: $text. " + stringResource(R.string.hofOpensAnnouncement)
    Row(
        modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(Theme.brandPurple)
            .clickable(role = Role.Button, onClick = onOpen)
            .semantics(mergeDescendants = true) { contentDescription = label }
            .padding(horizontal = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Canvas(Modifier.size(22.dp, 24.dp)) { with(Hexagon) { drawBadge(HofColors.gold) } }
        Row(Modifier.weight(1f), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(title, style = Theme.Typography.manrope(15f, FontWeight.ExtraBold), color = Theme.sunYellow, maxLines = 1)
            Text(text, style = Theme.Typography.manrope(15f, FontWeight.Medium), color = Theme.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = null, tint = Color.White, modifier = Modifier.size(18.dp))
    }
}

/**
 * The sheet after tapping a badge in the chat (ChatBadge.dc.html), for everyone: the
 * medal, the title, the name (or "To jsi ty!"), the value, their other wins. The winner
 * themself gets "Uložit story"; others what the badge is for.
 */
@Composable
fun HofBadgeSheetContent(
    badge: HofBadge,
    name: String,
    card: HofUserCard?,
    isSelf: Boolean,
    onSaveStory: (HofAward) -> Unit,
    onOpenHallOfFame: () -> Unit,
) {
    val kind = badge.type ?: return
    Column(
        Modifier.fillMaxWidth().padding(horizontal = 24.dp).padding(top = 4.dp, bottom = 28.dp).navigationBarsPadding(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        HofMedal(
            kind, medalBig(kind, badge.day, yearNumber = true), 104.dp, kickerSize = 11f, bigSize = 22f,
            pop = true, popDelay = 150, shine = true, shineDelay = 1.0, description = kindTitle(kind, badge.day),
        )
        Column(Modifier.semantics(mergeDescendants = true) {}, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(kindTitle(kind, badge.day).uppercase(), style = Theme.Typography.manrope(11f, FontWeight.ExtraBold).copy(letterSpacing = 1.4.sp), color = Theme.sunYellow, textAlign = TextAlign.Center)
            Text(if (isSelf) stringResource(R.string.hofThatsYou) else name, style = Theme.Typography.manrope(26f, FontWeight.ExtraBold), color = Theme.textPrimary, textAlign = TextAlign.Center)
            Text(
                stringResource(R.string.hofBadgeSheetBody, periodInSentence(kind, badge.day), longValue(kind, badge.value)).replaceFirstChar { it.uppercase() },
                style = Theme.Typography.manrope(15f, FontWeight.Medium).copy(lineHeight = 22.sp), color = Theme.hofLabel, textAlign = TextAlign.Center,
            )
        }
        // Their wins by title, the shown one only when there's more of it.
        val counts = card?.wins.orEmpty().mapNotNull { it.type }.groupingBy { it }.eachCount()
        val others = HofKind.precedence.filter { (counts[it] ?: 0) > (if (it == kind) 1 else 0) }
        if (others.isNotEmpty()) {
            Column(Modifier.fillMaxWidth().background(Theme.statsCard, RoundedCornerShape(14.dp)).padding(horizontal = 14.dp, vertical = 4.dp)) {
                others.forEach { other ->
                    Row(Modifier.fillMaxWidth().padding(vertical = 8.dp).semantics(mergeDescendants = true) {}, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        HofHexIcon(other, 24.dp)
                        Text(kindTitle(other), style = Theme.Typography.manrope(15f, FontWeight.Bold), color = Theme.textPrimary, modifier = Modifier.weight(1f))
                        Text("×${counts[other]}", style = Theme.Typography.manrope(13f, FontWeight.Bold), color = Theme.hofLabel)
                    }
                }
            }
        }
        if (isSelf) {
            val win = HofAward(badge.kind, badge.period, 1, badge.userId, name, badge.value)
            WhiteButton(stringResource(R.string.hofSaveStory)) { onSaveStory(win) }
        } else {
            Text(
                aboutText(kind) + " " + stringResource(R.string.hofYourPlaceInStats),
                style = Theme.Typography.manrope(13f, FontWeight.Medium).copy(lineHeight = 19.sp), color = Theme.mutedText, textAlign = TextAlign.Center,
            )
        }
        Box(
            Modifier.fillMaxWidth().heightIn(min = 48.dp).clip(RoundedCornerShape(14.dp)).background(Color.White.copy(alpha = 0.1f))
                .clickable(role = Role.Button, onClick = onOpenHallOfFame),
            contentAlignment = Alignment.Center,
        ) {
            Text(stringResource(R.string.hofTitle), style = Theme.Typography.manrope(15f, FontWeight.Bold), color = Theme.textPrimary)
        }
    }
}

/** What a badge is for. */
@Composable
fun aboutText(kind: HofKind): String = stringResource(
    when (kind) {
        HofKind.LISTENER_MONTH -> R.string.hofAboutListenerMonth
        HofKind.CHAT_MONTH -> R.string.hofAboutChatMonth
        HofKind.LISTENER_YEAR -> R.string.hofAboutListenerYear
        HofKind.CHAT_YEAR -> R.string.hofAboutChatYear
    }
)
