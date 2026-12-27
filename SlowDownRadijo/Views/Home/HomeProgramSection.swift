import SwiftUI

/// Compact schedule embedded directly on the home screen, below the
/// now-playing card — Figma's "Zapauzovano" frame (node 12294:618..723).
/// Replaces both the earlier "Co hraje dál" list and the standalone
/// Program tab (now hidden behind `FeatureFlags.standaloneProgramTab`,
/// see `RootTabView`) now that full day-by-day browsing lives here.
struct HomeProgramSection: View {
    @ObservedObject var scheduleStore: ScheduleStore
    @ObservedObject private var loc = LocalizationManager.shared
    /// The show airing right now, if any — splits *today's* list into
    /// "already happened" (tucked under "Co dnes hrálo") and "still to
    /// come" (always shown). A day other than today has no "now" to split
    /// on, so it just lists the whole day.
    let currentShow: Show?

    @State private var selectedWeekday: Int
    /// The selected day's pill slides between days (library P16 — tabs with
    /// a sliding active indicator).
    @Namespace private var dayPill
    @State private var isShowingPastShows = false
    /// Songs recognised in today's broadcasts (1.8).
    @StateObject private var tracklists = TodayTracklists()
    @Environment(\.scenePhase) private var scenePhase
    /// Tapping a show opens its page (1.5); with a date, on the tracklist
    /// of the broadcast that started then (1.8).
    var onOpen: (Show, Date?) -> Void = { _, _ in }

    init(scheduleStore: ScheduleStore, currentShow: Show?, onOpen: @escaping (Show, Date?) -> Void = { _, _ in }) {
        self.scheduleStore = scheduleStore
        self.currentShow = currentShow
        self.onOpen = onOpen
        _selectedWeekday = State(initialValue: ScheduleStore.stationCalendar.component(.weekday, from: AppClock.now))
    }

    /// Computed fresh on every access, not cached as a `static let` — the
    /// app can stay open across midnight, and a cached value would freeze
    /// "today" at whatever day the process happened to launch on.
    private var todayWeekday: Int {
        ScheduleStore.stationCalendar.component(.weekday, from: AppClock.now)
    }

    /// The next 7 calendar days starting today (not a fixed Monday-first
    /// week) paired with their `Calendar.weekday` — lets the day picker
    /// show real day-of-month numbers while still keying into
    /// `schedule.json`'s weekday-indexed data.
    private var rollingWeek: [(date: Date, weekday: Int)] {
        let calendar = ScheduleStore.stationCalendar
        let today = calendar.startOfDay(for: AppClock.now)
        return (0..<7).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            return (date, calendar.component(.weekday, from: date))
        }
    }

    private var isSelectedDayToday: Bool {
        selectedWeekday == todayWeekday
    }

    private var selectedDayShows: [Show] {
        scheduleStore.day(for: selectedWeekday)?.shows ?? []
    }

    /// `currentShow`'s position within `selectedDayShows` — `nil` on any
    /// day but today (no split applies there).
    private var currentShowIndex: Int? {
        guard isSelectedDayToday, let currentShow else { return nil }
        return selectedDayShows.firstIndex { $0.id == currentShow.id && $0.start == currentShow.start }
    }

    private var pastShows: [Show] {
        guard let index = currentShowIndex else { return [] }
        return Array(selectedDayShows[..<index])
    }

    /// Everything after `currentShow` — not `currentShow` itself, which
    /// already has its own card above this section (the hero + progress
    /// bar), so repeating it here would be redundant.
    private var upcomingShows: [Show] {
        guard let index = currentShowIndex else { return selectedDayShows }
        return Array(selectedDayShows[(index + 1)...])
    }

    /// The songs of one of today's earlier shows.
    private func tracks(of show: Show) -> [RecognizedTrack] {
        tracklists.tracks(showID: show.id, startsAt: scheduleStore.startDate(for: show))
    }

    /// Covers for the closed row: from the shows that were on last.
    private var latestCovers: [URL] {
        var covers: [URL] = []
        for show in pastShows.reversed() where covers.count < 3 {
            covers += Tracklist.covers(tracks(of: show)).filter { !covers.contains($0) }
        }
        return Array(covers.prefix(3))
    }

    var body: some View {
        // Figma's "Program — kompaktní seznam" wrapper has *no* gap of its
        // own — only its first child ("Záhlaví programu": heading + day
        // picker + divider) uses the 24pt internal gap. The disclosure and
        // each schedule row carry their own vertical padding instead, so
        // stacking them with an outer `spacing: 24` would double up on
        // that and push everything too far apart.
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                // The home page's type scale: see `StatsHomeBlock`.
                Text(L10n.homeProgramHeading)
                    .font(Theme.Typography.Heading.section)
                    .foregroundStyle(Theme.textPrimary)

                dayPicker

                ListDivider()
            }
            .movesWithScroll()

            if !pastShows.isEmpty {
                VStack(spacing: 0) {
                    playedTodayRow
                    ListDivider()
                }
                .movesWithScroll()

                if isShowingPastShows {
                    rows(pastShows, arePast: true)
                    if !upcomingShows.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            ListDivider()
                            Text(L10n.tracklistStillToday)
                                .font(Theme.Typography.Copy.labelBold)
                                .foregroundStyle(Theme.subtleText)
                                .padding(.vertical, 14)
                                .accessibilityAddTraits(.isHeader)
                            ListDivider()
                        }
                        .movesWithScroll()
                    }
                }
            }

            // Today, the show on air may simply be the day's last one: then
            // nothing is left to list, but there's no "no programme" to say.
            if upcomingShows.isEmpty && currentShowIndex == nil {
                Text(L10n.noProgramForDay)
                    .font(Theme.Typography.Copy.textSmall)
                    .foregroundStyle(Theme.lavender)
                    .padding(.vertical, Theme.Spacing.md)
            } else {
                rows(upcomingShows, arePast: false)
            }
        }
        // Again when the show changes: the one that ended joins the list.
        .task(id: "\(currentShow?.id ?? "")\(currentShow?.start ?? "")\(scenePhase == .active)\(isShowingPastShows)") {
            if scenePhase == .active { await tracklists.refresh() }
        }
    }

    private func rows(_ shows: [Show], arePast: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(shows.enumerated()), id: \.offset) { index, show in
                // Each row with its divider, so they move as one.
                VStack(spacing: 0) {
                    compactRow(for: show, isPast: arePast)
                    if index < shows.count - 1 {
                        ListDivider()
                    }
                }
                .movesWithScroll()
            }
        }
    }

    private var dayPicker: some View {
        HStack(spacing: 2) {
            ForEach(rollingWeek, id: \.weekday) { entry in
                dayChip(date: entry.date, weekday: entry.weekday)
            }
        }
    }

    private func dayChip(date: Date, weekday: Int) -> some View {
        let isSelected = weekday == selectedWeekday
        let isToday = weekday == todayWeekday
        return Button {
            withAnimation(Motion.tabsSliding) {
                selectedWeekday = weekday
                isShowingPastShows = false
            }
        } label: {
            VStack(spacing: 2) {
                // Unselected: `#a699b8` Regular label, `#807894` Light number.
                Text(isToday ? L10n.today : L10n.shortDayName(weekday: weekday))
                    .font(
                        isSelected
                            ? Theme.Typography.Copy.captionStrong
                            : Theme.Typography.Copy.caption
                    )
                    .foregroundStyle(isSelected ? .white : Theme.subtleText)
                Text("\(ScheduleStore.stationCalendar.component(.day, from: date))")
                    .font(
                        isSelected
                            ? Theme.Typography.Numeral.dayStrong
                            : Theme.Typography.Numeral.day
                    )
                    .foregroundStyle(isSelected ? .white : Theme.dayUnselected)
                    .manropeLineHeight(28, fontSize: 22)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
                        .fill(Theme.selectedFillSubtle)
                        .matchedGeometryEffect(id: "dayPill", in: dayPill)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("day.\(weekday)")
    }

    /// "Co dnes hrálo · 3 pořady" with the last songs' covers: opens the
    /// shows that were already on today.
    private var playedTodayRow: some View {
        Button {
            // Library P21 — accordion: 250ms smooth-out for panel and chevron.
            withAnimation(Motion.accordion) {
                isShowingPastShows.toggle()
            }
        } label: {
            HStack(spacing: Theme.Spacing.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.tracklistTodayTitle)
                        .font(Theme.Typography.Copy.button)
                        .foregroundStyle(Theme.textPrimary)
                    Text(L10n.showsCount(Tracklist.showsCount(pastShows)))
                        .font(Theme.Typography.Copy.textSmall)
                        .foregroundStyle(Theme.subtleText)
                }
                Spacer(minLength: Theme.Spacing.sm)
                if !isShowingPastShows, !latestCovers.isEmpty {
                    TracklistCovers(urls: latestCovers)
                        .transition(.opacity)
                }
                Image(systemName: "chevron.down")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .rotationEffect(.degrees(isShowingPastShows ? 180 : 0))
            }
            .frame(minHeight: 32)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.playedToday")
    }

    /// A show in the list (Figma "Položka programu"): the start time with
    /// the reminder bell right after it (Figma component "Zvonek
    /// připomínky" — the reminder is for that time), the title and the
    /// host, and 14pt to
    /// their right the show's square photo, flush with the row's right edge
    /// — the home cover's look at list size (80pt, 8pt corners, the cover's
    /// 96 / 10 in proportion). The photo runs from the top of the time to
    /// about the bottom of the host line, so its edges line up with the
    /// text beside it. The description runs edge to edge underneath, 12pt
    /// below the photo.
    ///
    /// A show that was already on has no bell, and in place of the
    /// description who played in it (1.8), once enough was recognised.
    private func compactRow(for show: Show, isPast: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    HStack(alignment: .center, spacing: 0) {
                        Text(show.start)
                            .font(Theme.Typography.Numeral.day)
                            .foregroundStyle(Theme.textPrimary)
                            .manropeLineHeight(28, fontSize: 22)
                        // The glyph 10pt after the time (its 44pt tap area
                        // reaches back over the gap), no taller than the
                        // time it sits beside.
                        if !isPast {
                            ReminderBellButton(show: show, glyphSize: 17)
                                .padding(.leading, -3)
                                .frame(height: 28)
                        }
                    }

                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(show.displayTitle)
                            .font(Theme.Typography.Heading.item)
                            .foregroundStyle(Theme.textPrimary)
                            .manropeLineHeight(22, fontSize: 17)

                        let airing = Reruns.shared.airing(of: show, weekday: selectedWeekday)
                        if show.hostName != nil || airing != nil {
                            HStack(spacing: 7) {
                                if let airing { AiringTag(airing: airing) }
                                if let hostName = show.hostName {
                                    Text(hostName)
                                        .font(Theme.Typography.Copy.label)
                                        .foregroundStyle(Theme.textPrimary)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .opensShow { onOpen(show, nil) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                ShowArtworkView(show: show, size: Self.thumbnailSize, cornerRadius: Theme.Radius.tile)
                    .opensShow { onOpen(show, nil) }
            }

            if isPast, let artists = Tracklist.leadArtists(tracks(of: show)) {
                HStack(alignment: .top, spacing: 10) {
                    let covers = Tracklist.covers(tracks(of: show))
                    if !covers.isEmpty {
                        TracklistCovers(urls: covers)
                    }
                    playedLine(artists)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { onOpen(show, scheduleStore.startDate(for: show)) }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(L10n.tracklistOpenHint)
                .accessibilityIdentifier("home.played.\(show.id)")
            } else if let summary = show.localizedSummary {
                Text(summary)
                    .font(Theme.Typography.Copy.body)
                    .foregroundStyle(Theme.mutedText)
                    .manropeLineHeight(20, fontSize: 14)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .opensShow { onOpen(show, nil) }
            }
        }
        .padding(.vertical, Theme.Spacing.md)
    }

    /// "Hráli Donald Byrd, Prodigy, Redman a další".
    private func playedLine(_ artists: [String]) -> some View {
        var line = AttributedString(L10n.tracklistArtistsLead + " ")
        var names = AttributedString(artists.joined(separator: ", "))
        names.foregroundColor = Theme.textPrimary
        names.font = Theme.Typography.Copy.link
        line += names
        line += AttributedString(" " + L10n.tracklistArtistsMore)
        return Text(line)
            .font(Theme.Typography.Copy.body)
            .foregroundStyle(Theme.mutedText)
            .manropeLineHeight(20, fontSize: 14)
            .lineLimit(2)
    }

    private static let thumbnailSize: CGFloat = 80

}

private extension View {
    /// 1.5: the title, photo and description open the show's page; the bell
    /// beside the time keeps its own tap.
    func opensShow(_ action: @escaping () -> Void) -> some View {
        contentShape(Rectangle())
            .onTapGesture(perform: action)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(L10n.showOpenHint)
    }
}
