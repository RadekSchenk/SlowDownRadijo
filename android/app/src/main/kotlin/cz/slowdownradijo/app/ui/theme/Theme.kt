package cz.slowdownradijo.app.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.ui.theme.generated.DesignTokens

/**
 * The design system, the same as the iOS app's
 * `SlowDownRadijo/DesignSystem/Theme.swift`. The values come from
 * `design/tokens.json` through the generated [DesignTokens]
 * (tools/design/generate_tokens.py). The app is dark only, so Theme is
 * [DesignTokens.Dark]; [DesignTokens.Light] is prepared but not switched on.
 */
object Theme {
    val colors = DesignTokens.Dark

    // Backgrounds
    val background = colors.background
    val surface = colors.surface
    val surfaceElevated = colors.surfaceElevated
    val tabBarBackground = colors.tabBarBackground
    val mutedText = colors.mutedText
    val subtleText = colors.subtleText
    val divider = colors.divider
    val statsCard = colors.statsCard
    val statsCardRaised = colors.statsCardRaised
    val statsBarMuted = colors.statsBarMuted
    val tabBarUnselected = mutedText

    // Brand
    val brandPurple = colors.brandPurple
    val sunYellow = colors.sunYellow
    val sunOrange = colors.sunOrange
    val sunRed = colors.sunRed
    val liveRed = colors.liveRed
    /** [liveRed] for text under 19 sp, light enough to read on the dark surfaces. */
    val liveText = colors.liveText
    val waveformMuted = colors.waveformMuted
    val equalizerUnplayed = colors.equalizerUnplayed
    val lavender = colors.lavender
    val gold = colors.gold
    val purpleAccent = colors.purpleAccent
    val spotifyGreen = colors.spotifyGreen

    val accentGradient = DesignTokens.Gradients.accentGradient
    val accentGradientVertical = DesignTokens.Gradients.accentGradientVertical

    // Text
    val textPrimary = colors.textPrimary
    val textSecondary = colors.textSecondary
    val textTertiary = colors.textTertiary

    // Status
    val statusError = colors.statusError
    val statusLive = colors.statusLive
    /** The ON-AIR / Živě badge and the live show's tint (#d91f1f). */
    val onAirRed = colors.onAirRed
    /** "Odesláno" confirmations on Vzkaz and Podpora (#28c840). */
    val successGreen = colors.successGreen

    // Selection and charts (were written out in the screens before 1.7)
    val selectedFill = colors.selectedFill
    val selectedFillSubtle = colors.selectedFillSubtle
    val dayUnselected = colors.dayUnselected
    val equalizerBar = colors.equalizerBar
    val timelineDot = colors.timelineDot
    val chatThread = colors.chatThread
    val glowRed = colors.glowRed
    val glowLabel = colors.glowLabel

    // Síň slávy: the purple card, its text and the badges.
    val hofText = colors.hofText
    val hofLabel = colors.hofLabel
    val hofGoldLight = colors.hofGoldLight
    val hofGoldInk = colors.hofGoldInk
    val hofRedLight = colors.hofRedLight
    val hofRedRing = colors.hofRedRing
    val hofLockedRing = colors.hofLockedRing
    val hofLockedText = colors.hofLockedText
    val hofCardTop = colors.hofCardTop
    val hofCardMiddle = colors.hofCardMiddle
    val contestGlow = DesignTokens.Palette.violet500
    val contestIcon = DesignTokens.Palette.violet200

    /** Faint hairline overlay: white at the given opacity. */
    fun hairline(opacity: Float) = Color.White.copy(alpha = opacity)

    /**
     * Tablets (1.4, Figma "Tablety"): every page's content sits in a centred
     * column no wider than this (600 of content plus the 20 margins); the
     * background and the tab bar still run edge to edge. On a phone the
     * column is the whole screen. See [contentColumn].
     */
    object Layout {
        val contentColumnWidth = DesignTokens.Layout.contentColumnWidth
    }

    object Spacing {
        val xs = DesignTokens.Spacing.xs
        val sm = DesignTokens.Spacing.sm
        val md = DesignTokens.Spacing.md
        val lg = DesignTokens.Spacing.lg
        val xl = DesignTokens.Spacing.xl
        val xxl = DesignTokens.Spacing.xxl
        /** The side margin of every page (20). */
        val page = DesignTokens.Spacing.page
    }

    object Radius {
        val badge = DesignTokens.Radius.badge
        val tile = DesignTokens.Radius.tile
        val control = DesignTokens.Radius.control
        val toast = DesignTokens.Radius.toast
        val option = DesignTokens.Radius.option
        val card = DesignTokens.Radius.card
        val button = DesignTokens.Radius.button
        val glowCard = DesignTokens.Radius.glowCard
        val sheet = DesignTokens.Radius.sheet
        val pill = DesignTokens.Radius.pill
    }

    /** Bottom navigation, as `RootTabView` on iOS. */
    object TabBar {
        val iconSize = DesignTokens.Layout.tabBarIconSize
        val labelSize = DesignTokens.Layout.tabBarLabelSize.value.sp
        val sidePadding = DesignTokens.Layout.tabBarSidePadding
        val topPadding = DesignTokens.Layout.tabBarTopPadding
        val iconLabelSpacing = DesignTokens.Layout.tabBarIconLabelSpacing
    }

    object Typography {
        /** Manrope for every text in the app, from the iOS Resources/Fonts. */
        val manrope = FontFamily(
            Font(R.font.manrope_light, FontWeight.Light),
            Font(R.font.manrope_regular, FontWeight.Normal),
            Font(R.font.manrope_medium, FontWeight.Medium),
            Font(R.font.manrope_semibold, FontWeight.SemiBold),
            Font(R.font.manrope_bold, FontWeight.Bold),
            Font(R.font.manrope_extrabold, FontWeight.ExtraBold),
        )

        fun manrope(size: Float, weight: FontWeight) = TextStyle(
            fontFamily = manrope,
            fontWeight = weight,
            fontSize = size.sp,
        )

        /** A text style from design/tokens.json (size and weight, as [manrope]). */
        fun manrope(style: DesignTokens.Typography.Style) = manrope(style.size, style.weight)

        /**
         * The four heading levels, all Manrope ExtraBold:
         * `page` 24 (a screen's title), `hero` 21 (the one big title of a
         * sheet or card), `section` 19 (a section in a screen), `item` 17
         * (an entry in a list).
         */
        object Heading {
            /** 32: one big line on a celebratory screen, a winner, a rank, a timer tile. */
            val display = manrope(DesignTokens.Typography.headingDisplay)
            val page = manrope(DesignTokens.Typography.headingPage)
            val hero = manrope(DesignTokens.Typography.headingHero)
            val section = manrope(DesignTokens.Typography.headingSection)
            val item = manrope(DesignTokens.Typography.headingItem)
        }

        /**
         * Text under the headings: `body` 14 SemiBold, `reading` 16 Regular
         * (long reading and typing), `label` 13 SemiBold, `link` 14 Bold,
         * `button` 15 ExtraBold.
         */
        object Copy {
            val body = manrope(DesignTokens.Typography.copyBody)
            val reading = manrope(DesignTokens.Typography.copyReading)
            val label = manrope(DesignTokens.Typography.copyLabel)
            val link = manrope(DesignTokens.Typography.copyLink)
            val button = manrope(DesignTokens.Typography.copyButton)
            /** 12 SemiBold — small captions under charts and tiles. */
            val caption = manrope(DesignTokens.Typography.copyCaption)
            /** 11 Bold — the smallest labels (badges, chart axes). */
            val micro = manrope(DesignTokens.Typography.copyMicro)
            // Heavier and lighter cuts of the same sizes.
            val labelStrong = manrope(DesignTokens.Typography.copyLabelStrong)
            val labelBold = manrope(DesignTokens.Typography.copyLabelBold)
            val bodyStrong = manrope(DesignTokens.Typography.copyBodyStrong)
            val row = manrope(DesignTokens.Typography.copyRow)
            val lead = manrope(DesignTokens.Typography.copyLead)
            val leadStrong = manrope(DesignTokens.Typography.copyLeadStrong)
            val captionStrong = manrope(DesignTokens.Typography.copyCaptionStrong)
            val microStrong = manrope(DesignTokens.Typography.copyMicroStrong)
            /** 14 Regular — running text: descriptions, subtitles of list rows. */
            val text = manrope(DesignTokens.Typography.copyText)
            /** 13 Regular — notes and explanations under a control. */
            val textSmall = manrope(DesignTokens.Typography.copyTextSmall)
        }

        /** Figures: programme times and day-picker dates (22), big statistics (48). */
        object Numeral {
            val day = manrope(DesignTokens.Typography.numeralDay)
            val dayStrong = manrope(DesignTokens.Typography.numeralDayStrong)
            val display = manrope(DesignTokens.Typography.numeralDisplay)
        }
    }
}

private val colorScheme = darkColorScheme(
    primary = Theme.liveRed,
    onPrimary = Theme.textPrimary,
    secondary = Theme.brandPurple,
    background = Theme.background,
    onBackground = Theme.textPrimary,
    surface = Theme.background,
    onSurface = Theme.textPrimary,
    surfaceVariant = Theme.statsCard,
    onSurfaceVariant = Theme.mutedText,
    outline = Theme.divider,
    error = Theme.statusError,
)

@Composable
fun SlowDownTheme(content: @Composable () -> Unit) = cz.slowdownradijo.app.ui.components.CapFontScale(cz.slowdownradijo.app.ui.components.APP_MAX_FONT_SCALE) {
    MaterialTheme(
        colorScheme = colorScheme,
        typography = MaterialTheme.typography.run {
            copy(
                bodyLarge = Theme.Typography.Copy.reading,
                bodyMedium = Theme.Typography.Copy.body,
                labelMedium = Theme.Typography.Copy.label,
                titleLarge = Theme.Typography.Heading.page,
            )
        },
        content = content,
    )
}
