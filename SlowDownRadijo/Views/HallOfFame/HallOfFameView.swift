import SwiftUI

/// Statistiky under the leaderboard (canvas "Statistiky: žebříček a Síň
/// slávy"): "Síň slávy" with "Všichni vítězové ›" and the last closed
/// month's two winners. Nothing until the first month is announced.
struct HofStatsPreview: View {
    let onOpen: () -> Void

    @ObservedObject private var hof = HallOfFameService.shared
    @ObservedObject private var loc = LocalizationManager.shared

    var body: some View {
        if let latest = hof.latestMonth, latest.listener != nil || latest.chat != nil {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.hofTitle)
                        .font(Theme.Typography.Manrope.extraBold(size: 20, relativeTo: .title3))
                        .foregroundStyle(Theme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    Button(action: onOpen) {
                        Text("\(L10n.hofSeeAll) ›")
                            .font(Theme.Typography.Manrope.bold(size: 14, relativeTo: .subheadline))
                            .foregroundStyle(Theme.mutedText)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("hof.open")
                }
                .padding(.top, Platform.isMac ? 0 : 12)

                Button(action: onOpen) {
                    VStack(spacing: 0) {
                        let rows = [latest.listener, latest.chat].compactMap { $0 }
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, award in
                            if index > 0 { ListDivider() }
                            row(award)
                        }
                    }
                    .padding(.horizontal, Platform.isMac ? 0 : 20)
                    .padding(.vertical, 4)
                    .background(Platform.isMac ? Color.clear : Theme.statsCardRaised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(L10n.hofSeeAll)
            }
        }
    }

    private func row(_ award: HofAward) -> some View {
        HStack(spacing: 14) {
            Text("1")
                .font(Theme.Typography.Manrope.extraBold(size: 13, relativeTo: .footnote))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 28, height: 28)
                .background(Theme.liveRed, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(HofFormat.title(award.kind, award.period))
                    .font(Theme.Typography.Manrope.semibold(size: 12, relativeTo: .caption))
                    .foregroundStyle(Theme.mutedText)
                Text(award.displayName)
                    .font(Theme.Typography.Manrope.extraBold(size: 17, relativeTo: .headline))
                    .foregroundStyle(award.name == nil ? Theme.subtleText : Theme.textPrimary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(HofFormat.value(award.kind, award.value))
                .font(Theme.Typography.Manrope.bold(size: 15, relativeTo: .subheadline))
                .foregroundStyle(Theme.mutedText)
                .lineLimit(1)
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }
}

/// Síň slávy as a sheet (from Statistiky, the chat, the badge sheet).
struct HallOfFameSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HallOfFameView(onBack: { dismiss() })
            .presentationDragIndicator(.visible)
            .presentationBackground(Theme.background)
            .appTextSizeLimit()
    }
}

/// Síň slávy (canvas "Síň slávy"): Posluchači / Diskutující; the
/// listener's race for this month and year; after 1 January the year's
/// winner; the winners of past years; the months of the newest year as
/// cards with their top three ("NOVĚ" on the newest for a week); older
/// years one row each.
struct HallOfFameView: View {
    let onBack: () -> Void

    @ObservedObject private var hof = HallOfFameService.shared
    @ObservedObject private var account = AccountService.shared
    @ObservedObject private var loc = LocalizationManager.shared
    @State private var listening = true
    /// The year whose months are listed (nil: the newest).
    @State private var monthsYear: Int?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BackHeaderView(title: L10n.hofTitle, onBack: onBack)
                    .padding(.top, Platform.isMac ? 32 : 16)

                categoryPicker

                if let hall = hof.hall {
                    content(hall)
                } else if hof.loadFailed {
                    Text(L10n.hofLoadFailed)
                        .font(Theme.Typography.Copy.body)
                        .foregroundStyle(Theme.mutedText)
                } else {
                    ProgressView().tint(.white).frame(maxWidth: .infinity).padding(.top, 24)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
            .contentColumn()
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await hof.refresh() }
        .animation(Platform.isMac ? nil : Motion.smoothOut(Motion.medium), value: listening)
    }

    // MARK: - Tabs

    private var categoryPicker: some View {
        HStack(spacing: 4) {
            tab(L10n.hofTabListeners, selected: listening) { listening = true }
            tab(L10n.hofTabChat, selected: !listening) { listening = false }
        }
        .padding(4)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func tab(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(selected
                      ? Theme.Typography.Manrope.extraBold(size: 13, relativeTo: .footnote)
                      : Theme.Typography.Manrope.semibold(size: 13, relativeTo: .footnote))
                .foregroundStyle(selected ? Theme.textPrimary : Theme.mutedText)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(selected ? Color(hex: 0x3A2F5C) : .clear, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Content

    private var monthKind: HofKind { listening ? .listenerMonth : .chatMonth }
    private var yearKind: HofKind { listening ? .listenerYear : .chatYear }

    @ViewBuilder
    private func content(_ hall: HallOfFame) -> some View {
        let hero = yearHero(hall)

        if let hero {
            heroCard(hero, all: hall.awards)
        }

        personalNote
        if let mine = hof.mine, !mine.hidden, mine.eligible, let race = mine.race {
            raceCard(race)
        }

        let years = hall.awards
            .filter { $0.kind == yearKind && $0.place == 1 && $0.period != hero?.period }
            .sorted { $0.period > $1.period }
        if !years.isEmpty {
            sectionTitle(listening ? L10n.hofListenersOfYear : L10n.hofChattersOfYear)
            VStack(spacing: 0) {
                ForEach(Array(years.enumerated()), id: \.element.id) { index, award in
                    if index > 0 { ListDivider() }
                    yearRow(award)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
            .background(Theme.statsCardRaised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }

        let months = hall.awards.filter { $0.kind == monthKind }
        let allYears = Array(Set(months.map(\.period.year))).sorted(by: >)
        if let newestYear = allYears.first {
            let year = monthsYear.flatMap { allYears.contains($0) ? $0 : nil } ?? newestYear
            sectionTitle(L10n.hofMonthsOf(year))
            let periods = Array(Set(months.filter { $0.period.year == year }.map(\.period))).sorted(by: >)
            VStack(spacing: 12) {
                ForEach(periods, id: \.self) { period in
                    monthCard(period, awards: months.filter { $0.period == period }.sorted { $0.place < $1.place })
                }
            }
            let others = allYears.filter { $0 != year }
            if !others.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(others.enumerated()), id: \.element) { index, other in
                        if index > 0 { ListDivider() }
                        Button {
                            withAnimation(Motion.smoothOut(Motion.medium)) { monthsYear = other }
                        } label: {
                            HStack {
                                Text(L10n.hofMonthsOf(other))
                                    .font(Theme.Typography.Manrope.bold(size: 16, relativeTo: .body))
                                    .foregroundStyle(Theme.textPrimary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Theme.mutedText)
                            }
                            .frame(minHeight: 52)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 4)
                .background(Theme.statsCardRaised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        } else if hero == nil {
            Text(L10n.hofEmpty)
                .font(Theme.Typography.Copy.body)
                .foregroundStyle(Theme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(Theme.Typography.Manrope.extraBold(size: 20, relativeTo: .title3))
            .foregroundStyle(Theme.textPrimary)
            .padding(.top, 12)
            .accessibilityAddTraits(.isHeader)
    }

    /// Why the listener isn't in it: no account or nickname, or hidden.
    @ViewBuilder
    private var personalNote: some View {
        let me = account.me
        if !account.isSignedIn || (me != nil && me?.nickname == nil && me?.isHost != true) {
            note(L10n.hofNeedsNickname)
        } else if hof.mine?.hidden == true {
            note(L10n.hofHiddenNote)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(Theme.Typography.Manrope.semibold(size: 13, relativeTo: .footnote))
            .foregroundStyle(Theme.mutedText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.statsCardRaised, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - The year just announced

    /// In January (until the next month is announced): the year's winner.
    private func yearHero(_ hall: HallOfFame) -> HofAward? {
        guard let newest = hall.announced.max(by: { $0.period < $1.period }), newest.withYear else { return nil }
        return hall.awards.first { $0.kind == yearKind && $0.place == 1 && $0.period.year == newest.period.year }
    }

    private func heroCard(_ winner: HofAward, all: [HofAward]) -> some View {
        let runners = all.filter { $0.kind == winner.kind && $0.period == winner.period && $0.place > 1 }.sorted { $0.place < $1.place }
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Circle().fill(Theme.liveRed).frame(width: 7, height: 7)
                Text(L10n.hofAnnouncedJanuary.uppercased())
                    .font(Theme.Typography.Manrope.bold(size: 12, relativeTo: .caption))
                    .tracking(1.2)
                    .foregroundStyle(Color(hex: 0xFFC2CD))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.08), in: Capsule())

            Text(HofFormat.title(winner.kind, winner.period))
                .font(Theme.Typography.Manrope.semibold(size: 15, relativeTo: .subheadline))
                .foregroundStyle(Color(hex: 0xDCD3F5))
            Text(winner.displayName)
                .font(Theme.Typography.Manrope.extraBold(size: 36, relativeTo: .largeTitle))
                .tracking(-0.6)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Text(HofFormat.valueSentence(winner.kind, winner.value))
                .font(Theme.Typography.Manrope.bold(size: 18, relativeTo: .headline))
                .foregroundStyle(Color(hex: 0xDCD3F5))
            if !runners.isEmpty {
                VStack(spacing: 6) {
                    ForEach(runners) { runner in
                        HStack {
                            Text("\(runner.place). \(runner.displayName)")
                            Spacer()
                            Text(HofFormat.value(runner.kind, runner.value))
                        }
                        .font(Theme.Typography.Manrope.semibold(size: 14, relativeTo: .subheadline))
                        .foregroundStyle(Color(hex: 0xDCD3F5))
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 12)
                .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.12)).frame(height: 1) }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                LinearGradient(colors: [Color(hex: 0x4A2C8F), Color(hex: 0x2A1B52), Color(hex: 0x1A1535)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [Theme.liveRed.opacity(0.5), Theme.liveRed.opacity(0)],
                               center: .topTrailing, startRadius: 0, endRadius: 220)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }

    // MARK: - The listener's race

    private func raceCard(_ race: MyHallOfFame.Races) -> some View {
        let rows: [(label: String, race: HofRace?)] = [
            (HofFormat.capitalized(L10n.hofMonth(race.month.month, genitive: false)), race.month(listening: listening)),
            (HofFormat.capitalized(L10n.hofYearPeriod(race.year.year)),
             listening || HofRules.hasChatYear(race.year.year) ? race.year(listening: listening) : nil),
        ]
        let shown = rows.filter { $0.race != nil }
        return Group {
            if !shown.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(L10n.hofYouAndYear(race.year.year))
                            .font(Theme.Typography.Manrope.extraBold(size: 16, relativeTo: .headline))
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Text(L10n.hofSoFar)
                            .font(Theme.Typography.Manrope.semibold(size: 13, relativeTo: .footnote))
                            .foregroundStyle(Theme.mutedText)
                    }
                    ForEach(shown, id: \.label) { row in
                        if let r = row.race { raceRow(row.label, r) }
                    }
                    Text(race.month.month == 12 ? "\(L10n.hofMonthAnnounced) \(L10n.hofYearAnnounced)" : L10n.hofMonthAnnounced)
                        .font(Theme.Typography.Manrope.semibold(size: 12, relativeTo: .caption))
                        .foregroundStyle(Theme.subtleText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 18)
                .background(Theme.statsCardRaised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    private func raceRow(_ label: String, _ race: HofRace) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text("#\(race.rank)")
                .font(Theme.Typography.Manrope.extraBold(size: 20, relativeTo: .title3))
                .foregroundStyle(Theme.liveRed)
                .frame(minWidth: 44, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(label) · \(HofFormat.value(listening ? .listenerMonth : .chatMonth, race.value))")
                    .font(Theme.Typography.Manrope.bold(size: 14, relativeTo: .subheadline))
                    .foregroundStyle(Theme.textPrimary)
                Text(HofFormat.gapLine(race, listening: listening) ?? L10n.statsFirstPlace)
                    .font(Theme.Typography.Manrope.semibold(size: 13, relativeTo: .footnote))
                    .foregroundStyle(Theme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Years and months

    private func yearRow(_ award: HofAward) -> some View {
        HStack(spacing: 14) {
            Text("\(award.period.year)")
                .font(Theme.Typography.Manrope.extraBold(size: 15, relativeTo: .subheadline))
                .foregroundStyle(Theme.mutedText)
                .frame(minWidth: 44, alignment: .leading)
            Text(award.displayName)
                .font(Theme.Typography.Manrope.extraBold(size: 17, relativeTo: .headline))
                .foregroundStyle(award.name == nil ? Theme.subtleText : Theme.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(HofFormat.value(award.kind, award.value))
                .font(Theme.Typography.Manrope.bold(size: 14, relativeTo: .subheadline))
                .foregroundStyle(Theme.mutedText)
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }

    private func monthCard(_ period: HofPeriod, awards: [HofAward]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(HofFormat.periodTitle(period))
                    .font(Theme.Typography.Manrope.extraBold(size: 15, relativeTo: .subheadline))
                    .foregroundStyle(Theme.textPrimary)
                if hof.isNew(period) {
                    Text(L10n.hofNew)
                        .font(Theme.Typography.Manrope.extraBold(size: 10, relativeTo: .caption2))
                        .tracking(1)
                        .foregroundStyle(Color(hex: 0xFFC2CD))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.liveRed.opacity(0.18), in: Capsule())
                        .overlay(Capsule().strokeBorder(Theme.liveRed.opacity(0.5), lineWidth: 1))
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            ForEach(awards) { award in
                HStack(spacing: 12) {
                    Text("\(award.place)")
                        .font(Theme.Typography.Manrope.extraBold(size: 12, relativeTo: .caption))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 26, height: 26)
                        .background(award.place == 1 ? Theme.liveRed : Color(hex: 0x3A2F5C), in: Circle())
                    Text(award.displayName)
                        .font(award.place == 1
                              ? Theme.Typography.Manrope.extraBold(size: 17, relativeTo: .headline)
                              : Theme.Typography.Manrope.semibold(size: 15, relativeTo: .subheadline))
                        .foregroundStyle(award.name == nil ? Theme.subtleText : award.place == 1 ? Theme.textPrimary : Color(hex: 0xDCD3F5))
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(HofFormat.value(award.kind, award.value))
                        .font(Theme.Typography.Manrope.semibold(size: 13, relativeTo: .footnote))
                        .foregroundStyle(Theme.mutedText)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.statsCardRaised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
