package cz.slowdownradijo.app.ui

import androidx.compose.ui.unit.sp
import androidx.test.ext.junit.runners.AndroidJUnit4
import cz.slowdownradijo.app.ui.theme.Theme
import cz.slowdownradijo.app.ui.theme.generated.DesignTokens
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Test
import org.junit.runner.RunWith

/**
 * The generated design tokens (design/tokens.json → DesignTokens.kt) say the
 * same as the hand-written [Theme] the screens use, so moving Theme onto
 * DesignTokens later changes nothing on screen.
 */
@RunWith(AndroidJUnit4::class)
class DesignTokensTest {
    private val dark = DesignTokens.Dark

    @Test fun darkColorsEqualTheme() {
        val pairs = listOf(
            "background" to (dark.background to Theme.background),
            "surface" to (dark.surface to Theme.surface),
            "surfaceElevated" to (dark.surfaceElevated to Theme.surfaceElevated),
            "tabBarBackground" to (dark.tabBarBackground to Theme.tabBarBackground),
            "mutedText" to (dark.mutedText to Theme.mutedText),
            "subtleText" to (dark.subtleText to Theme.subtleText),
            "divider" to (dark.divider to Theme.divider),
            "statsCard" to (dark.statsCard to Theme.statsCard),
            "statsCardRaised" to (dark.statsCardRaised to Theme.statsCardRaised),
            "statsBarMuted" to (dark.statsBarMuted to Theme.statsBarMuted),
            "tabBarUnselected" to (dark.tabBarUnselected to Theme.tabBarUnselected),
            "brandPurple" to (dark.brandPurple to Theme.brandPurple),
            "sunYellow" to (dark.sunYellow to Theme.sunYellow),
            "sunOrange" to (dark.sunOrange to Theme.sunOrange),
            "sunRed" to (dark.sunRed to Theme.sunRed),
            "liveRed" to (dark.liveRed to Theme.liveRed),
            "waveformMuted" to (dark.waveformMuted to Theme.waveformMuted),
            "equalizerUnplayed" to (dark.equalizerUnplayed to Theme.equalizerUnplayed),
            "lavender" to (dark.lavender to Theme.lavender),
            "gold" to (dark.gold to Theme.gold),
            "purpleAccent" to (dark.purpleAccent to Theme.purpleAccent),
            "spotifyGreen" to (dark.spotifyGreen to Theme.spotifyGreen),
            "textPrimary" to (dark.textPrimary to Theme.textPrimary),
            "textSecondary" to (dark.textSecondary to Theme.textSecondary),
            "textTertiary" to (dark.textTertiary to Theme.textTertiary),
            "statusError" to (dark.statusError to Theme.statusError),
            "statusLive" to (dark.statusLive to Theme.statusLive),
            "hairline08" to (dark.hairline08 to Theme.hairline(0.08f)),
            "hairline12" to (dark.hairline12 to Theme.hairline(0.12f)),
        )
        for ((name, pair) in pairs) assertEquals(name, pair.second, pair.first)
    }

    @Test fun spacingRadiusAndLayoutEqualTheme() {
        assertEquals(Theme.Spacing.xs, DesignTokens.Spacing.xs)
        assertEquals(Theme.Spacing.sm, DesignTokens.Spacing.sm)
        assertEquals(Theme.Spacing.md, DesignTokens.Spacing.md)
        assertEquals(Theme.Spacing.lg, DesignTokens.Spacing.lg)
        assertEquals(Theme.Spacing.xl, DesignTokens.Spacing.xl)
        assertEquals(Theme.Spacing.xxl, DesignTokens.Spacing.xxl)
        assertEquals(Theme.Radius.card, DesignTokens.Radius.card)
        assertEquals(Theme.Radius.button, DesignTokens.Radius.button)
        assertEquals(Theme.Radius.pill, DesignTokens.Radius.pill)
        assertEquals(Theme.Layout.contentColumnWidth, DesignTokens.Layout.contentColumnWidth)
        assertEquals(Theme.TabBar.iconSize, DesignTokens.Layout.tabBarIconSize)
        assertEquals(Theme.TabBar.topPadding, DesignTokens.Layout.tabBarTopPadding)
        assertEquals(Theme.TabBar.iconLabelSpacing, DesignTokens.Layout.tabBarIconLabelSpacing)
        assertEquals(Theme.TabBar.labelSize, DesignTokens.Layout.tabBarLabelSize.value.sp)
    }

    @Test fun textStylesEqualTheme() {
        val t = DesignTokens.Typography
        val pairs = listOf(
            Theme.Typography.Heading.page to t.headingPage,
            Theme.Typography.Heading.hero to t.headingHero,
            Theme.Typography.Heading.section to t.headingSection,
            Theme.Typography.Heading.item to t.headingItem,
            Theme.Typography.Copy.body to t.copyBody,
            Theme.Typography.Copy.reading to t.copyReading,
            Theme.Typography.Copy.label to t.copyLabel,
            Theme.Typography.Copy.link to t.copyLink,
            Theme.Typography.Copy.button to t.copyButton,
        )
        for ((theme, token) in pairs) {
            val style = token.toTextStyle()
            assertEquals(theme.fontSize, style.fontSize)
            assertEquals(theme.fontWeight, style.fontWeight)
            assertEquals(theme.fontFamily, style.fontFamily)
        }
    }

    @Test fun lightSchemeIsPreparedAndDiffers() {
        val light = DesignTokens.Light
        assertNotEquals(dark.background, light.background)
        assertNotEquals(dark.textPrimary, light.textPrimary)
        // The action colour and the brand stay the same in both appearances.
        assertEquals(dark.liveRed, light.liveRed)
        assertEquals(dark.brandPurple, light.brandPurple)
    }

    @Test fun motionMatchesIos() {
        assertEquals(250, DesignTokens.Motion.fastMillis)
        assertEquals(350, DesignTokens.Motion.mediumMillis)
    }
}
