import SwiftUI

/// The winners' card in the chat (canvas "Chat: oznámení vítězů měsíce /
/// roku"): brand purple, the logo with its shine, "Síň slávy" and the
/// month, the slanted headline with a yellow dash, the winners as medal +
/// title + name + value, for the winner themself "Jsi to ty! Ulož si
/// story", and "Gratulujeme, Slowriders!" with "Síň slávy ›". On 1 January
/// the year's winners lead and December's follow ("A za prosinec 2026").
///
/// Motion: the card rises in, the medals pop, the band of light sweeps the
/// logo and the medals, a warm glow sits behind the medals and a few stars
/// twinkle. Nothing sweeps the whole card. All still with Reduce Motion.
struct HofChatCard: View {
    let announcement: HofAnnouncement
    let viewer: UUID?
    let onOpenHallOfFame: () -> Void

    @ObservedObject private var story = HofStoryVideo.shared
    @ObservedObject private var account = AccountService.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var risen = false

    /// The five stars of the design (x from the card's right edge, y, size,
    /// colour, period, delay).
    private static let stars: [(right: CGFloat, y: CGFloat, size: CGFloat, color: Color, period: Double, delay: Double)] = [
        (50, 128, 14, Color(hex: 0xFFE3A3), 2.2, 0),
        (88, 96, 8, .white, 1.8, 0.7),
        (32, 176, 8, Theme.sunYellow, 2.6, 1.3),
        (100, 250, 10, Color(hex: 0xFFE3A3), 2.4, 0.4),
        (38, 300, 7, .white, 1.9, 1.1),
    ]

    private var isYear: Bool { announcement.hasYearHeadline }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            headline
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(announcement.headliners.enumerated()), id: \.element.id) { index, award in
                    winnerRow(award, index: index)
                }
            }
            if !announcement.monthRows.isEmpty {
                Rectangle().fill(Color.white.opacity(0.16)).frame(height: 1)
                VStack(alignment: .leading, spacing: 10) {
                    Text(L10n.hofAndForMonth(L10n.hofMonth(announcement.period.month, genitive: false), announcement.period.year).uppercased())
                        .font(Theme.Typography.Manrope.extraBold(size: 11, relativeTo: .caption2))
                        .tracking(1.4)
                        .foregroundStyle(Theme.sunYellow)
                    ForEach(announcement.monthRows) { award in
                        monthRow(award)
                    }
                }
            }
            if let win = myWin, let name = account.me?.nickname {
                let content = HofStoryContent(kind: win.kind, period: win.period, name: name, value: win.value)
                HofStoryButton(title: L10n.hofItsYouSaveStory, height: 46, isSaving: story.saving == content) {
                    story.save(content, source: "chat")
                }
            }
            Rectangle().fill(Color.white.opacity(0.16)).frame(height: 1)
            HStack {
                Text(isYear ? L10n.hofThanksForYear(announcement.period.year) : L10n.hofCongratsSlowriders)
                    .font(Theme.Typography.Manrope.bold(size: 16, relativeTo: .body))
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Button(action: onOpenHallOfFame) {
                    Text("\(L10n.hofTitle) ›")
                        .font(Theme.Typography.Manrope.bold(size: 13, relativeTo: .footnote))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .frame(minHeight: 44)
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { background }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .offset(y: risen || reduceMotion ? 0 : 18)
        .scaleEffect(risen || reduceMotion ? 1 : 0.97)
        .opacity(risen || reduceMotion ? 1 : 0)
        .onAppear {
            guard !risen else { return }
            withAnimation(.easeOut(duration: 0.6)) { risen = true }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(isYear ? L10n.hofWinnersOfYear(announcement.period.year)
                                   : L10n.hofWinnersOf(L10n.hofMonth(announcement.period.month, genitive: true)))
    }

    /// The viewer's own win in this card (the year's first).
    private var myWin: HofAward? { announcement.wins(of: viewer).first }

    // MARK: - Parts

    private var background: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                Theme.brandPurple
                // A warm glow behind the medals.
                RadialGradient(
                    stops: [
                        .init(color: Theme.sunYellow.opacity(0.32), location: 0),
                        .init(color: Theme.sunOrange.opacity(0.16), location: 0.4),
                        .init(color: Theme.brandPurple.opacity(0), location: 0.7),
                    ],
                    center: .center, startRadius: 0, endRadius: 130
                )
                .frame(width: 260, height: 260)
                .position(x: proxy.size.width + 60 - 130, y: 60 + 130)
                ForEach(Array(Self.stars.enumerated()), id: \.offset) { _, star in
                    HofTwinkle(size: star.size, color: star.color, period: star.period, delay: star.delay)
                        .position(x: proxy.size.width - star.right, y: star.y)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var header: some View {
        HStack(spacing: 12) {
            AnimatedBrandLogo(firstDelay: .seconds(1), interval: .seconds(6))
                .frame(width: 56, height: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.hofTitle.uppercased())
                    .font(Theme.Typography.Manrope.extraBold(size: 11, relativeTo: .caption2))
                    .tracking(1.4)
                    .foregroundStyle(Theme.sunYellow)
                Text(HofFormat.periodTitle(announcement.period, year: isYear))
                    .font(Theme.Typography.Manrope.semibold(size: 13, relativeTo: .footnote))
                    .foregroundStyle(Color(hex: 0xDCD3F5))
            }
            .padding(.leading, 12)
            .overlay(alignment: .leading) {
                Rectangle().fill(Color.white.opacity(0.22)).frame(width: 1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var headline: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Theme.sunYellow).frame(width: 22, height: 3)
            Text((isYear ? L10n.hofWinnersOfYear(announcement.period.year)
                         : L10n.hofWinnersOf(L10n.hofMonth(announcement.period.month, genitive: true))).uppercased())
                .font(Theme.Typography.Manrope.extraBold(size: 26, relativeTo: .title))
                .tracking(-0.3)
                .foregroundStyle(Theme.textPrimary)
                .shadow(color: Color(hex: 0x120E25).opacity(0.35), radius: 0, x: 0, y: 2)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
        }
        .rotationEffect(.degrees(-4), anchor: .leading)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .accessibilityAddTraits(.isHeader)
    }

    private func winnerRow(_ award: HofAward, index: Int) -> some View {
        let width: CGFloat = isYear ? 72 : 64
        return HStack(spacing: 14) {
            HofMedal(kind: award.kind,
                     number: HofFormat.medalNumber(award.kind, award.period, showYear: true),
                     width: width,
                     kickerSize: 9,
                     numberSize: isYear ? 16 : 20,
                     popDelay: 0.35 + Double(index) * 0.15,
                     shineDelay: 1.75 + Double(index) * 0.15)
            VStack(alignment: .leading, spacing: 3) {
                Text(award.kind.title.uppercased())
                    .font(Theme.Typography.Manrope.extraBold(size: 11, relativeTo: .caption2))
                    .tracking(1.4)
                    .foregroundStyle(award.kind.palette.label)
                Text(award.displayName)
                    .font(Theme.Typography.Manrope.extraBold(size: 16, relativeTo: .body))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(HofFormat.valueLine(award.kind, award.value))
                    .font(Theme.Typography.Manrope.semibold(size: 13, relativeTo: .footnote))
                    .foregroundStyle(Color(hex: 0xDCD3F5))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func monthRow(_ award: HofAward) -> some View {
        HStack(spacing: 12) {
            HofMiniBadge(kind: award.kind, width: 16)
            VStack(alignment: .leading, spacing: 1) {
                Text(award.kind.title.uppercased())
                    .font(Theme.Typography.Manrope.extraBold(size: 11, relativeTo: .caption2))
                    .tracking(1.4)
                    .foregroundStyle(Color(hex: 0xDCD3F5))
                Text(award.displayName)
                    .font(Theme.Typography.Manrope.extraBold(size: 16, relativeTo: .body))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(HofFormat.value(award.kind, award.value))
                .font(Theme.Typography.Manrope.semibold(size: 13, relativeTo: .footnote))
                .foregroundStyle(Color(hex: 0xDCD3F5))
        }
        .accessibilityElement(children: .combine)
    }
}

/// The small badge after a winner's name on their messages: tap → the
/// badge sheet. The hit area is 44 pt, the layout stays small.
struct HofNameBadge: View {
    let kind: HofKind
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HofMiniBadge(kind: kind, width: 14)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, -15)
        .padding(.vertical, -14)
        .accessibilityLabel(kind.title)
    }
}

/// What the badge sheet in the chat shows: whose badge.
struct HofBadgeTarget: Identifiable, Equatable {
    let userID: UUID
    let kind: HofKind
    var id: UUID { userID }
}

/// Tapping a badge in the chat (canvas "Chat: odznak"): for everyone the
/// winner's title, value and other badges; for the winner themself "To jsi
/// ty!" and the story.
struct HofBadgeSheet: View {
    let target: HofBadgeTarget
    let onOpenHallOfFame: () -> Void

    @ObservedObject private var account = AccountService.shared
    @ObservedObject private var story = HofStoryVideo.shared
    @ObservedObject private var loc = LocalizationManager.shared
    @State private var card: HofUserCard?
    @State private var isLoaded = false

    private var isSelf: Bool { target.userID == account.me?.userID }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let card, let win = mainWin(card) {
                    content(card, win: win)
                } else if isLoaded {
                    Text(L10n.hofLoadFailed)
                        .font(Theme.Typography.Copy.body)
                        .foregroundStyle(Theme.mutedText)
                        .padding(.top, 40)
                } else {
                    ProgressView().tint(.white).padding(.top, 60)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 28)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Theme.statsCardRaised.ignoresSafeArea())
        .presentationDetents([.fraction(0.75), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.statsCardRaised)
        .appTextSizeLimit()
        .task {
            card = try? await HallOfFameService.shared.userCard(target.userID)
            isLoaded = true
        }
        .onAppear {
            Analytics.shared.track(.hallOfFameBadgeOpened(source: "chat", own: isSelf))
        }
    }

    /// The win behind the badge shown next to the name (the newest of its kind).
    private func mainWin(_ card: HofUserCard) -> HofUserCard.Win? {
        card.wins.filter { $0.kind == target.kind }.max { $0.period < $1.period }
            ?? card.wins.min { $0.kind.badgeRank < $1.kind.badgeRank }
    }

    @ViewBuilder
    private func content(_ card: HofUserCard, win: HofUserCard.Win) -> some View {
        HofMedal(kind: win.kind, number: HofFormat.medalNumber(win.kind, win.period, showYear: true),
                 width: 104, kickerSize: 11, numberSize: 22, popDelay: 0.15, shineDelay: 1)
            .padding(.top, 6)

        let period = HofFormat.periodInSentence(win.kind, win.period)
        let value = HofFormat.valueSentence(win.kind, win.value)
        VStack(spacing: 4) {
            Text(HofFormat.title(win.kind, win.period).uppercased() + (win.kind.isYear ? "" : " \(win.period.year)"))
                .font(Theme.Typography.Manrope.extraBold(size: 11, relativeTo: .caption2))
                .tracking(1.4)
                .foregroundStyle(Theme.sunYellow)
            Text(isSelf ? L10n.hofThatsYou : (card.name ?? L10n.hofHiddenName))
                .font(Theme.Typography.Manrope.extraBold(size: 26, relativeTo: .title))
                .foregroundStyle(Theme.textPrimary)
            Text(isSelf ? L10n.hofCongratsBody(period, value) : L10n.hofBadgeSheetBody(period, value))
                .font(Theme.Typography.Manrope.medium(size: 15, relativeTo: .body))
                .foregroundStyle(Color(hex: 0xDCD3F5))
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)

        let counts = HofKind.allCases.compactMap { kind -> (HofKind, Int)? in
            let count = card.wins.filter { $0.kind == kind }.count
            return count == 0 || (kind == win.kind && count == 1) ? nil : (kind, count)
        }
        if !counts.isEmpty {
            VStack(spacing: 8) {
                ForEach(counts, id: \.0) { kind, count in
                    HStack(spacing: 12) {
                        HofMiniBadge(kind: kind, width: 24)
                        Text(kind.title)
                            .font(Theme.Typography.Manrope.bold(size: 15, relativeTo: .body))
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Text("×\(count)")
                            .font(Theme.Typography.Manrope.bold(size: 13, relativeTo: .footnote))
                            .foregroundStyle(Color(hex: 0xDCD3F5))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(kind.title), \(L10n.hofEarnedTimes(count))")
                }
            }
        }

        if isSelf, let name = account.me?.nickname {
            let content = HofStoryContent(kind: win.kind, period: win.period, name: name, value: win.value)
            HofStoryButton(title: L10n.hofSaveStory, isSaving: story.saving == content) {
                story.save(content, source: "chat")
            }
        } else {
            Text("\(win.kind.about) \(L10n.hofYourPlaceInStats)")
                .font(Theme.Typography.Manrope.medium(size: 13, relativeTo: .footnote))
                .foregroundStyle(Theme.mutedText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }

        Button(action: onOpenHallOfFame) {
            Text(L10n.hofTitle)
                .font(Theme.Typography.Manrope.bold(size: 15, relativeTo: .body))
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The home page's chat preview (canvas "Homepage: náhled chatu"): the card
/// as one row, a purple strip with a small gold hexagon, "Síň slávy" and
/// "Vítězové listopadu: a a b ›" ("ty" for the winner themself). Tapping
/// opens the chat at the card.
struct HofHomeRow: View {
    let announcement: HofAnnouncement
    let viewer: UUID?
    let onOpen: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    static let height: CGFloat = 48

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                HofMiniBadge(kind: announcement.headliners.first?.kind ?? .listenerMonth, width: 22, ring: true)
                (Text(L10n.hofTitle).font(Theme.Typography.Manrope.extraBold(size: 14, relativeTo: .subheadline)).foregroundColor(Theme.sunYellow)
                 + Text("  ") + Text(line).foregroundColor(Theme.textPrimary))
                    .font(Theme.Typography.Manrope.semibold(size: 14, relativeTo: .subheadline))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
            }
            .padding(.horizontal, 10)
            .frame(minHeight: Self.height)
            .background(Theme.brandPurple, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(y: shown || reduceMotion ? 0 : 8)
        .opacity(shown || reduceMotion ? 1 : 0)
        .onAppear {
            withAnimation(Motion.smoothOut(Motion.verySlow).delay(0.2)) { shown = true }
        }
        .accessibilityLabel("\(L10n.hofTitle): \(line)")
        .accessibilityHint(L10n.hofOpensAnnouncement)
    }

    /// "Vítězové listopadu: jazzova_sova a mirek_z_tabora"
    private var line: String {
        let names = announcement.headliners.map { $0.userID != nil && $0.userID == viewer ? L10n.hofYouLower : $0.displayName }
        let joined = names.count >= 2 ? L10n.hofTwoNames(names[0], names[1]) : (names.first ?? "")
        let title = announcement.hasYearHeadline
            ? L10n.hofWinnersOfYear(announcement.period.year)
            : L10n.hofWinnersOf(L10n.hofMonth(announcement.period.month, genitive: true))
        return "\(title): \(joined)"
    }
}
