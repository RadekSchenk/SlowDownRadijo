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

    private var calendar: Calendar { ScheduleStore.stationCalendar }

    private func date(for offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: AppClock.now) ?? AppClock.now
    }

    private func shows(for offset: Int) -> [Show] {
        scheduleStore.day(for: calendar.component(.weekday, from: date(for: offset)))?.shows ?? []
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 20) {
                MacPageTitle(title: L10n.tabProgram)
                dayPicker
                list
            }
            .padding(.top, 56)
            .padding(.leading, 40)
            .padding(.trailing, 24)
            // Narrows with the window before the detail does.
            .frame(minWidth: 400, idealWidth: 480, maxWidth: 480)

            Rectangle()
                .fill(Theme.hairline(0.08))
                .frame(width: 1)

            detail
                .frame(minWidth: 260, maxWidth: .infinity, maxHeight: .infinity)
                .layoutPriority(1)
        }
        .background(Theme.background)
        .onAppear(perform: selectDefault)
        .onChange(of: selection) { _, show in
            // Opened from elsewhere: the show's next day in the list.
            guard let show, !shows(for: dayOffset).contains(show) else { return }
            if let offset = (0..<7).first(where: { shows(for: $0).contains(show) }) {
                dayOffset = offset
            }
        }
    }

    private func selectDefault() {
        if selection == nil {
            selection = nowPlaying.currentShow ?? shows(for: 0).first
        }
    }

    // MARK: Days

    private var dayPicker: some View {
        HStack(spacing: 4) {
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
                    .frame(minWidth: 44, maxWidth: 52, minHeight: 46, maxHeight: 46)
                    .background(isSelected ? Theme.liveRed : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
                .padding(.bottom, 32)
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
        return HStack(spacing: 14) {
            Button {
                selection = show
            } label: {
                HStack(spacing: 14) {
                    Text(show.start)
                        .font(Theme.Typography.Manrope.extraBold(size: 13, relativeTo: .subheadline).monospacedDigit())
                        .foregroundStyle(isOnAir ? Theme.liveRed : Theme.mutedText)
                        .frame(width: 46, alignment: .leading)
                    MacShowImage(show: show, cornerRadius: 8)
                        .frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(show.localizedName)
                                .font(Theme.Typography.Manrope.extraBold(size: 15, relativeTo: .headline))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            if isOnAir { MacLivePill() }
                        }
                        if let host = show.hostName {
                            Text(host)
                                .font(Theme.Typography.Manrope.semibold(size: 12, relativeTo: .caption))
                                .foregroundStyle(Theme.lavender)
                                .lineLimit(1)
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
        .padding(.vertical, 8)
        .opacity(isPast ? 0.5 : 1)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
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
                    .padding(.horizontal, 20)
                    .background(Theme.background)
            }
            .background(Theme.background)
            .id(show)
        } else {
            Color.clear
        }
    }
}
