import SwiftUI

/// The Mac's Program (Figma 12634:396): the week's days under the title,
/// the day's shows on the left, the chosen show's page on the right.
struct MacProgramView: View {
    @ObservedObject var scheduleStore: ScheduleStore
    @ObservedObject var nowPlaying: NowPlayingViewModel
    /// The show to open, from Živě or the sidebar.
    @Binding var selection: Show?

    @ObservedObject private var loc = LocalizationManager.shared
    /// Days from today: 0 today … 6.
    @State private var dayOffset = 0
    /// The page's width. Beside the wide chat a narrow page shows the list
    /// or the chosen show, one at a time ("‹ Program" goes back).
    @State private var pageWidth: CGFloat = 1000
    @State private var showsNarrowDetail = false
    /// The first selection is the page's own default, not a show opened.
    @State private var selectingDefault = false
    private var isNarrow: Bool { pageWidth < 760 }
    /// The list's width beside the show's page: up to 520, leaving the
    /// page at least 360.
    private var listWidth: CGFloat { min(520, max(380, pageWidth - 360)) }

    private var calendar: Calendar { ScheduleStore.stationCalendar }

    private func date(for offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: AppClock.now) ?? AppClock.now
    }

    private func shows(for offset: Int) -> [Show] {
        scheduleStore.day(for: calendar.component(.weekday, from: date(for: offset)))?.shows ?? []
    }

    var body: some View {
        Group {
            if isNarrow {
                if showsNarrowDetail, selection != nil {
                    VStack(alignment: .leading, spacing: 0) {
                        Button {
                            showsNarrowDetail = false
                        } label: {
                            Label(L10n.tabProgram, systemImage: "chevron.left")
                                .font(Theme.Typography.Manrope.bold(size: 14, relativeTo: .headline))
                                .foregroundStyle(Theme.mutedText)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(MacHoverStyle())
                        .keyboardShortcut(.cancelAction)
                        .padding(.top, 40)
                        .padding(.leading, Theme.Spacing.xl)
                        detail
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    listColumn
                        .frame(maxWidth: 560, alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                HStack(alignment: .top, spacing: 0) {
                    listColumn
                        // The list keeps its width and the show's page gives
                        // way: a squeezed list cut names to "Show podle Ma…"
                        // while the page beside it had room to spare.
                        .frame(width: listWidth)

                    Rectangle()
                        .fill(Theme.hairline(0.08))
                        .frame(width: 1)

                    detail
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
        .background(Theme.background)
        .onAppear(perform: selectDefault)
        .onChange(of: selection) { _, show in
            // A show opened from Živě or the sidebar shows its page.
            if selectingDefault {
                selectingDefault = false
            } else if show != nil {
                showsNarrowDetail = true
            }
            // Opened from elsewhere: the show's next day in the list.
            guard let show, !shows(for: dayOffset).contains(show) else { return }
            if let offset = (0..<7).first(where: { shows(for: $0).contains(show) }) {
                dayOffset = offset
            }
        }
    }

    private var listColumn: some View {
        VStack(alignment: .leading, spacing: 20) {
            MacPageTitle(title: L10n.tabProgram)
            dayPicker
            list
        }
        .padding(.top, 56)
        .padding(.leading, Theme.Spacing.xl)
        .padding(.trailing, 20)
    }

    private func selectDefault() {
        if selection == nil {
            selectingDefault = true
            selection = nowPlaying.currentShow ?? shows(for: 0).first
        }
    }

    // MARK: Days

    private var dayPicker: some View {
        HStack(spacing: Theme.Spacing.xs) {
            ForEach(0..<7, id: \.self) { offset in
                let isSelected = dayOffset == offset
                let day = date(for: offset)
                Button {
                    dayOffset = offset
                    selection = offset == 0 ? (nowPlaying.currentShow ?? shows(for: 0).first) : shows(for: offset).first
                } label: {
                    VStack(spacing: 1) {
                        Text(offset == 0 ? L10n.today : L10n.shortDayName(weekday: calendar.component(.weekday, from: day)))
                            .font(Theme.Typography.Manrope.extraBold(size: 13, relativeTo: .subheadline))
                        Text("\(calendar.component(.day, from: day)).")
                            .font(Theme.Typography.Manrope.semibold(size: 11, relativeTo: .caption))
                            .opacity(0.75)
                    }
                    .foregroundStyle(isSelected ? .white : Theme.mutedText)
                    .frame(minWidth: 40, maxWidth: 52, minHeight: 46, maxHeight: 46)
                    .background(isSelected ? Theme.liveRed : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(MacHoverStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    // MARK: List

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(Array(shows(for: dayOffset).enumerated()), id: \.offset) { _, show in
                        row(show)
                            .id(show.id + show.start)
                    }
                }
                .padding(.bottom, Theme.Spacing.xl)
            }
            .scrollIndicators(.automatic)
            .onAppear {
                if let current = nowPlaying.currentShow, dayOffset == 0 {
                    proxy.scrollTo(current.id + current.start, anchor: .top)
                }
            }
        }
    }

    private func row(_ show: Show) -> some View {
        let isOnAir = dayOffset == 0 && nowPlaying.currentShow?.id == show.id && nowPlaying.currentShow?.start == show.start
        let isPast = dayOffset == 0 && !isOnAir && hasEnded(show)
        let isSelected = selection == show
        return HStack(spacing: 10) {
            Button {
                selection = show
                showsNarrowDetail = true
            } label: {
                HStack(spacing: 12) {
                    Text(show.start)
                        .font(Theme.Typography.Manrope.extraBold(size: 13, relativeTo: .subheadline).monospacedDigit())
                        .foregroundStyle(isOnAir ? Theme.liveText : Theme.mutedText)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(width: 46, alignment: .leading)
                    MacShowImage(show: show, cornerRadius: Theme.Radius.tile)
                        .frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(show.localizedName)
                            .font(Theme.Typography.Copy.button)
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        // The pill sits on the second line, beside the
                        // host: next to the name it left a narrow list
                        // only "The…".
                        if isOnAir || show.hostName != nil {
                            HStack(spacing: 6) {
                                if isOnAir { MacLivePill() }
                                if let host = show.hostName {
                                    Text(host)
                                        .font(Theme.Typography.Copy.caption)
                                        .foregroundStyle(Theme.lavender)
                                        .lineLimit(1)
                                }
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            ReminderBellButton(show: show, glyphSize: 15)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, Theme.Spacing.sm)
        .opacity(isPast ? 0.5 : 1)
        .background {
            RoundedRectangle(cornerRadius: Theme.Radius.toast, style: .continuous)
                .fill(isSelected ? Theme.statsCardRaised : .clear)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func hasEnded(_ show: Show) -> Bool {
        guard let end = scheduleStore.endDate(for: show) else { return false }
        return end <= AppClock.now
    }

    // MARK: Detail

    @ViewBuilder
    private var detail: some View {
        if let show = selection {
            NavigationStack {
                ShowDetailView(show: show, scheduleStore: scheduleStore, showsTopBar: false)
                    .frame(maxWidth: 640, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 36)
                    .padding(.horizontal, Theme.Spacing.page)
                    .background(Theme.background)
            }
            .background(Theme.background)
            .id(show)
        } else {
            Color.clear
        }
    }
}
