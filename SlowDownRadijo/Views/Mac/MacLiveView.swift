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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 56) {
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

                if analytics.shouldAskForConsent {
                    AnalyticsConsentCard { granted in
                        withAnimation(Motion.cardResize) {
                            analytics.setConsent(granted)
                        }
                    }
                    .frame(maxWidth: 720, alignment: .leading)
                }
            }
            .padding(.top, 56)
            .padding(.bottom, 48)
            .macPageColumn()
        }
        .background(Theme.background)
        .task { await contests.refresh() }
        .task { await stats.refreshAll() }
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

    @ViewBuilder
    private var hero: some View {
        if let show = nowPlaying.currentShow {
            HStack(alignment: .center, spacing: 40) {
                Button { openShow(show) } label: {
                    MacShowImage(show: show, cornerRadius: 18)
                        .frame(width: 260, height: 260)
                        .shadow(color: .black.opacity(0.35), radius: 24, y: 12)
                }
                .buttonStyle(MacHoverStyle())

                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        MacLivePill(text: L10n.macOnAirNow)
                        Text("\(show.start)–\(show.end) · \(L10n.showEndsIn(MacFormat.minutes(nowPlaying.showRemainingMinutes)).lowercasedFirst)")
                            .font(Theme.Typography.Manrope.semibold(size: 13, relativeTo: .subheadline))
                            .foregroundStyle(Theme.mutedText)
                    }

                    Text(show.localizedName)
                        .font(Theme.Typography.Manrope.extraBold(size: 48, relativeTo: .largeTitle))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)

                    if let host = show.hostName {
                        Text("\(L10n.hostedByKicker) \(host)")
                            .font(Theme.Typography.Manrope.bold(size: 16, relativeTo: .headline))
                            .foregroundStyle(Theme.textPrimary.opacity(0.9))
                    }

                    if let about = ShowInfo.shared.about(for: show) ?? show.localizedSummary {
                        Text(about)
                            .font(Theme.Typography.Manrope.regular(size: 15, relativeTo: .body))
                            .foregroundStyle(Theme.mutedText)
                            .lineSpacing(3)
                            .lineLimit(4)
                            .frame(maxWidth: 560, alignment: .leading)
                    }
                }
                Spacer(minLength: 0)
            }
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
            let parts = show.start.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { return false }
            return parts[0] * 60 + parts[1] > minute
        }
    }

    private var upNext: some View {
        VStack(alignment: .leading, spacing: 18) {
            MacSectionHeader(title: L10n.macUpNext, link: L10n.macFullSchedule) {
                openPage(.program)
            }

            let shows = Array(laterToday.prefix(4))
            if shows.isEmpty {
                Text(L10n.macNothingMoreToday)
                    .font(Theme.Typography.Manrope.semibold(size: 14, relativeTo: .subheadline))
                    .foregroundStyle(Theme.mutedText)
            } else {
                // As many cards as the page has room for.
                ViewThatFits(in: .horizontal) {
                    ForEach((1...shows.count).reversed(), id: \.self) { count in
                        HStack(alignment: .top, spacing: 20) {
                            ForEach(shows.prefix(count), id: \.self) { show in
                                card(show)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func card(_ show: Show) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { openShow(show) } label: {
                MacShowImage(show: show, cornerRadius: 12)
                    .frame(width: 180, height: 150)
            }
            .buttonStyle(MacHoverStyle())

            HStack(spacing: 6) {
                Text(show.start)
                    .font(Theme.Typography.Manrope.extraBold(size: 12, relativeTo: .caption).monospacedDigit())
                    .foregroundStyle(Theme.liveRed)
                Spacer(minLength: 0)
                ReminderBellButton(show: show, glyphSize: 14)
            }

            Button { openShow(show) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(show.localizedName)
                        .font(Theme.Typography.Manrope.extraBold(size: 14, relativeTo: .headline))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if let host = show.hostName {
                        Text(host)
                            .font(Theme.Typography.Manrope.semibold(size: 12, relativeTo: .caption))
                            .foregroundStyle(Theme.lavender)
                            .lineLimit(1)
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .frame(width: 180, alignment: .leading)
    }

    // MARK: Tvůj týden

    private var yourWeek: some View {
        let summary = stats.summary
        return VStack(alignment: .leading, spacing: 22) {
            MacSectionHeader(title: L10n.macYourWeek, link: L10n.tabStats) {
                openPage(.stats)
            }

            HStack(alignment: .bottom, spacing: 64) {
                VStack(alignment: .leading, spacing: 22) {
                    metric(label: L10n.today, seconds: summary.todaySeconds, isLive: stats.isMeasuring)
                    metric(label: L10n.macLastSevenDays, seconds: summary.weekSeconds)
                    if stats.communityUnlocked, let rank = summary.period(.week).rank {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("#\(rank)")
                                .font(Theme.Typography.Manrope.extraBold(size: 28, relativeTo: .title))
                                .foregroundStyle(Theme.textPrimary)
                            Text(L10n.macAmongListeners)
                                .font(Theme.Typography.Manrope.semibold(size: 12, relativeTo: .caption))
                                .foregroundStyle(Theme.lavender)
                        }
                    }
                }
                .frame(width: 200, alignment: .leading)

                MacWeekChart(bars: summary.bars, height: 170)
                    .frame(maxWidth: 640)
            }
        }
    }

    private func metric(label: String, seconds: Int, isLive: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            DurationText(seconds: seconds, numberSize: 28, unitSize: 16, lineHeight: 34)
            HStack(spacing: 6) {
                Text(label)
                    .font(Theme.Typography.Manrope.semibold(size: 12, relativeTo: .caption))
                    .foregroundStyle(Theme.lavender)
                if isLive {
                    ListeningDot()
                }
            }
        }
    }
}

private extension String {
    /// "Pořad končí za…" in the middle of a line: "pořad končí za…".
    var lowercasedFirst: String {
        guard let first else { return self }
        return String(first).lowercased() + dropFirst()
    }
}
