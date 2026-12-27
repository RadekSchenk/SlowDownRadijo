import SwiftUI

/// "O pořadu | Tracklist" on the show's page (1.8).
enum ShowDetailTab: Hashable {
    case about, tracklist
}

struct ShowDetailTabs: View {
    @Binding var selection: ShowDetailTab
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            tab(.about, L10n.showTabAbout)
            tab(.tracklist, L10n.showTabTracklist)
        }
        .padding(Theme.Spacing.xs)
        .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: Theme.Radius.toast, style: .continuous))
    }

    private func tab(_ tab: ShowDetailTab, _ title: String) -> some View {
        let isSelected = selection == tab
        return Button {
            withAnimation(Motion.tabsSliding) { selection = tab }
        } label: {
            Text(title)
                .font(isSelected ? Theme.Typography.Copy.bodyStrong
                                 : Theme.Typography.Copy.body)
                .foregroundStyle(isSelected ? Theme.textPrimary : Theme.subtleText)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
                            .fill(Theme.divider)
                            .matchedGeometryEffect(id: "tab", in: pill)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(tab == .about ? "show.tab.about" : "show.tab.tracklist")
    }
}

/// The show's days with songs, and the chosen day's broadcasts under them:
/// one is listed right away, several (The Best of Slow Down) fold.
struct ShowTracklistView: View {
    let show: Show
    @ObservedObject var model: ShowTracklistModel

    @ObservedObject private var loc = LocalizationManager.shared
    /// The radio keeps the app running in the background; the list needn't.
    @Environment(\.scenePhase) private var scenePhase
    @State private var isChoosing = false
    @State private var attempt = 0

    private struct Following: Hashable {
        let day: Date?
        let attempt: Int
        let isActive: Bool
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if model.day != nil {
                TracklistDayPicker(model: model) { isChoosing = true }
                    .padding(.bottom, 20)
                header
                    .padding(.bottom, 14)
            }
            content
        }
        .task(id: Following(day: model.day, attempt: attempt, isActive: scenePhase != .background)) {
            if scenePhase != .background { await model.follow() }
        }
        .sheet(isPresented: $isChoosing) {
            TracklistCalendarSheet(model: model)
        }
    }

    /// The day; for its only broadcast also when it was, how many songs and when it repeats.
    @ViewBuilder
    private var header: some View {
        let episodes = model.dayEpisodes
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            if let only = episodes.first, episodes.count == 1 {
                let isLive = only.broadcast.isLive(at: AppClock.now)
                // Beside the day, or under it when the text is large.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { title(isLive ? L10n.tracklistNow : L10n.tracklistDay(only.id)); tag(only) }
                    VStack(alignment: .leading, spacing: 6) { title(isLive ? L10n.tracklistNow : L10n.tracklistDay(only.id)); tag(only) }
                }
                detail(isLive
                    ? L10n.tracklistLiveSummary(since: TracklistTime.text(only.id), songs: songs(only))
                    : "\(TracklistTime.range(only.broadcast)) · \(L10n.songsCount(songs(only)))")
                if let original = only.rerunOf {
                    detail("\(L10n.airingRerun) \(L10n.airingRerunFrom(original))")
                }
                if !only.reruns.isEmpty {
                    detail(L10n.tracklistReruns(only.reruns.map { L10n.airingTime($0, from: only.id) }.joined(separator: ", ")))
                }
            } else if let day = model.day {
                title(L10n.tracklistDay(day))
                detail(L10n.songsCount(episodes.map(songs).reduce(0, +)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("tracklist.header")
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .font(Theme.Typography.Heading.item)
            .foregroundStyle(Theme.textPrimary)
    }

    private func detail(_ text: String) -> some View {
        Text(text)
            .font(Theme.Typography.Copy.label)
            .foregroundStyle(Theme.subtleText)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func tag(_ episode: TracklistEpisode) -> some View {
        if let airing = episode.airing { AiringTag(airing: airing) }
    }

    /// The songs on screen, once they're here: while on air the list is
    /// newer than the broadcast's own count.
    private func songs(_ episode: TracklistEpisode) -> Int {
        model.tracks == nil ? episode.broadcast.songs : model.tracks(of: episode).count
    }

    @ViewBuilder
    private var content: some View {
        if model.tracks != nil {
            let episodes = model.dayEpisodes
            if episodes.count == 1, let only = episodes.first {
                if model.tracks(of: only).isEmpty {
                    message(L10n.tracklistEmpty)
                } else {
                    list(only)
                    note
                }
            } else {
                ForEach(episodes) { block($0) }
                note
            }
        } else if model.failed {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                message(L10n.tracklistFailed)
                SecondaryActionButton(title: L10n.statsRetry) { attempt += 1 }
            }
        } else {
            ProgressView()
                .tint(Theme.mutedText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Spacing.xl)
        }
    }

    /// One of the day's broadcasts: closed its time, count and covers, open its songs.
    private func block(_ episode: TracklistEpisode) -> some View {
        let isOpen = model.open == episode.id
        let isLive = episode.broadcast.isLive(at: AppClock.now)
        return VStack(alignment: .leading, spacing: 0) {
            ListDivider()
            Button {
                withAnimation(Motion.accordion) { model.toggle(episode) }
            } label: {
                HStack(spacing: Theme.Spacing.sm) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: Theme.Spacing.sm) {
                            Text(isLive ? L10n.tracklistNow : TracklistTime.range(episode.broadcast))
                                .font(Theme.Typography.Copy.button.monospacedDigit())
                                .foregroundStyle(Theme.textPrimary)
                            tag(episode)
                        }
                        Text(isLive
                             ? L10n.tracklistLiveSummary(since: TracklistTime.text(episode.id), songs: songs(episode))
                             : L10n.songsCount(songs(episode)))
                            .font(Theme.Typography.Copy.textSmall)
                            .foregroundStyle(Theme.subtleText)
                    }
                    Spacer(minLength: Theme.Spacing.sm)
                    if !isOpen {
                        TracklistCovers(urls: Tracklist.covers(model.tracks(of: episode)))
                            .transition(.opacity)
                    }
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .frame(minHeight: 36)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityValue(isOpen ? L10n.tracklistBlockOpen : L10n.tracklistBlockClosed)
            .accessibilityIdentifier("tracklist.block")
            if isOpen { list(episode) }
        }
    }

    private func list(_ episode: TracklistEpisode) -> some View {
        let tracks = model.tracks(of: episode)
        let isLive = episode.broadcast.isLive(at: AppClock.now)
        let playing = isLive ? tracks.last.flatMap { Tracklist.isPlaying($0, at: AppClock.now) ? $0.id : nil } : nil
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Tracklist.rows(tracks, newestFirst: isLive)) { row in
                switch row {
                case .song(let track):
                    ListDivider()
                    TracklistSongRow(track: track, isPlaying: track.id == playing, showName: show.displayTitle)
                case .gap(let minutes, _):
                    ListDivider()
                    TracklistGapRow(minutes: minutes)
                case .hour(let hour, _):
                    Text("\(hour):00")
                        .font(Theme.Typography.Copy.labelBold.monospacedDigit())
                        .foregroundStyle(Theme.subtleText)
                        .padding(.top, 14)
                        .padding(.bottom, Theme.Spacing.sm)
                        .accessibilityAddTraits(.isHeader)
                }
            }
        }
    }

    private var note: some View {
        VStack(alignment: .leading, spacing: 14) {
            ListDivider()
            Text(L10n.tracklistNote)
                .font(Theme.Typography.Copy.textSmall)
                .foregroundStyle(Theme.subtleText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(Theme.Typography.Copy.body)
            .foregroundStyle(Theme.mutedText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, Theme.Spacing.sm)
    }
}

/// The last days with songs in a row that scrolls to the page's edge, and
/// the calendar with all of them.
private struct TracklistDayPicker: View {
    @ObservedObject var model: ShowTracklistModel
    let onCalendar: () -> Void

    @ScaledMetric(relativeTo: .footnote) private var width: CGFloat = 54

    var body: some View {
        HStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: Theme.Spacing.xs) {
                        ForEach(model.shownDays, id: \.self) { chip($0).id($0) }
                    }
                }
                .scrollIndicators(.hidden)
                .onAppear { if let day = model.day { proxy.scrollTo(day) } }
                .onChange(of: model.day) { _, day in
                    withAnimation(Motion.tabsSliding) { proxy.scrollTo(day) }
                }
            }
            Rectangle()
                .fill(Theme.divider)
                .frame(width: 1, height: 50)
            Button(action: onCalendar) {
                Image(systemName: "calendar")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Theme.mutedText)
                    .frame(width: 44 + Theme.Spacing.md, height: 50)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, -Theme.Spacing.md)
            .accessibilityLabel(L10n.tracklistOtherDay)
            .accessibilityIdentifier("tracklist.calendar")
        }
    }

    private func chip(_ day: Date) -> some View {
        let calendar = ScheduleStore.stationCalendar
        let isSelected = day == model.day
        let isToday = calendar.isDate(day, inSameDayAs: AppClock.now)
        return Button {
            model.select(day: day)
        } label: {
            VStack(spacing: 2) {
                Text(isToday ? L10n.today : L10n.shortDayName(weekday: calendar.component(.weekday, from: day)))
                    .font(Theme.Typography.Copy.labelStrong)
                    .foregroundStyle(Theme.textPrimary)
                Text(L10n.tracklistDate(day))
                    .font(Theme.Typography.Copy.micro)
                    .foregroundStyle(isSelected ? Theme.textPrimary : Theme.subtleText)
            }
            .lineLimit(1)
            .frame(minWidth: width, minHeight: 50)
            .background(isSelected ? Theme.liveRed : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.tracklistDay(day))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("tracklist.day")
    }
}

/// A song: when it started, its cover, title and artist, and the heart.
private struct TracklistSongRow: View {
    let track: RecognizedTrack
    let isPlaying: Bool
    let showName: String

    @ScaledMetric(relativeTo: .footnote) private var timeWidth: CGFloat = 40

    var body: some View {
        SongRow(
            song: SavedSong(track, showName: showName),
            kicker: isPlaying ? L10n.tracklistPlaying : nil,
            accessibilityLabel: [isPlaying ? L10n.tracklistPlaying : TracklistTime.text(track.playedAt), track.artist, track.title].joined(separator: ", "),
            source: "tracklist"
        ) {
            Text(TracklistTime.text(track.playedAt))
                .font(Theme.Typography.Copy.body.monospacedDigit())
                .foregroundStyle(isPlaying ? Theme.liveRed : Theme.subtleText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: timeWidth, alignment: .leading)
        }
    }
}

private struct TracklistGapRow: View {
    let minutes: Int
    @ScaledMetric(relativeTo: .footnote) private var timeWidth: CGFloat = 40

    var body: some View {
        HStack(spacing: 12) {
            Color.clear.frame(width: timeWidth, height: 1)
            Text("?")
                .font(Theme.Typography.Heading.item)
                .foregroundStyle(Theme.subtleText)
                .frame(width: 52, height: 36)
                .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                .accessibilityHidden(true)
            Text(L10n.tracklistGap(minutes: minutes))
                .font(Theme.Typography.Copy.textSmall)
                .foregroundStyle(Theme.subtleText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

/// "Vyber den": every day with songs, by month, newest month first.
private struct TracklistCalendarSheet: View {
    @ObservedObject var model: ShowTracklistModel
    @Environment(\.dismiss) private var dismiss

    private let calendar = ScheduleStore.stationCalendar

    var body: some View {
        let days = Set(model.days)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(L10n.tracklistCalendarTitle)
                        .font(Theme.Typography.Heading.hero)
                        .foregroundStyle(Theme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    HeaderIconButton(systemName: "xmark") { dismiss() }
                        .accessibilityLabel(L10n.close)
                }
                Text(L10n.tracklistCalendarNote)
                    .font(Theme.Typography.Copy.label)
                    .foregroundStyle(Theme.subtleText)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(TracklistCalendar.months(from: model.days.last, to: AppClock.now), id: \.self) { month in
                    Text(L10n.tracklistMonth(month))
                        .font(Theme.Typography.Copy.button)
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.top, Theme.Spacing.lg)
                        .padding(.bottom, Theme.Spacing.sm)
                        .accessibilityAddTraits(.isHeader)
                    grid(month, days)
                }
            }
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.top, 28)
            .padding(.bottom, Theme.Spacing.lg)
        }
        .task { await model.loadAll() }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
        .presentationBackground(Theme.statsCard)
        .appTextSizeLimit()
    }

    private func grid(_ month: Date, _ days: Set<Date>) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Theme.Spacing.xs), count: 7), spacing: Theme.Spacing.xs) {
            ForEach(ShowSlots.weekOrder, id: \.self) { weekday in
                Text(L10n.shortDayName(weekday: weekday))
                    .font(Theme.Typography.Copy.caption)
                    .foregroundStyle(Theme.subtleText)
                    .accessibilityHidden(true)
            }
            ForEach(Array(TracklistCalendar.cells(of: month).enumerated()), id: \.offset) { _, day in
                if let day { cell(day, hasSongs: days.contains(day)) } else { Color.clear.frame(height: 1) }
            }
        }
    }

    @ViewBuilder
    private func cell(_ day: Date, hasSongs: Bool) -> some View {
        let number = Text("\(calendar.component(.day, from: day))")
        if hasSongs {
            let isSelected = day == model.day
            Button {
                model.select(day: day)
                dismiss()
            } label: {
                number
                    .font(Theme.Typography.Copy.bodyStrong)
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .background(isSelected ? Theme.liveRed : Theme.divider, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.tracklistShortDay(day))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("tracklist.calendar.day")
        } else {
            number
                .font(Theme.Typography.Copy.body)
                .foregroundStyle(Theme.dayUnselected)
                .frame(maxWidth: .infinity, minHeight: 42)
                .accessibilityHidden(true)
        }
    }
}

/// The calendar's months and their days, in the station's zone.
enum TracklistCalendar {
    /// The first days of the months from `last`'s back to `first`'s.
    static func months(from first: Date?, to last: Date) -> [Date] {
        let calendar = ScheduleStore.stationCalendar
        func month(_ date: Date) -> Date { calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date }
        let oldest = month(first ?? last)
        var months = [month(last)]
        while let newest = months.last, newest > oldest, let previous = calendar.date(byAdding: .month, value: -1, to: newest) {
            months.append(previous)
        }
        return months
    }

    /// The month's days in weeks from Monday; `nil` before the first one.
    static func cells(of month: Date) -> [Date?] {
        let calendar = ScheduleStore.stationCalendar
        let before = (calendar.component(.weekday, from: month) + 5) % 7
        let count = calendar.range(of: .day, in: .month, for: month)?.count ?? 0
        return Array(repeating: nil, count: before) + (0..<count).map { calendar.date(byAdding: .day, value: $0, to: month) }
    }
}

/// Up to three covers laid over each other.
struct TracklistCovers: View {
    let urls: [URL]
    var size: CGFloat = 28
    /// What they lie on, for the ring between them.
    var ring: Color = Theme.background

    var body: some View {
        HStack(spacing: -size * 0.36) {
            ForEach(Array(urls.enumerated()), id: \.element) { index, url in
                RemoteArtworkView(url: url, cornerRadius: 4)
                    .frame(width: size, height: size)
                    .padding(2)
                    .background(ring, in: RoundedRectangle(cornerRadius: Theme.Radius.badge, style: .continuous))
                    .zIndex(Double(urls.count - index))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Times of the tracklist, in the station's zone: "9:05", "9:00–12:00".
enum TracklistTime {
    static func text(_ date: Date) -> String {
        let parts = ScheduleStore.stationCalendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    static func range(_ broadcast: TracklistBroadcast) -> String {
        "\(text(broadcast.startsAt))–\(text(broadcast.endsAt))"
    }
}
