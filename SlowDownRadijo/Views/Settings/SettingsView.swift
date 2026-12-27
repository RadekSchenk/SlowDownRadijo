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
    @State private var isShowingPhoneApps = false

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
        // At the same height as the Mac's other pages.
        .ignoresSafeArea(edges: Platform.isMac ? .top : [])
        .macHidesTopScrollEdge()
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { Analytics.shared.screen(.settings) }
        .sheet(isPresented: $isShowingPrivacyPolicy) {
            SafariView(url: Self.privacyPolicyURL)
        }
        .sheet(isPresented: $isShowingPhoneApps) {
            PhoneAppsSheet()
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
        .padding(.horizontal, Theme.Spacing.page)
        .padding(.top, 20)
        .padding(.bottom, Theme.Spacing.xl)
    }

    /// The Mac: one column of grouped cards, the way macOS's own settings
    /// read: a short title and a line under it on the left, the control
    /// on the right, every row the same rhythm. Then what the sidebar
    /// leaves out (Ostatní), the socials and the version.
    private var macContent: some View {
        VStack(alignment: .leading, spacing: 36) {
            MacPageTitle(title: L10n.settingsTitle)

            VStack(alignment: .leading, spacing: 28) {
                group(L10n.macSettingsPlayback) {
                    autoplayRow
                    MacCardDivider()
                    qualityRow
                }
                group(L10n.macSettingsNotifications) {
                    remindersRow
                }
                group(L10n.macSettingsLook) {
                    macRow(L10n.settingsLanguageTitle) {
                        LanguageSwitch()
                            .overlay {
                                RoundedRectangle(cornerRadius: Theme.Radius.toast, style: .continuous)
                                    .strokeBorder(Theme.hairline(0.1))
                            }
                            .frame(width: 220)
                    }
                    if WinterSeason.isWinter() {
                        MacCardDivider()
                        winterRow
                    }
                }
                group(L10n.macSettingsPrivacy) {
                    statsRow
                    MacCardDivider()
                    analyticsRow
                    MacCardDivider()
                    privacyPolicyRow
                    MacCardDivider()
                    deleteStatsRow
                }
                group(L10n.profileOtherSection) {
                    // 1.6: the phone apps as QR codes.
                    Button {
                        Analytics.shared.track(.crossAppPromo(action: "opened", target: "phone", placement: "settings"))
                        isShowingPhoneApps = true
                    } label: {
                        macRow(L10n.promoPhoneRowTitle, L10n.promoPhoneRowSubtitle) {
                            Image(systemName: "qrcode")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Theme.lavender)
                        }
                    }
                    .buttonStyle(.plain)
                    MacCardDivider()
                    pageLink(L10n.hubFeedbackRow) { FeedbackView() }
                    MacCardDivider()
                    pageLink(L10n.hubListenRow) { ListenView() }
                    MacCardDivider()
                    pageLink(L10n.hubAboutRow) { AboutView() }
                }

                VStack(alignment: .leading, spacing: 14) {
                    SocialLinksRow()
                    aboutFooter
                    debugLine
                }
                .padding(.top, Theme.Spacing.xs)
            }
            .frame(maxWidth: Platform.macColumn, alignment: .leading)
        }
        .padding(.top, 56)
        .padding(.bottom, Theme.Spacing.xxl)
        .macPageColumn()
    }

    /// A Mac settings group: a small heading over a rounded card of rows.
    private func group<Content: View>(_ title: String, @ViewBuilder rows: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            MacKicker(text: title)
                .padding(.leading, Theme.Spacing.xs)
            VStack(alignment: .leading, spacing: 0) {
                rows()
            }
            .padding(.horizontal, Theme.Spacing.page)
            .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: Theme.Radius.option, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.option, style: .continuous)
                    .strokeBorder(Theme.hairline(0.05))
            }
        }
    }

    /// One Mac settings row: the title and a quiet line under it, the
    /// control centred on the right.
    private func macRow<Trailing: View>(
        _ title: String,
        _ subtitle: String? = nil,
        titleColor: Color = Theme.textPrimary,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(alignment: .center, spacing: Theme.Spacing.lg) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(title)
                    .font(Theme.Typography.Copy.link)
                    .foregroundStyle(titleColor)
                if let subtitle {
                    Text(subtitle)
                        .font(Theme.Typography.Copy.caption)
                        .foregroundStyle(Theme.subtleText)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            trailing()
        }
        .padding(.vertical, subtitle == nil ? 14 : 13)
        .frame(minHeight: 50)
        .contentShape(Rectangle())
    }

    /// A row in the phone's list or the Mac's card.
    @ViewBuilder
    private func row<Trailing: View>(
        _ title: String,
        _ subtitle: String? = nil,
        titleColor: Color = Theme.textPrimary,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        if Platform.isMac {
            macRow(title, subtitle, titleColor: titleColor, trailing: trailing)
        } else {
            ListRow(title: title, subtitle: subtitle, trailing: trailing)
        }
    }

    /// The Mac's chevron is smaller and quieter than the phone's.
    @ViewBuilder
    private var chevron: some View {
        if Platform.isMac {
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.lavender)
        } else {
            ListRowChevron()
        }
    }

    private func pageLink<Destination: View>(_ title: String, @ViewBuilder destination: @escaping () -> Destination) -> some View {
        NavigationLink {
            destination()
                .environment(\.isMacRootPage, false)
        } label: {
            row(title) {
                chevron
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var debugLine: some View {
        #if DEBUG
        Text("DEBUG · \(UserDefaults.standard.string(forKey: ListeningStatsStore.debugKey) ?? "no stats line yet")")
            .font(Theme.Typography.Copy.caption)
            .foregroundStyle(Theme.subtleText)
        #endif
    }

    // MARK: - Rows

    private var autoplayRow: some View {
        row(L10n.settingsAutoplayTitle, L10n.settingsAutoplayDescription) {
            Toggle("", isOn: $autoplayEnabled)
                .labelsHidden()
                .tint(Theme.liveRed)
        }
    }

    /// Only while it's winter: out of season the switch would have nothing
    /// to do. The choice stays.
    private var winterRow: some View {
        row(L10n.winterLookTitle, L10n.winterLookDescription) {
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
            row(L10n.streamQualityTitle, L10n.streamQualityDescription) {
                HStack(spacing: Theme.Spacing.xs) {
                    Text(streamQuality.title)
                        .font(Platform.isMac ? Theme.Typography.Copy.label : Theme.Typography.Copy.row)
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
            row(L10n.showRemindersTitle, L10n.showRemindersSummary(count: reminders.followedIDs.count)) {
                chevron
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var statsRow: some View {
        row(L10n.settingsStatsTitle, L10n.settingsStatsDescription) {
            Toggle("", isOn: $statsEnabled)
                .labelsHidden()
                .tint(Theme.liveRed)
        }
    }

    private var analyticsRow: some View {
        row(L10n.settingsAnalyticsTitle, L10n.settingsAnalyticsDescription) {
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
            row(
                L10n.settingsStatsDeleteTitle,
                L10n.settingsStatsDeleteDescription,
                titleColor: Platform.isMac ? Theme.liveRed : Theme.textPrimary
            ) {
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
            row(L10n.settingsPrivacyPolicy) {
                chevron
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var aboutFooter: some View {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return Text(L10n.settingsAbout(version: version, build: build))
            .font(Platform.isMac ? Theme.Typography.Copy.caption : Theme.Typography.Copy.text)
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
