import SwiftUI

/// The show's page (1.5), opened by tapping a show in the programme: its
/// photo and name, when it's next on, the reminder bell, what it's about,
/// when it's on during the week, and who makes it (each opens their
/// profile). As `ShowDetailScreen` on Android.
///
/// Every show page has the same parts in the same order, whatever the
/// web had: the texts come from `hosts.json`, edited to the same length.
struct ShowDetailView: View {
    let show: Show
    @ObservedObject var scheduleStore: ScheduleStore
    /// Shown as the root of its sheet (a close button) or pushed from a
    /// host's profile (a back button).
    var isRoot = true
    /// The Mac's Program page shows it beside the list, with nothing to close.
    var showsTopBar = true

    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss
    @StateObject private var tracklist: ShowTracklistModel
    @State private var tab: ShowDetailTab
    /// Coming back from a host's profile isn't another opening.
    @State private var wasOpened = false

    /// `tracklistOf`: opens on the Tracklist of the broadcast that started then.
    init(show: Show, scheduleStore: ScheduleStore, isRoot: Bool = true, showsTopBar: Bool = true, tracklistOf broadcast: Date? = nil) {
        self.show = show
        self.scheduleStore = scheduleStore
        self.isRoot = isRoot
        self.showsTopBar = showsTopBar
        _tracklist = StateObject(wrappedValue: ShowTracklistModel(showID: show.id, broadcast: broadcast))
        var opensTracklist = broadcast != nil
        #if DEBUG && targetEnvironment(macCatalyst)
        if MacStoreSnapshot.isAutomatic { opensTracklist = true }
        #endif
        _tab = State(initialValue: opensTracklist ? .tracklist : .about)
    }

    private var info: ShowInfo { .shared }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                if showsTopBar {
                    topBar
                }
                header

                if showsTabs {
                    ShowDetailTabs(selection: Binding(get: { tab }, set: { selectTab($0) }))
                }

                switch tab {
                case .about: about
                case .tracklist: ShowTracklistView(show: show, model: tracklist)
                }
            }
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.top, 20)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            guard !wasOpened else { return }
            wasOpened = true
            Analytics.shared.track(.showOpened(showID: show.id))
            if tab == .tracklist { Analytics.shared.track(.tracklistOpened(showID: show.id, source: "home")) }
        }
        .task { await tracklist.loadBroadcasts() }
    }

    /// The tabs come once there is a tracklist to show.
    private var showsTabs: Bool { tab == .tracklist || !tracklist.episodes.isEmpty }

    private func selectTab(_ selected: ShowDetailTab) {
        guard selected != tab else { return }
        tab = selected
        if selected == .tracklist { Analytics.shared.track(.tracklistOpened(showID: show.id, source: "tab")) }
    }

    @ViewBuilder
    private var about: some View {
        if let about = info.about(for: show) {
            Text(about)
                .font(Theme.Typography.Copy.reading)
                .foregroundStyle(Theme.textPrimary.opacity(0.92))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }

        schedule

        let hosts = info.hosts(for: show)
        if !hosts.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                SectionTitle(text: L10n.showHostsTitle)
                    .padding(.bottom, Theme.Spacing.xs)
                ForEach(hosts) { host in
                    ListDivider()
                    NavigationLink {
                        HostProfileView(host: host, scheduleStore: scheduleStore)
                    } label: {
                        HostRow(host: host)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(L10n.hostOpenHint)
                }
                ListDivider()
            }
        }
    }

    @ViewBuilder
    private var topBar: some View {
        if isRoot {
            HStack {
                Spacer(minLength: 0)
                HeaderIconButton(systemName: "xmark") { dismiss() }
                    .accessibilityLabel(L10n.close)
            }
        } else {
            HeaderIconButton(systemName: "chevron.left") { dismiss() }
                .accessibilityLabel(L10n.close)
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.md) {
            ShowArtworkView(show: show, size: 112, cornerRadius: Theme.Radius.toast)

            VStack(alignment: .leading, spacing: 6) {
                Text(show.displayTitle)
                    .font(Theme.Typography.Heading.page)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let hostName = show.hostName {
                    Text(hostName)
                        .font(Theme.Typography.Copy.row)
                        .foregroundStyle(Theme.mutedText)
                }
                HStack(spacing: Theme.Spacing.xs) {
                    status
                    Spacer(minLength: 0)
                    ReminderBellButton(show: show, glyphSize: 18)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var status: some View {
        if scheduleStore.currentShow()?.id == show.id {
            HStack(spacing: 6) {
                Circle().fill(Theme.liveRed).frame(width: 8, height: 8)
                Text(L10n.showOnAirNow)
                    .font(Theme.Typography.Copy.labelStrong)
                    .foregroundStyle(Theme.liveText)
            }
        } else if let next = ShowSlots.nextAiring(for: show.id, in: scheduleStore.days) {
            Text(L10n.showNextAiring(next))
                .font(Theme.Typography.Copy.labelBold)
                .foregroundStyle(Theme.subtleText)
        }
    }

    /// Only when the slot is the same on all its days.
    private func airing(of slot: ShowSlots.Slot) -> Airing? {
        let airings = slot.weekdays.map { Reruns.shared.airing(showID: show.id, slot: .init(weekday: $0, start: slot.start)) }
        return airings.allSatisfy { $0 == airings.first } ? airings.first ?? nil : nil
    }

    @ViewBuilder
    private var schedule: some View {
        let slots = ShowSlots.slots(for: show.id, in: scheduleStore.days)
        if !slots.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle(text: L10n.showWhenTitle)
                if slots.count > 4 {
                    Text(L10n.showEveryDay)
                        .font(Theme.Typography.Copy.body)
                        .foregroundStyle(Theme.mutedText)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(slots.enumerated()), id: \.offset) { index, slot in
                            HStack {
                                Text(ShowSlots.daysLabel(slot.weekdays))
                                    .font(Theme.Typography.Copy.row)
                                    .foregroundStyle(Theme.textPrimary)
                                if let airing = airing(of: slot) { AiringTag(airing: airing) }
                                Spacer(minLength: Theme.Spacing.sm)
                                Text(ShowSlots.timeLabel(slot))
                                    .font(Theme.Typography.Copy.row)
                                    .monospacedDigit()
                                    .foregroundStyle(Theme.mutedText)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .accessibilityElement(children: .combine)
                            if index < slots.count - 1 {
                                Divider().overlay(Theme.statsCardRaised)
                            }
                        }
                    }
                    .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: Theme.Radius.toast, style: .continuous))
                }
            }
        }
    }
}

/// A host's profile (1.5): photo, name, what they do, a few lines about
/// them, their links, and their shows (each opens the show's page).
struct HostProfileView: View {
    let host: ShowInfo.Host
    @ObservedObject var scheduleStore: ScheduleStore

    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                HeaderIconButton(systemName: "chevron.left") { dismiss() }
                    .accessibilityLabel(L10n.close)

                HStack(spacing: Theme.Spacing.md) {
                    HostAvatar(host: host, size: 96)
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(host.name)
                            .font(Theme.Typography.Heading.page)
                            .foregroundStyle(Theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(host.role.text)
                            .font(Theme.Typography.Copy.row)
                            .foregroundStyle(Theme.mutedText)
                    }
                }

                if let bio = host.bio?.text {
                    Text(bio)
                        .font(Theme.Typography.Copy.reading)
                        .foregroundStyle(Theme.textPrimary.opacity(0.92))
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !host.links.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(text: L10n.hostLinksTitle)
                        HStack(spacing: Theme.Spacing.sm) {
                            ForEach(host.links) { link in
                                Button {
                                    Analytics.shared.track(.linkOpened(target: "host_\(link.kind)"))
                                    openURL(link.url)
                                } label: {
                                    HStack(spacing: 6) {
                                        Text(link.title)
                                        Image(systemName: "arrow.up.right")
                                            .font(.system(size: 11, weight: .bold))
                                    }
                                    .font(Theme.Typography.Copy.link)
                                    .foregroundStyle(Theme.textPrimary)
                                    .padding(.horizontal, 14)
                                    .frame(height: 38)
                                    .background(Theme.statsCardRaised, in: Capsule())
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(.isLink)
                            }
                        }
                    }
                }

                let shows = ShowInfo.shared.shows(of: host, in: scheduleStore.days)
                if !shows.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        SectionTitle(text: L10n.hostShowsTitle)
                            .padding(.bottom, Theme.Spacing.xs)
                        ForEach(shows) { show in
                            ListDivider()
                            NavigationLink {
                                ShowDetailView(show: show, scheduleStore: scheduleStore, isRoot: false)
                            } label: {
                                HStack(spacing: Theme.Spacing.md) {
                                    ShowArtworkView(show: show, size: 56, cornerRadius: Theme.Radius.tile)
                                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                                        Text(show.displayTitle)
                                            .font(Theme.Typography.Heading.item)
                                            .foregroundStyle(Theme.textPrimary)
                                        Text(slotsSummary(show))
                                            .font(Theme.Typography.Copy.text)
                                            .foregroundStyle(Theme.subtleText)
                                            .lineLimit(2)
                                    }
                                    Spacer(minLength: Theme.Spacing.sm)
                                    ListRowChevron()
                                }
                                .padding(.vertical, 14)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(L10n.showOpenHint)
                        }
                        ListDivider()
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.top, 20)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { Analytics.shared.track(.hostOpened(hostID: host.id)) }
    }

    /// "Po–Pá 7:00–9:00 · So 8:00–9:00"
    private func slotsSummary(_ show: Show) -> String {
        let slots = ShowSlots.slots(for: show.id, in: scheduleStore.days)
        if slots.count > 4 { return L10n.showEveryDay }
        return slots.map { "\(ShowSlots.daysLabel($0.weekdays)) \(ShowSlots.timeLabel($0))" }.joined(separator: " · ")
    }
}

/// A host in a show's "Kdo ho dělá": photo, name, role.
struct HostRow: View {
    let host: ShowInfo.Host

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            HostAvatar(host: host, size: 52)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(host.name)
                    .font(Theme.Typography.Heading.item)
                    .foregroundStyle(Theme.textPrimary)
                Text(host.role.text)
                    .font(Theme.Typography.Copy.text)
                    .foregroundStyle(Theme.subtleText)
            }
            Spacer(minLength: Theme.Spacing.sm)
            ListRowChevron()
        }
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}

/// The host's photo in a circle, or their initials where there's none.
struct HostAvatar: View {
    let host: ShowInfo.Host
    let size: CGFloat

    var body: some View {
        Group {
            if let name = host.imageName, UIImage(named: name) != nil {
                ArtworkImage(source: .asset(name)) { Color.clear }
            } else {
                Text(host.initials)
                    .font(Theme.Typography.Manrope.extraBold(size: size * 0.34))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.liveRed.opacity(0.35))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// A section's title on the show and host pages.
private struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Theme.Typography.Heading.section)
            .foregroundStyle(Theme.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }
}
