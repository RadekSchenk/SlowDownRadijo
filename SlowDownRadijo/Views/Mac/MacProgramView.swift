import SwiftUI

/// The Mac's Program (Figma 12634:396): the week's days under the title,
/// the day's shows, and the chosen show's page in their place ("‹ Program"
/// goes back). Beside the chat there isn't room for both at once.
struct MacProgramView: View {
    @ObservedObject var scheduleStore: ScheduleStore
    @ObservedObject var nowPlaying: NowPlayingViewModel
    /// The show whose page is open; `nil`: the list.
    @Binding var selection: Show?

    @ObservedObject private var loc = LocalizationManager.shared
    /// Days from today: 0 today … 6.
    @State private var dayOffset = MacProgramView.firstDay
    private static var firstDay: Int {
        #if DEBUG && targetEnvironment(macCatalyst)
        // Saturday: the weekdays have Show podle Majkla, which stays out of the store.
        if MacStoreSnapshot.isAutomatic { return 5 }
        #endif
        return 0
    }
    private var calendar: Calendar { ScheduleStore.stationCalendar }

    private func date(for offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: AppClock.now) ?? AppClock.now
    }

    private func shows(for offset: Int) -> [Show] {
        scheduleStore.day(for: calendar.component(.weekday, from: date(for: offset)))?.shows ?? []
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Stays under the show's page: back is where the listener left.
            listColumn
                .opacity(selection == nil ? 1 : 0)
                .allowsHitTesting(selection == nil)
                .accessibilityHidden(selection != nil)
            if let selection {
                detail(selection)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.background)
        .onChange(of: selection) { _, show in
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
        .frame(maxWidth: Platform.macColumn, alignment: .leading)
        .padding(.top, 56)
        .macPageColumn()
    }

    // MARK: Days

    private var dayPicker: some View {
        HStack(spacing: Theme.Spacing.xs) {
            ForEach(0..<7, id: \.self) { offset in
                let isSelected = dayOffset == offset
                let day = date(for: offset)
                Button {
                    dayOffset = offset
                } label: {
                    VStack(spacing: 2) {
                        Text(offset == 0 ? L10n.today : L10n.shortDayName(weekday: calendar.component(.weekday, from: day)))
                            .font(Theme.Typography.Copy.labelStrong)
                        Text("\(calendar.component(.day, from: day)).")
                            .font(Theme.Typography.Copy.micro)
                            .opacity(0.75)
                    }
                    .foregroundStyle(isSelected ? .white : Theme.mutedText)
                    .frame(width: 52, height: 46)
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
            .macHidesTopScrollEdge()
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
        return HStack(spacing: 10) {
            Button {
                selection = show
            } label: {
                HStack(spacing: 12) {
                    Text(show.start)
                        .font(Theme.Typography.Copy.labelStrong.monospacedDigit())
                        .foregroundStyle(isOnAir ? Theme.liveText : Theme.mutedText)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(width: 46, alignment: .leading)
                    MacShowImage(show: show, cornerRadius: Theme.Radius.tile)
                        .frame(width: 48, height: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(show.displayTitle)
                            .font(Theme.Typography.Copy.button)
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        // The pill sits on the second line, beside the
                        // host: next to the name it left a narrow list
                        // only "The…".
                        let airing = Reruns.shared.airing(of: show, weekday: calendar.component(.weekday, from: date(for: dayOffset)))
                        if isOnAir || show.hostName != nil || airing != nil {
                            HStack(spacing: 6) {
                                if isOnAir { MacLivePill() }
                                if let airing { AiringTag(airing: airing) }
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
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(MacCardButtonStyle())

            ReminderBellButton(show: show, glyphSize: 15)
        }
        // The rows' text under the title's, their hover past it.
        .padding(.horizontal, -12)
        .opacity(isPast ? 0.5 : 1)
    }

    private func hasEnded(_ show: Show) -> Bool {
        guard let end = scheduleStore.endDate(for: show) else { return false }
        return end <= AppClock.now
    }

    // MARK: Detail

    private func detail(_ show: Show) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                selection = nil
            } label: {
                Label(L10n.tabProgram, systemImage: "chevron.left")
                    .font(Theme.Typography.Copy.link)
                    .foregroundStyle(Theme.mutedText)
                    .contentShape(Rectangle())
            }
            .buttonStyle(MacHoverStyle())
            .keyboardShortcut(.cancelAction)
            .accessibilityIdentifier("program.back")

            NavigationStack {
                ShowDetailView(show: show, scheduleStore: scheduleStore, showsTopBar: false)
                    .background(Theme.background)
            }
            // The page brings the phone's own margins.
            .padding(.horizontal, -Theme.Spacing.page)
        }
        .frame(maxWidth: Platform.macColumn, alignment: .leading)
        .padding(.top, 56)
        .macPageColumn()
        .background(Theme.background)
        .id(show)
    }
}
