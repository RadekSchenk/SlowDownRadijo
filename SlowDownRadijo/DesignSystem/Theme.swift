import SwiftUI
import UIKit

/// Visual identity derived from slowdownradijo.cz (logo + theme CSS).
///
/// The website itself mixes two different purples (a vivid magenta-purple
/// gradient `#7d08d7 → #570397` used for buttons/links, and a flatter
/// indigo-purple `#544495` used in the logo mark) plus a warm
/// yellow→orange→red gradient in the logo's "sun" icon. For the app we
/// unify this into one coherent system rather than reproducing the web's
/// inconsistency: the warm sunburst gradient becomes the single primary
/// accent (play button, active states, CTAs), and the indigo brand purple
/// is used sparingly as a secondary tint. Backgrounds follow the site's
/// dark theme (`#101010` / `#111618`).
enum Theme {
    /// The colours come from `design/tokens.json` through the generated
    /// `DesignTokens` (tools/design/generate_tokens.py). The app is dark
    /// only, so Theme is `DesignTokens.dark`; `DesignTokens.light` is
    /// prepared for a light mode that isn't switched on.
    static let colors = DesignTokens.dark

    // Backgrounds — the app is dark-only (there is no light mode and no
    // appearance toggle; `UIUserInterfaceStyle` is pinned to Dark too).
    // The page background matches the "Co hrálo" card redesign's frame
    // background (`#120e25`, updated 2026-08-23 from the earlier `#1a1535`) —
    // reused as the one background across the whole app rather than just
    // that one screen.
    static let background = colors.background
    static let surface = colors.surface
    static let surfaceElevated = colors.surfaceElevated
    /// The tab bar deliberately did **not** follow `background`'s
    /// 2026-08-23 update (`#1a1535` → `#120e25`) — Figma's `bottom-nav`
    /// spec still uses the old `#1a1535` for a subtle visual separation
    /// from the page content above it. Light-mode value matches
    /// `background`'s own light value, unchanged.
    static let tabBarBackground = colors.tabBarBackground
    /// Home screen's secondary text (`#b8afdc`) — "Pořad končí za…",
    /// progress times, disclosure links, subtitles. Brighter than `lavender`.
    static let mutedText = colors.mutedText
    /// Quieter tertiary text (`#a699b8`) — names/details under a row title.
    static let subtleText = colors.subtleText
    /// Solid list-row divider (`#332b4d`).
    static let divider = colors.divider
    /// Statistiky cards (`#1a1535` in Figma).
    static let statsCard = colors.statsCard
    /// The smaller metric tiles on the home screen's stats block (`#241c3a`).
    static let statsCardRaised = colors.statsCardRaised
    /// Non-peak bars of the weekly chart (`#665781`).
    static let statsBarMuted = colors.statsBarMuted
    /// The unselected tab label/icon color stayed at the old `lavender`
    /// dark value (`#b8afdc`) even after `lavender` itself moved to `#8f89a9`.
    static let tabBarUnselected = mutedText

    // Brand
    /// Matches the Figma splash screen's background exactly (`#433785`) —
    /// slightly deeper than the logo mark's own flat purple.
    static let brandPurple = colors.brandPurple
    static let sunYellow = colors.sunYellow
    /// Updated to the exact flat-redesign value (`#e8652b`, was `#ed8235`) —
    /// close enough to be the "same" orange, but this is now the source of
    /// truth for the single-color flat accent (play button, ON-AIR badge,
    /// progress fill).
    static let sunOrange = colors.sunOrange
    static let sunRed = colors.sunRed
    /// The action color (`#db304e`): play button, progress fill, selected
    /// tab, and every primary control on Vzkaz and Podpora. `sunOrange` is
    /// legacy — only screens not yet restyled to the home screen still use it.
    static let liveRed = colors.liveRed
    /// `liveRed` for text under 19 pt, light enough to read on the dark surfaces.
    static let liveText = colors.liveText
    /// Flat, muted fill for the *unplayed* bars of the Vzkaz recording
    /// waveform (`#2a263b`).
    static let waveformMuted = colors.waveformMuted
    /// The *unplayed* part of the Pořady list's progress track
    /// (`ShowProgressTrack`, `#b8afdc`).
    static let equalizerUnplayed = colors.equalizerUnplayed

    static let accentGradient = DesignTokens.Gradients.accentGradient

    /// Same three stops as `accentGradient`, rotated vertical — red grounded
    /// at the bottom rising to yellow at the top.
    static let accentGradientVertical = DesignTokens.Gradients.accentGradientVertical

    /// Muted lavender used for secondary text in the flat redesign — a
    /// tinted alternative to a plain white-opacity gray, giving text a
    /// warmer, more "branded" look than generic gray would. Matches the
    /// "Co hrálo" card redesign's muted text (`#8f89a9`, updated 2026-08-23
    /// from the brighter `#b8afdc`).
    static let lavender = colors.lavender
    /// Warm gold used for small "not the main accent" highlights — the
    /// "PRÁVĚ HRAJE" kicker label and the Spotify CTA. Deliberately not
    /// Spotify's own green: the redesign keeps every accent in-house rather
    /// than borrowing a third party's brand color.
    static let gold = colors.gold
    /// A legible accent purple for text/icons/borders — distinct from
    /// `brandPurple`, which is a *fixed* color deliberately kept constant
    /// for the splash screen background and decorative glows, where it's
    /// never read as foreground text against a variable background. This
    /// one is a lighter purple that stays readable against
    /// `surface`/`background`. No longer used by the "Najít na Spotify" pill,
    /// which reverted to `spotifyGreen` as of the 2026-08-23 redesign —
    /// kept in case another screen needs a legible purple.
    static let purpleAccent = colors.purpleAccent

    /// Spotify's brand green, used by the "Najít na Spotify" action chip
    /// (`TrackDetailsRow`) — a filled, 10%-opacity tint chip rather than
    /// legible-on-dark text, so the brand color reads fine without the
    /// legibility problem the earlier `purpleAccent` swap was solving.
    /// Updated 2026-08-23 to the "Co hrálo" redesign's exact value
    /// (`#00ca47`, was `#1ed760`).
    static let spotifyGreen = colors.spotifyGreen

    // Text
    static let textPrimary = colors.textPrimary
    static let textSecondary = colors.textSecondary
    static let textTertiary = colors.textTertiary

    // Status
    static let statusError = colors.statusError
    static let statusLive = colors.statusLive
    /// The ON-AIR / Živě badge and the live show's tint (`#d91f1f`).
    static let onAirRed = colors.onAirRed
    /// "Odesláno" confirmations on Vzkaz and Podpora (`#28c840`).
    static let successGreen = colors.successGreen

    // Selection and charts (were written out in the screens before 1.7)
    /// A selected segment or time chip (`#3a2f5c`).
    static let selectedFill = colors.selectedFill
    /// The selected day in the home programme (`#29213f`).
    static let selectedFillSubtle = colors.selectedFillSubtle
    /// Unselected day numbers in the home programme (`#807894`).
    static let dayUnselected = colors.dayUnselected
    /// The "Co hrálo" equalizer bars (`#8c839c`).
    static let equalizerBar = colors.equalizerBar
    /// The dots on the listening timeline (`#6f6694`).
    static let timelineDot = colors.timelineDot
    /// The reply thread line in chat (`#5a507c`).
    static let chatThread = colors.chatThread
    /// The red glow on the Statistiky / member cards (`#ff3b4e`).
    static let glowRed = colors.glowRed
    /// The label on those glow cards (`#ffd0d5`).
    static let glowLabel = colors.glowLabel

    // Síň slávy: the purple card, its text and the badges.
    static let hofText = colors.hofText
    static let hofLabel = colors.hofLabel
    static let hofGoldLight = colors.hofGoldLight
    static let hofGoldInk = colors.hofGoldInk
    static let hofRedLight = colors.hofRedLight
    static let hofRedRing = colors.hofRedRing
    static let hofLockedRing = colors.hofLockedRing
    static let hofLockedText = colors.hofLockedText
    static let hofCardTop = colors.hofCardTop
    static let hofCardMiddle = colors.hofCardMiddle
    /// Faint purple glow behind the contest icon (`#6a5bc2`).
    static let contestGlow = DesignTokens.Palette.violet500
    /// The contest icon on a dark card (`#cfc6ff`).
    static let contestIcon = DesignTokens.Palette.violet200

    /// Faint hairline overlay — card borders, unfilled progress tracks,
    /// translucent pill backgrounds: white at the given opacity.
    static func hairline(_ opacity: Double) -> Color {
        Color.white.opacity(opacity)
    }

    enum Spacing {
        static let xs = DesignTokens.Spacing.xs
        static let sm = DesignTokens.Spacing.sm
        static let md = DesignTokens.Spacing.md
        static let lg = DesignTokens.Spacing.lg
        static let xl = DesignTokens.Spacing.xl
        static let xxl = DesignTokens.Spacing.xxl
        /// The side margin of every page (20).
        static let page = DesignTokens.Spacing.page
    }

    /// Tablets (1.4, Figma "Tablety"): every page's content sits in a
    /// centred column no wider than this (600 of content plus the 20pt
    /// margins); the background and the tab bar still run edge to edge.
    /// On a phone the column is simply the whole screen.
    enum Layout {
        /// The Mac (larger text, a wider window): a little wider.
        static let contentColumnWidth = Platform.isMac
            ? DesignTokens.Layout.contentColumnWidthMac
            : DesignTokens.Layout.contentColumnWidth
    }

    enum Radius {
        /// Text badges (6).
        static let badge = DesignTokens.Radius.badge
        /// Small tiles (8).
        static let tile = DesignTokens.Radius.tile
        /// Buttons, fields and chips as the screens draw them (10).
        static let control = DesignTokens.Radius.control
        /// Toasts (12).
        static let toast = DesignTokens.Radius.toast
        /// Option rows in sheets and forms (14).
        static let option = DesignTokens.Radius.option
        static let card = DesignTokens.Radius.card
        static let button = DesignTokens.Radius.button
        /// Statistiky glow cards (22).
        static let glowCard = DesignTokens.Radius.glowCard
        /// Sheets (24).
        static let sheet = DesignTokens.Radius.sheet
        static let pill = DesignTokens.Radius.pill
    }

    enum Typography {
        /// Manrope is used for every text in the app (the user's own
        /// explicit choice, overriding both the Figma spec's Outfit/Inter
        /// and a suggested SF Pro fallback). Bundled as static TTFs under
        /// `Resources/Fonts`; registered via `UIAppFonts` in Info.plist.
        /// `relativeTo:` keeps it Dynamic-Type-aware despite being a custom
        /// (non-system) font.
        /// Note: the bundled TTFs report their PostScript name as
        /// "ManropeExtraLight-*" — a labeling quirk in Google Fonts' static
        /// instances generated from the variable font (the outlines are the
        /// correct weight; only the internal name is off). Verified by
        /// rendering each file — Regular/Medium/SemiBold/Bold are visually
        /// distinct — so this isn't a case of four copies of one weight.
        enum Manrope {
            /// The Mac app (docs/mac.md) sets every text 15 % larger: it is
            /// read from a desk, not held in the hand, and the Mac has no
            /// Dynamic Type setting to make it larger. 1 on iPhone and iPad.
            static let scale: CGFloat = Platform.isMac ? DesignTokens.Typography.macScale : 1

            /// Static wght-300 instance cut from Google Fonts' `Manrope[wght].ttf`
            /// (same naming scheme as the other weights) — for Figma's big
            /// thin numerals: programme times, day-picker dates.
            static func light(size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
                .custom("ManropeExtraLight-Light", size: size * scale, relativeTo: style)
            }
            static func regular(size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
                .custom("ManropeExtraLight-Regular", size: size * scale, relativeTo: style)
            }
            static func medium(size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
                .custom("ManropeExtraLight-Medium", size: size * scale, relativeTo: style)
            }
            static func semibold(size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
                .custom("ManropeExtraLight-SemiBold", size: size * scale, relativeTo: style)
            }
            static func bold(size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
                .custom("ManropeExtraLight-Bold", size: size * scale, relativeTo: style)
            }
            static func extraBold(size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
                .custom("ManropeExtraLight-ExtraBold", size: size * scale, relativeTo: style)
            }

            /// UIKit bridge for the few chrome surfaces that predate
            /// SwiftUI's `Text` and take an attributed-string `UIFont`
            /// instead — `UITabBarAppearance`/`UINavigationBarAppearance`
            /// (see `RootTabView.configureTabBarAppearance`). `weight` must
            /// match one of the PostScript names above (Regular/Medium/
            /// SemiBold/Bold/ExtraBold). Falls back to the system font so
            /// this chrome never silently goes unstyled if the TTF can't be
            /// found by name.
            static func uiFont(weight: String, size: CGFloat) -> UIFont {
                UIFont(name: "ManropeExtraLight-\(weight)", size: size * scale) ?? .systemFont(ofSize: size * scale, weight: .semibold)
            }
        }

        /// The app's four heading levels, all Manrope ExtraBold. Every
        /// heading uses one of these, so a screen title is the same size on
        /// every tab, a section heading the same in every list:
        ///
        /// * `page` 24 — a screen's own title ("Statistiky", "Pošli vzkaz
        ///   do studia", "Menu", settings pages).
        /// * `hero` 21 — the one big title of a sheet or a card: the show on
        ///   air, the sleep timer, a news article, the voice-message player.
        /// * `section` 19 — a section within a screen ("Pořady", "Tvoje
        ///   statistiky poslechu").
        /// * `item` 17 — an entry in a list: a show in the programme, a
        ///   news post, a menu row.
        enum Heading {
            /// 32 — one big line on a celebratory screen: a winner, a rank, a timer tile.
            static let display = DesignTokens.Typography.headingDisplay.font(scale: Manrope.scale)
            static let page = DesignTokens.Typography.headingPage.font(scale: Manrope.scale)
            static let hero = DesignTokens.Typography.headingHero.font(scale: Manrope.scale)
            static let section = DesignTokens.Typography.headingSection.font(scale: Manrope.scale)
            static let item = DesignTokens.Typography.headingItem.font(scale: Manrope.scale)
        }

        /// The app's text styles under the headings, the same on every
        /// screen:
        ///
        /// * `body` 14 SemiBold — intros, subtitles under a screen title,
        ///   descriptions (usually in `Theme.mutedText`).
        /// * `reading` 16 Regular — only for long reading (a news article)
        ///   and typing (the feedback message).
        /// * `label` 13 SemiBold — dates, small captions, hosts.
        /// * `link` 14 Bold — text links ("Nastavit časovač vypnutí",
        ///   "Zrušit nahrávání").
        /// * `button` 15 ExtraBold — full-width and sheet buttons.
        enum Copy {
            static let body = DesignTokens.Typography.copyBody.font(scale: Manrope.scale)
            static let reading = DesignTokens.Typography.copyReading.font(scale: Manrope.scale)
            static let label = DesignTokens.Typography.copyLabel.font(scale: Manrope.scale)
            static let link = DesignTokens.Typography.copyLink.font(scale: Manrope.scale)
            static let button = DesignTokens.Typography.copyButton.font(scale: Manrope.scale)
            /// 12 SemiBold — small captions under charts and tiles.
            static let caption = DesignTokens.Typography.copyCaption.font(scale: Manrope.scale)
            /// 11 Bold — the smallest labels (badges, chart axes).
            static let micro = DesignTokens.Typography.copyMicro.font(scale: Manrope.scale)
            // Heavier and lighter cuts of the same sizes.
            static let labelStrong = DesignTokens.Typography.copyLabelStrong.font(scale: Manrope.scale)
            static let labelBold = DesignTokens.Typography.copyLabelBold.font(scale: Manrope.scale)
            static let bodyStrong = DesignTokens.Typography.copyBodyStrong.font(scale: Manrope.scale)
            static let row = DesignTokens.Typography.copyRow.font(scale: Manrope.scale)
            static let lead = DesignTokens.Typography.copyLead.font(scale: Manrope.scale)
            static let leadStrong = DesignTokens.Typography.copyLeadStrong.font(scale: Manrope.scale)
            static let captionStrong = DesignTokens.Typography.copyCaptionStrong.font(scale: Manrope.scale)
            static let microStrong = DesignTokens.Typography.copyMicroStrong.font(scale: Manrope.scale)
            /// 14 Regular — running text: descriptions, subtitles of list rows.
            static let text = DesignTokens.Typography.copyText.font(scale: Manrope.scale)
            /// 13 Regular — notes and explanations under a control.
            static let textSmall = DesignTokens.Typography.copyTextSmall.font(scale: Manrope.scale)
        }

        /// Figures: programme times and day-picker dates (22), big statistics (48).
        enum Numeral {
            static let day = DesignTokens.Typography.numeralDay.font(scale: Manrope.scale)
            static let dayStrong = DesignTokens.Typography.numeralDayStrong.font(scale: Manrope.scale)
            static let display = DesignTokens.Typography.numeralDisplay.font(scale: Manrope.scale)
        }
    }
}

extension View {
    /// Matches a Figma fixed line height (e.g. 30pt text on a 38pt line) for
    /// Manrope, whose natural line box is 1.366× the font size: trims or adds
    /// the difference evenly above and below, the way CSS half-leading does.
    func manropeLineHeight(_ lineHeight: CGFloat, fontSize: CGFloat) -> some View {
        padding(.vertical, (lineHeight - fontSize * DesignTokens.Typography.naturalLineHeight) / 2)
    }
}

extension View {
    /// The tablet column (`Theme.Layout.contentColumnWidth`), centred in
    /// whatever width there is. Goes after a page's horizontal padding, so
    /// the padding is part of the column.
    func contentColumn() -> some View {
        frame(maxWidth: Theme.Layout.contentColumnWidth)
            .frame(maxWidth: .infinity)
    }
}

/// The Mac app (Mac Catalyst) or iPhone/iPad — docs/mac.md.
enum Platform {
    static var isMac: Bool {
        #if targetEnvironment(macCatalyst)
        return true
        #else
        return false
        #endif
    }

    /// The width of a Mac page's one column (Nastavení, Statistiky, Program,
    /// Profil), so they all start and end on the same lines.
    static let macColumn: CGFloat = 760
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}
