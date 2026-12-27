import SwiftUI

/// The Mac's home page, Živě (Figma "Mac app · návrh 3", 12630:71): the
/// show on air as an open hero (no box, no buttons: the player bar plays),
/// the rest of today as cards, and the listener's week. The phone's
/// contest card and analytics question come along when they apply.
struct MacLiveView: View {
    @ObservedObject var nowPlaying: NowPlayingViewModel
    @ObservedObject var scheduleStore: ScheduleStore
    let openPage: (MacPage) -> Void
    let openShow: (Show) -> Void

    @EnvironmentObject private var stats: ListeningStatsStore
    @ObservedObject private var loc = LocalizationManager.shared
    @ObservedObject private var analytics = Analytics.shared
    @ObservedObject private var contests = ContestService.shared
    @AppStorage(StatsConfig.enabledKey) private var statsEnabled = true
    @State private var openContest: ContestService.Contest?
    @State private var contestToDismiss: ContestService.Contest?
    /// Živě's card about the phone apps was closed or opened: not again.
    @AppStorage("promo.phoneCardDone") private var phoneCardDone = false
    @State private var showsPhoneApps = false

    /// Store screenshots leave the card out.
    private var isStoreDemo: Bool {
        #if DEBUG
        StoreDemo.isOn
        #else
        false
        #endif
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 44) {
                hero

                if let contest = contests.infoboxContest {
                    ContestInfobox(
                        contest: contest,
                        onOpen: {
                            Analytics.shared.track(.contestInfoboxTapped(contestID: contest.id))
                            openContest = contest
                        },
                        onClose: { contestToDismiss = contest }
                    )
                    .frame(maxWidth: 720, alignment: .leading)
                    .onAppear { contests.infoboxShown(contest) }
                }

                upNext

                if statsEnabled {
                    yourWeek
                }

                // 1.6: the phone apps, once.
                if !phoneCardDone, !isStoreDemo {
                    PhoneAppsCard(
                        onOpen: {
                            Analytics.shared.track(.crossAppPromo(action: "opened", target: "phone", placement: "live_card"))
                            phoneCardDone = true
                            showsPhoneApps = true
                        },
                        onClose: {
                            Analytics.shared.track(.crossAppPromo(action: "dismissed", target: "phone", placement: "live_card"))
                            withAnimation(Motion.cardResize) { phoneCardDone = true }
                        }
                    )
                    .frame(maxWidth: 720, alignment: .leading)
                    .onAppear {
                        Analytics.shared.track(.crossAppPromo(action: "shown", target: "phone", placement: "live_card"))
                    }
                }

                if analytics.shouldAskForConsent {
                    AnalyticsConsentCard { granted in
                        withAnimation(Motion.cardResize) {
                            analytics.setConsent(granted)
                        }
                    }
                    .frame(maxWidth: 720, alignment: .leading)
                }
            }
            .padding(.top, 64)
            .padding(.bottom, Theme.Spacing.xxl)
            // At least the window's height, so the week's chart grows into
            // what would be empty space under it.
            .frame(minHeight: pageHeight, alignment: .top)
            .macPageColumn()
            // The phone's header clouds (1.7), across the whole page behind
            // the show on air, drifting and pulsing while the radio plays.
            .background(alignment: .top) {
                if nowPlaying.currentShow != nil {
                    HeaderClouds(isPlaying: nowPlaying.playbackState == .playing)
                }
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: {
            pageWidth = $0.width
            pageHeight = $0.height
        }
        // No darker band under the window's top edge: the page is one plane.
        .macHidesTopScrollEdge()
        .background(Theme.background)
        .task { await contests.refresh() }
        .task { await stats.refreshAll() }
        .followsLiveListeners()
        .sheet(isPresented: $showsPhoneApps) {
            PhoneAppsSheet()
        }
        .sheet(item: $openContest) { contest in
            ContestSheetView(snapshot: contest)
                .onAppear { Analytics.shared.screen(.contest) }
                .presentationBackground(Theme.background)
                .macLargeSheet()
        }
        .confirmationDialog(
            L10n.contestDismissTitle,
            isPresented: Binding(get: { contestToDismiss != nil }, set: { if !$0 { contestToDismiss = nil } }),
            titleVisibility: .visible,
            presenting: contestToDismiss
        ) { contest in
            Button(L10n.contestDismissConfirm, role: .destructive) { contests.dismiss(contest) }
            Button(L10n.contestKeep, role: .cancel) {}
        } message: { contest in
            Text(L10n.contestDismissBody(contest.title))
        }
    }

    // MARK: Hero

    /// The page's width. Beside the wide chat the page is often narrow:
    /// then the stage's picture is smaller.
    @State private var pageWidth: CGFloat = 1000
    @State private var pageHeight: CGFloat = 0
    private var isCompact: Bool { pageWidth < 900 }

    /// The show on air as a stage: its own picture, blurred, as the light
    /// behind it; the picture, the name, the host, a line about it. Play
    /// and the show's progress are in the player bar only.
    @ViewBuilder
    private var hero: some View {
        if let show = nowPlaying.currentShow {
            let style = CardSideEqualizer.Style.mac
            HStack(alignment: .center, spacing: isCompact ? 8 : 16) {
                // As on the phone: the picture with the equalizer either side.
                Button { openShow(show) } label: {
                    MacShowImage(show: show, cornerRadius: Theme.Radius.option)
                        .frame(width: style.coverWidth, height: style.coverWidth)
                }
                .buttonStyle(MacHoverStyle())
                .frame(width: style.size.width, height: style.size.height)
                .background {
                    CardSideEqualizer(isActive: nowPlaying.playbackState == .playing, style: style)
                }
                // The outer bars hang into the page's margin, the picture
                // stays in line with the rest of the page.
                .padding(.leading, -style.sideWidth)

                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: Theme.Spacing.sm) {
                        MacLivePill(text: L10n.macOnAirNow)
                        // Admins only: how many listen now (1.8).
                        LiveListenersChip(onOpen: { openPage(.stats) }, matchesLivePill: true)
                    }
                    .padding(.bottom, 14)

                    Button { openShow(show) } label: {
                        Text(show.localizedName)
                            .font(Theme.Typography.Heading.display)
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .buttonStyle(.plain)

                    if let host = show.hostName {
                        Text("\(L10n.hostedByKicker) \(host)")
                            .font(Theme.Typography.Copy.body)
                            .foregroundStyle(Theme.textPrimary.opacity(0.75))
                            .padding(.top, 6)
                    }

                    if let airing = nowPlaying.currentAiring {
                        OnAirAiringLine(airing: airing, rerunOf: nowPlaying.rerunOf)
                            .padding(.top, 10)
                    }

                    if let about = ShowInfo.shared.about(for: show) ?? show.localizedSummary {
                        Text(about)
                            .font(Theme.Typography.Copy.textSmall)
                            .foregroundStyle(Theme.textPrimary.opacity(0.6))
                            .lineSpacing(2)
                            .lineLimit(2)
                            .frame(maxWidth: 520, alignment: .leading)
                            .padding(.top, 10)
                    }

                    // As in the phone's header: the song, the ones before it.
                    if let line = nowPlaying.songLine {
                        SongHistoryLine(
                            line: line,
                            showStart: nowPlaying.currentShowStart,
                            shows: scheduleStore.days.flatMap(\.shows),
                            showID: show.id,
                            layout: .compact
                        )
                        .frame(maxWidth: 520, alignment: .leading)
                        .padding(.top, Theme.Spacing.md)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // No box: the show stands on the page, the phone's clouds
            // drifting behind it (see `body`).
        } else {
            MacPageTitle(title: "Slow Down Rádijo")
        }
    }

    // MARK: Dál dnes

    private var laterToday: [Show] {
        let calendar = ScheduleStore.stationCalendar
        let now = AppClock.now
        guard let day = scheduleStore.day(for: calendar.component(.weekday, from: now)) else { return [] }
        let minute = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        return day.shows.filter { show in
            #if DEBUG
            // Stays out of the store (the station's call).
            if isStoreDemo, show.id == "show-podle-majkla" { return false }
            #endif
            let parts = show.start.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { return false }
            return parts[0] * 60 + parts[1] > minute
        }
    }

    /// "Dál dnes" as a short timeline: the next three shows side by side
    /// along one line, each with its time on a dot.
    private var upNext: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            MacSectionHeader(title: L10n.macUpNext, link: L10n.macFullSchedule) {
                openPage(.program)
            }

            let shows = Array(laterToday.prefix(3))
            if shows.isEmpty {
                Text(L10n.macNothingMoreToday)
                    .font(Theme.Typography.Copy.body)
                    .foregroundStyle(Theme.mutedText)
            } else {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(shows.enumerated()), id: \.element) { index, show in
                        timelineItem(show, isLast: index == shows.count - 1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    // Fewer than three: keep each one its third.
                    ForEach(0..<(3 - shows.count), id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                    }
                }
            }
        }
    }

    private func timelineItem(_ show: Show, isLast: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // The time on the line, its bell beside it.
            HStack(spacing: 6) {
                Text(show.start)
                    .font(Theme.Typography.Copy.labelStrong.monospacedDigit())
                    .foregroundStyle(Theme.lavender)
                    .fixedSize()
                ReminderBellButton(show: show, glyphSize: 12)
                    .frame(width: 22, height: 20)
                Rectangle()
                    .fill(isLast ? Color.clear : Theme.hairline(0.1))
                    .frame(height: 1)
                    .padding(.trailing, 12)
            }

            Button { openShow(show) } label: {
                HStack(alignment: .center, spacing: 12) {
                    MacShowImage(show: show, cornerRadius: Theme.Radius.toast)
                        .frame(width: 52, height: 52)
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(show.localizedName)
                            .font(Theme.Typography.Copy.bodyStrong)
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        if let host = show.hostName {
                            Text(host)
                                .font(Theme.Typography.Copy.caption)
                                .foregroundStyle(Theme.mutedText)
                                .lineLimit(1)
                        }
                        // Only today's shows are here.
                        if let airing = Reruns.shared.airing(of: show, weekday: ScheduleStore.stationCalendar.component(.weekday, from: AppClock.now)) {
                            AiringTag(airing: airing)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(MacHoverStyle())
            .padding(.trailing, Theme.Spacing.md)
        }
    }

    // MARK: Tvůj týden

    /// The week the way a training log shows it: the seven days' total
    /// large, how it compares with the week before, then today, the run of
    /// days and the place as three small figures; beside it the days as
    /// bars on an hour grid. The bars take the height left in the window.
    private var yourWeek: some View {
        let summary = stats.summary
        return VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            MacSectionHeader(title: L10n.macYourWeek, link: L10n.tabStats) {
                openPage(.stats)
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 56) {
                    weekNumbers(summary, spread: true)
                        .frame(width: 310, alignment: .leading)
                    weekChart(summary)
                }
                // As tall as the chart: the small figures end level with its day names.
                .frame(minHeight: 200, maxHeight: 260)
                VStack(alignment: .leading, spacing: 28) {
                    weekNumbers(summary, spread: false)
                    weekChart(summary)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .animation(Motion.smoothOut(Motion.medium), value: stats.isMeasuring)
    }

    private func weekChart(_ summary: ListeningStatsSummary) -> some View {
        MacWeekChart(bars: summary.bars, height: nil, compact: true)
            .frame(minHeight: 170, maxHeight: 260)
            .frame(maxWidth: .infinity)
    }

    /// The week's total and its comparison at the top; today, the run and
    /// the place at the bottom, level with the bars' baseline when `spread`.
    private func weekNumbers(_ summary: ListeningStatsSummary, spread: Bool) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            VStack(alignment: .leading, spacing: 6) {
                MacKicker(text: L10n.macLastSevenDaysTitle)
                DurationText(seconds: summary.weekSeconds, numberSize: 56, unitSize: 22, lineHeight: 62, hidesZeroHours: true)
                weekComparison(summary)
            }

            if spread { Spacer(minLength: 0) }

            HStack(alignment: .top, spacing: 0) {
                figure(
                    value: Text(StatsFormat.duration(seconds: summary.todaySeconds)),
                    label: L10n.today,
                    live: stats.isMeasuring
                )
                if summary.streakDays > 1 {
                    figureDivider
                    figure(
                        value: Text("\(summary.streakDays) \(L10n.slowrideDays(summary.streakDays))"),
                        label: L10n.statsStripStreak
                    )
                }
                if stats.communityUnlocked, let rank = summary.period(.week).rank {
                    figureDivider
                    figure(
                        value: Text("#\(rank)").foregroundColor(Theme.liveRed),
                        label: L10n.macThisWeekRank
                    )
                }
            }
            // Level with the day names under the bars.
            .padding(.bottom, spread ? 4 : 0)
        }
    }

    /// "↗ o 2 h 10 m víc než týden předtím", only with a week before to
    /// compare with.
    @ViewBuilder
    private func weekComparison(_ summary: ListeningStatsSummary) -> some View {
        if let previous = summary.previousWeekSeconds, previous > 0 {
            let delta = summary.weekSeconds - previous
            let isSame = abs(delta) < 5 * 60
            HStack(spacing: 6) {
                Image(systemName: isSame ? "equal" : (delta > 0 ? "arrow.up.right" : "arrow.down.right"))
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(delta > 0 && !isSame ? Theme.purpleAccent : Theme.lavender)
                Text(
                    isSame ? L10n.macWeekSame
                        : delta > 0 ? L10n.macWeekMore(StatsFormat.duration(seconds: delta))
                        : L10n.macWeekLess(StatsFormat.duration(seconds: -delta))
                )
                .font(Theme.Typography.Copy.label)
                .foregroundStyle(Theme.textPrimary.opacity(0.75))
                .lineLimit(1)
                .fixedSize()
            }
        }
    }

    private func figure(value: Text, label: String, live: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            HStack(spacing: 6) {
                value
                    .font(Theme.Typography.Heading.section.monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .fixedSize()
                if live { ListeningDot() }
            }
            Text(label)
                .font(Theme.Typography.Copy.caption)
                .foregroundStyle(Theme.lavender)
                .lineLimit(1)
                .fixedSize()
        }
    }

    private var figureDivider: some View {
        Rectangle()
            .fill(Theme.hairline(0.12))
            .frame(width: 1, height: 36)
            .padding(.horizontal, Theme.Spacing.md)
    }

}

private extension String {
    /// "Pořad končí za…" in the middle of a line: "pořad končí za…".
    var lowercasedFirst: String {
        guard let first else { return self }
        return String(first).lowercased() + dropFirst()
    }
}
