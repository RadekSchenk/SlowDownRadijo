package cz.slowdownradijo.app.hof

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.keyframes
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.stats.StatsFormat
import cz.slowdownradijo.app.ui.components.LocalAnimationsEnabled
import cz.slowdownradijo.app.ui.components.LocalReduceMotion
import cz.slowdownradijo.app.ui.components.Shine
import cz.slowdownradijo.app.ui.components.frameClock
import cz.slowdownradijo.app.ui.theme.Theme
import java.time.LocalDate
import kotlinx.coroutines.launch

// The pieces Síň slávy shares between Statistiky, Profil, the chat and the story.

/** A badge's colours: listening gold, chat red, not won yet grey. */
data class HofColors(val fill: Color, val ring: Color, val ink: Color) {
    companion object {
        val gold = HofColors(Color(0xFFD4A24C), Color(0xFFFFE3A3), Color(0xFF2A1E06))
        val red = HofColors(Color(0xFFDB304E), Color(0xFFFFB3C0), Color.White)
        val locked = HofColors(Color(0xFF241C3A), Color(0xFF3A3253), Color(0xFFA699B8))

        fun of(kind: HofKind) = if (kind.isListening) gold else red
    }
}

/** The Síň slávy palette from the designs. */
object HofTheme {
    /** The announcement card, the congratulation sheet and the story. */
    val purple = Color(0xFF433785)
    val yellow = Color(0xFFFAB817)
    val lilac = Color(0xFFDCD3F5)
    val pinkLabel = Color(0xFFFFC2CD)
    val goldLabel = Color(0xFFFFE3A3)
    val tabSelected = Color(0xFF3A2F5C)
}

/** The hexagon (viewBox 96 × 104) and its inner ring, as the designs draw them. */
object Hexagon {
    private val outer = listOf(48f to 4f, 86f to 26f, 86f to 78f, 48f to 100f, 10f to 78f, 10f to 26f)
    private val inner = listOf(48f to 12f, 79f to 30f, 79f to 74f, 48f to 92f, 17f to 74f, 17f to 30f)
    private val third = listOf(48f to 19f, 73f to 33.5f, 73f to 70.5f, 48f to 85f, 23f to 70.5f, 23f to 33.5f)

    private fun path(points: List<Pair<Float, Float>>, size: Size) = Path().apply {
        val sx = size.width / 96f
        val sy = size.height / 104f
        points.forEachIndexed { i, (x, y) -> if (i == 0) moveTo(x * sx, y * sy) else lineTo(x * sx, y * sy) }
        close()
    }

    fun outer(size: Size) = path(outer, size)
    fun inner(size: Size) = path(inner, size)
    fun third(size: Size) = path(third, size)

    /** The filled hexagon with its ring (and, on the story, a fainter third one). */
    fun DrawScope.drawBadge(colors: HofColors, ring: Boolean = true, thirdRing: Boolean = false) {
        drawPath(outer(size), colors.fill)
        val unit = size.width / 96f
        if (ring) drawPath(inner(size), colors.ring, style = Stroke(2.5f * unit))
        if (thirdRing) drawPath(third(size), colors.ring.copy(alpha = 0.45f), style = Stroke(1f * unit))
    }
}

/** The medal's kicker: MĚSÍC, CHAT or ROK. */
@Composable
fun medalKicker(kind: HofKind): String = stringResource(
    when (kind) {
        HofKind.LISTENER_MONTH -> R.string.hofMedalMonth
        HofKind.CHAT_MONTH -> R.string.hofMedalChat
        else -> R.string.hofMedalYear
    }
)

/** "Posluchač měsíce" and the like. */
@Composable
fun kindTitle(kind: HofKind): String = stringResource(
    when (kind) {
        HofKind.LISTENER_MONTH -> R.string.hofListenerOfMonth
        HofKind.CHAT_MONTH -> R.string.hofChatterOfMonth
        HofKind.LISTENER_YEAR -> R.string.hofListenerOfYear
        HofKind.CHAT_YEAR -> R.string.hofChatterOfYear
    }
)

/** "Posluchač listopadu", "Diskutující roku 2026". */
@Composable
fun kindTitle(kind: HofKind, period: LocalDate): String {
    val english = LocalAppLanguage.current.isEnglish
    val month = L10nLogic.hofMonth(english, period.monthValue, genitive = true)
    return when (kind) {
        HofKind.LISTENER_MONTH -> stringResource(R.string.hofListenerOf, month)
        HofKind.CHAT_MONTH -> stringResource(R.string.hofChatterOf, month)
        HofKind.LISTENER_YEAR -> stringResource(R.string.hofListenerOfYearNumber, period.year)
        HofKind.CHAT_YEAR -> stringResource(R.string.hofChatterOfYearNumber, period.year)
    }
}

/** "Listopad 2026" (a month) or "Rok 2026" (as the card's header and the story). */
@Composable
fun periodTitle(period: LocalDate, year: Boolean): String {
    val english = LocalAppLanguage.current.isEnglish
    return if (year) stringResource(R.string.hofYearPeriod, period.year).replaceFirstChar { it.uppercase() }
    else "${L10nLogic.hofMonth(english, period.monthValue, genitive = false).replaceFirstChar { it.uppercase() }} ${period.year}"
}

/** The period in a sentence: "listopad" or "rok 2026" ("Za listopad máš…", "Uložit story za listopad"). */
@Composable
fun periodInSentence(kind: HofKind, period: LocalDate): String =
    if (kind.isYear) stringResource(R.string.hofYearPeriod, period.year)
    else L10nLogic.hofMonth(LocalAppLanguage.current.isEnglish, period.monthValue, genitive = false)

/** "96 h" or "214 zpráv": a value in short. */
@Composable
fun shortValue(kind: HofKind, value: Long): String {
    val english = LocalAppLanguage.current.isEnglish
    return if (kind.isListening) hoursText(english, value)
    else "${StatsFormat.number(english, value.toInt())} ${L10nLogic.memberMessages(english, value.toInt())}"
}

/** "96 h s rádiem" or "214 zpráv v chatu": a value in a sentence. */
@Composable
fun longValue(kind: HofKind, value: Long): String {
    val english = LocalAppLanguage.current.isEnglish
    return if (kind.isListening) stringResource(R.string.statsWithRadio, hoursText(english, value))
    else stringResource(R.string.hofMessagesInChat, shortValue(kind, value))
}

/** Whole hours ("1 012 h"); under an hour, minutes. */
fun hoursText(english: Boolean, seconds: Long): String {
    val hours = HofLogic.hours(seconds)
    return if (hours > 0) "${StatsFormat.number(english, hours.toInt())} h" else StatsFormat.duration(english, seconds.toInt())
}

/** The time a medal's motion runs on: seconds since it appeared, still in tests and with reduced motion. */
@Composable
private fun rememberStart() = remember { System.nanoTime() / 1e9 }

/**
 * The hexagon medal: the kicker (MĚSÍC / CHAT / ROK) and "#1" or the year in it. [pop]
 * scales it in (0.6 → 1.06 → 1) after [popDelay] ms; [shine] sweeps the band over it
 * every [shinePeriod] s, starting [shineDelay] s in. All still with reduced motion.
 */
@Composable
fun HofMedal(
    kind: HofKind,
    big: String,
    width: Dp,
    modifier: Modifier = Modifier,
    colors: HofColors = HofColors.of(kind),
    kickerSize: Float = width.value / 8f,
    bigSize: Float = width.value / 3.2f,
    pop: Boolean = false,
    popDelay: Int = 0,
    shine: Boolean = false,
    shineDelay: Double = 1.0,
    shinePeriod: Double = 6.0,
    thirdRing: Boolean = false,
    description: String? = null,
) {
    val animate = LocalAnimationsEnabled.current && !LocalReduceMotion.current
    val scale = remember { Animatable(if (pop && animate) 0.6f else 1f) }
    val alpha = remember { Animatable(if (pop && animate) 0f else 1f) }
    if (pop && animate) {
        LaunchedEffect(Unit) {
            kotlinx.coroutines.delay(popDelay.toLong())
            kotlinx.coroutines.coroutineScope {
                launch { alpha.animateTo(1f, tween(350)) }
                scale.animateTo(1f, keyframes {
                    durationMillis = 700
                    0.6f at 0 using CubicBezierEasing(0.2f, 0.9f, 0.3f, 1.2f)
                    1.06f at 490
                    1f at 700
                })
            }
        }
    }
    val start = rememberStart()
    val clock = frameClock(shine && animate)
    val height = width * (104f / 96f)
    Box(
        modifier
            .size(width, height)
            .graphicsLayer { scaleX = scale.value; scaleY = scale.value; this.alpha = alpha.value }
            .then(if (description != null) Modifier.clearAndSetSemantics { contentDescription = description } else Modifier.clearAndSetSemantics { }),
        contentAlignment = Alignment.Center,
    ) {
        Canvas(Modifier.size(width, height)) { with(Hexagon) { drawBadge(colors, thirdRing = thirdRing) } }
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(0.dp)) {
            Text(
                medalKicker(kind), maxLines = 1,
                style = Theme.Typography.manrope(kickerSize, FontWeight.ExtraBold).copy(letterSpacing = (kickerSize * 0.11f).sp, lineHeight = (kickerSize * 1.2f).sp),
                color = colors.ink,
            )
            Text(big, maxLines = 1, style = Theme.Typography.manrope(bigSize, FontWeight.ExtraBold).copy(lineHeight = (bigSize * 1.1f).sp), color = colors.ink)
        }
        if (shine && animate) {
            Box(
                Modifier.size(width, height).drawWithContent {
                    val progress = Shine.progress(clock.value - start, shineDelay, shinePeriod)
                    clipPath(Hexagon.outer(size)) {
                        with(Shine) { drawBand(Rect(0f, 0f, size.width, size.height), progress, alpha = 0.55f) }
                    }
                },
            )
        }
    }
}

/** The small plain hexagon: next to a name in the chat, in lists of wins. */
@Composable
fun HofHexIcon(kind: HofKind?, width: Dp, modifier: Modifier = Modifier, colors: HofColors = kind?.let { HofColors.of(it) } ?: HofColors.locked) {
    Canvas(modifier.size(width, width * (104f / 96f))) { drawPath(Hexagon.outer(size), colors.fill) }
}

/** The big kicker / value inside the medal: "#1", or the year on a year's medal where the design shows it. */
fun medalBig(kind: HofKind, period: LocalDate, yearNumber: Boolean): String = if (kind.isYear && yearNumber) "${period.year}" else "#1"
