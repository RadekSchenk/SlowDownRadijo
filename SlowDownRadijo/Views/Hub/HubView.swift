import SwiftUI

/// The hamburger menu opened from `AppHeaderView` — everything that
/// doesn't belong on a primary tab: WhatsApp, how to listen (1.5),
/// settings, the station's own "Novinky" feed (which also holds its notification toggle), and feedback
/// (always last). Presented as the sheet's root `NavigationStack`, so each
/// row pushes on top of it rather than opening as its own sheet.
///
/// Styled after the home screen: 20pt margins, 24pt headings, and the menu
/// itself as a divider-separated list like "Pořady".
///
/// The language switch sits right under the title, not in Settings:
/// someone who doesn't read Czech has to find it without reading the
/// menu, so each language is named in itself ("English").
struct HubView: View {
    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private static let whatsAppURL = URL(string: "https://wa.me/420720600811")!

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                        header
                        LanguageSwitch()
                    }

                    VStack(spacing: 0) {
                        // First and most prominent — the station leans on
                        // this channel heavily on-air.
                        ListDivider()
                        Button {
                            Analytics.shared.track(.linkOpened(target: "whatsapp"))
                            openURL(Self.whatsAppURL)
                        } label: {
                            row(icon: "message.fill", title: L10n.hubWhatsAppRow, subtitle: L10n.hubWhatsAppRowSubtitle)
                        }
                        .buttonStyle(.plain)

                        // 1.5: the web page "Jak si nás pustit" as a screen.
                        ListDivider()
                        NavigationLink {
                            ListenView()
                        } label: {
                            row(icon: "dot.radiowaves.left.and.right", title: L10n.hubListenRow, subtitle: L10n.hubListenRowSubtitle)
                        }
                        .buttonStyle(.plain)

                        // 1.6: the Mac app, sent to oneself.
                        if !Platform.isMac {
                            ListDivider()
                            MacAppShareRow()
                        }

                        ListDivider()
                        NavigationLink {
                            SettingsView()
                        } label: {
                            row(icon: "gearshape.fill", title: L10n.hubSettingsRow, subtitle: L10n.hubSettingsRowSubtitle)
                        }
                        .buttonStyle(.plain)

                        ListDivider()
                        NavigationLink {
                            NewsListView()
                        } label: {
                            row(icon: "newspaper.fill", title: L10n.hubNewsRow, subtitle: L10n.hubNewsRowSubtitle)
                        }
                        .buttonStyle(.plain)

                        // 1.5: who we are, contact and partners.
                        ListDivider()
                        NavigationLink {
                            AboutView()
                        } label: {
                            row(icon: "info.circle.fill", title: L10n.hubAboutRow, subtitle: L10n.hubAboutRowSubtitle)
                        }
                        .buttonStyle(.plain)

                        // Always last among the menu rows, per explicit request.
                        ListDivider()
                        NavigationLink {
                            FeedbackView()
                                .onAppear { Analytics.shared.screen(.feedback) }
                        } label: {
                            row(icon: "envelope.fill", title: L10n.hubFeedbackRow, subtitle: L10n.hubFeedbackRowSubtitle)
                        }
                        .buttonStyle(.plain)
                    }

                    socialSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, Theme.Spacing.xl)
            }
            .background(Theme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { Analytics.shared.screen(.menu) }
        }
        // Toasts from screens pushed in the menu (Settings ▸ show reminders).
        .toastOverlay()
    }

    private var header: some View {
        HStack {
            Text(L10n.hubTitle)
                .font(Theme.Typography.Heading.page)
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: 0)
            HeaderIconButton(systemName: "xmark") { dismiss() }
                .accessibilityLabel(L10n.close)
        }
    }

    private func row(icon: String, title: String, subtitle: String) -> some View {
        ListRow(title: title, subtitle: subtitle) {
            ListRowIcon(systemName: icon)
        } trailing: {
            ListRowChevron()
        }
    }

    private var socialSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Text(L10n.hubSocialTitle)
                .font(Theme.Typography.Heading.section)
                .foregroundStyle(Theme.textPrimary)

            SocialLinksRow()
        }
    }
}

/// Čeština / English, side by side: the Menu on the phone, Nastavení on the Mac.
struct LanguageSwitch: View {
    @ObservedObject private var loc = LocalizationManager.shared

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppLanguage.allCases) { language in
                languageOption(language)
            }
        }
        .padding(3)
        .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: Theme.Radius.toast, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.settingsLanguageTitle)
    }

    private func languageOption(_ language: AppLanguage) -> some View {
        let isSelected = loc.language == language
        return Button {
            guard !isSelected else { return }
            loc.language = language
            Analytics.shared.track(.languageChanged(to: language.rawValue))
        } label: {
            Text(language.displayName)
                .font(isSelected
                      ? Theme.Typography.Manrope.extraBold(size: 14, relativeTo: .subheadline)
                      : Theme.Typography.Manrope.semibold(size: 14, relativeTo: .subheadline))
                .foregroundStyle(isSelected ? Theme.textPrimary : Theme.mutedText)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background(
                    isSelected ? Theme.statsCardRaised : .clear,
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("language.\(language.rawValue)")
        .animation(Motion.smoothOut(Motion.fast), value: isSelected)
    }
}
