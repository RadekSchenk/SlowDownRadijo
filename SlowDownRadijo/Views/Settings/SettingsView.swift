import SwiftUI

/// Pushed from the hamburger menu — the autoplay toggle, show reminders,
/// the listening-stats controls and the privacy policy, as a divider-separated list like the
/// home screen's "Pořady".
/// Language lives in `AppHeaderView`; feedback
/// and the news-notification toggle have their own homes in the menu.
struct SettingsView: View {
    @ObservedObject private var loc = LocalizationManager.shared
    @ObservedObject private var reminders = ShowReminderStore.shared
    @ObservedObject private var analytics = Analytics.shared
    @AppStorage("autoplayEnabled") private var autoplayEnabled = true
    @AppStorage(WinterSeason.enabledKey) private var winterLookEnabled = true
    @AppStorage(StatsConfig.enabledKey) private var statsEnabled = true
    @AppStorage(StreamQuality.storageKey) private var streamQuality: StreamQuality = .auto
    @Environment(\.dismiss) private var dismiss
    @State private var isShowingPrivacyPolicy = false
    @State private var isConfirmingStatsDeletion = false
    @State private var statsAlert: StatsAlert?

    private struct StatsAlert {
        let title: String
        var message: String?
    }

    private static let privacyPolicyURL = URL(string: "https://slowdownradijo.cz/ochrana-osobnich-udaju/")!

    var body: some View {
        ScrollView {
            if Platform.isMac {
                macContent
            } else {
                phoneContent
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { Analytics.shared.screen(.settings) }
        .sheet(isPresented: $isShowingPrivacyPolicy) {
            SafariView(url: Self.privacyPolicyURL)
        }
        .onChange(of: statsEnabled) { _, _ in
            ListeningTracker.shared.enabledPreferenceChanged()
        }
        .onChange(of: streamQuality) { _, _ in
            AppServices.shared.player.streamQualityChanged()
        }
        .confirmationDialog(
            L10n.statsDeleteConfirmTitle,
            isPresented: $isConfirmingStatsDeletion,
            titleVisibility: .visible
        ) {
            Button(L10n.statsDeleteConfirmAction, role: .destructive) {
                Task {
                    do {
                        try await ListeningTracker.shared.deleteAllData()
                        statsAlert = StatsAlert(title: L10n.statsDeletedTitle)
                    } catch {
                        statsAlert = StatsAlert(title: L10n.statsDeleteFailedTitle, message: L10n.statsDeleteFailedMessage)
                    }
                }
            }
            Button(L10n.statsDeleteCancel, role: .cancel) {}
        } message: {
            Text(L10n.statsDeleteConfirmMessage)
        }
        .alert(
            statsAlert?.title ?? "",
            isPresented: Binding(
                get: { statsAlert != nil },
                set: { if !$0 { statsAlert = nil } }
            )
        ) {
            Button(L10n.ok, role: .cancel) {}
        } message: {
            if let message = statsAlert?.message {
                Text(message)
            }
        }
    }

    // MARK: - Layouts

    /// The phone: one list, pushed from the Menu.
    private var phoneContent: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            BackHeaderView(title: L10n.settingsTitle, onBack: { dismiss() })

            VStack(spacing: 0) {
                ListDivider()
                autoplayRow
                if WinterSeason.isWinter() {
                    ListDivider()
                    winterRow
                }
                ListDivider()
                qualityRow
                ListDivider()
                remindersRow
                ListDivider()
                statsRow
                ListDivider()
                analyticsRow
                ListDivider()
                deleteStatsRow
                ListDivider()
                privacyPolicyRow
                ListDivider()
            }

            aboutFooter
            debugLine
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, Theme.Spacing.xl)
    }

    /// The Mac (Figma 12639:541): grouped cards in two columns, with the
    /// language and what the sidebar leaves out (Ostatní).
    private var macContent: some View {
        VStack(alignment: .leading, spacing: 36) {
            MacPageTitle(title: L10n.settingsTitle)

            HStack(alignment: .top, spacing: 32) {
                VStack(alignment: .leading, spacing: 32) {
                    group(L10n.macSettingsPlayback) {
                        autoplayRow
                        MacCardDivider()
                        qualityRow
                    }
                    group(L10n.macSettingsNotifications) {
                        remindersRow
                    }
                    group(L10n.macSettingsLook) {
                        if WinterSeason.isWinter() {
                            winterRow
                            MacCardDivider()
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            Text(L10n.settingsLanguageTitle)
                                .font(Theme.Typography.Manrope.bold(size: 15, relativeTo: .subheadline))
                                .foregroundStyle(Theme.textPrimary)
                            LanguageSwitch()
                                .frame(maxWidth: 320)
                        }
                        .padding(.vertical, 16)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)

                VStack(alignment: .leading, spacing: 32) {
                    group(L10n.macSettingsPrivacy) {
                        statsRow
                        MacCardDivider()
                        analyticsRow
                        MacCardDivider()
                        deleteStatsRow
                        MacCardDivider()
                        privacyPolicyRow
                    }
                    group(L10n.profileOtherSection) {
                        pageLink(L10n.hubFeedbackRow) { FeedbackView() }
                        MacCardDivider()
                        pageLink(L10n.hubListenRow) { ListenView() }
                        MacCardDivider()
                        pageLink(L10n.hubAboutRow) { AboutView() }
                    }
                    SocialLinksRow()
                    aboutFooter
                    debugLine
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .padding(.top, 56)
        .padding(.bottom, 48)
        .macPageColumn()
    }

    /// A Mac settings group: a small heading over a rounded card of rows.
    private func group<Content: View>(_ title: String, @ViewBuilder rows: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            MacKicker(text: title)
            VStack(alignment: .leading, spacing: 0) {
                rows()
            }
            .padding(.horizontal, 18)
            .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private func pageLink<Destination: View>(_ title: String, @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink {
            destination()
                .environment(\.isMacRootPage, false)
        } label: {
            ListRow(title: title) {
                ListRowChevron()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var debugLine: some View {
        #if DEBUG
        Text("DEBUG · \(UserDefaults.standard.string(forKey: ListeningStatsStore.debugKey) ?? "no stats line yet")")
            .font(Theme.Typography.Manrope.regular(size: 11, relativeTo: .caption2))
            .foregroundStyle(Theme.subtleText)
        #endif
    }

    // MARK: - Rows

    private var autoplayRow: some View {
        ListRow(title: L10n.settingsAutoplayTitle, subtitle: L10n.settingsAutoplayDescription) {
            Toggle("", isOn: $autoplayEnabled)
                .labelsHidden()
                .tint(Theme.liveRed)
        }
    }

    /// Only while it's winter: out of season the switch would have nothing
    /// to do. The choice stays.
    private var winterRow: some View {
        ListRow(title: L10n.winterLookTitle, subtitle: L10n.winterLookDescription) {
            Toggle("", isOn: $winterLookEnabled)
                .labelsHidden()
                .tint(Theme.liveRed)
        }
    }

    private var qualityRow: some View {
        Menu {
            Picker(L10n.streamQualityTitle, selection: $streamQuality) {
                ForEach(StreamQuality.allCases) { quality in
                    Text(quality.title).tag(quality)
                }
            }
        } label: {
            ListRow(title: L10n.streamQualityTitle, subtitle: L10n.streamQualityDescription) {
                HStack(spacing: 4) {
                    Text(streamQuality.title)
                        .font(Theme.Typography.Manrope.semibold(size: 15, relativeTo: .subheadline))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote.weight(.semibold))
                }
                .foregroundStyle(Theme.textPrimary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(streamQuality.title)
    }

    private var remindersRow: some View {
        NavigationLink {
            ShowRemindersView()
                .environment(\.isMacRootPage, false)
        } label: {
            ListRow(
                title: L10n.showRemindersTitle,
                subtitle: L10n.showRemindersSummary(count: reminders.followedIDs.count)
            ) {
                ListRowChevron()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var statsRow: some View {
        ListRow(title: L10n.settingsStatsTitle, subtitle: L10n.settingsStatsDescription) {
            Toggle("", isOn: $statsEnabled)
                .labelsHidden()
                .tint(Theme.liveRed)
        }
    }

    private var analyticsRow: some View {
        ListRow(title: L10n.settingsAnalyticsTitle, subtitle: L10n.settingsAnalyticsDescription) {
            Toggle("", isOn: Binding(
                get: { analytics.isEnabled },
                set: { analytics.setConsent($0) }
            ))
            .labelsHidden()
            .tint(Theme.liveRed)
        }
    }

    private var deleteStatsRow: some View {
        Button {
            isConfirmingStatsDeletion = true
        } label: {
            ListRow(title: L10n.settingsStatsDeleteTitle, subtitle: L10n.settingsStatsDeleteDescription) {
                EmptyView()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var privacyPolicyRow: some View {
        Button {
            isShowingPrivacyPolicy = true
        } label: {
            ListRow(title: L10n.settingsPrivacyPolicy) {
                ListRowChevron()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var aboutFooter: some View {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return Text(L10n.settingsAbout(version: version, build: build))
            .font(Theme.Typography.Manrope.regular(size: 14, relativeTo: .footnote))
            .foregroundStyle(Theme.subtleText)
    }
}

/// A hairline between the rows of a Mac settings card.
struct MacCardDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.hairline(0.08))
            .frame(height: 1)
    }
}
