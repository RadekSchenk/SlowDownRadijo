import SwiftUI

/// Profil → "Ocenění" (canvas "Profil: odznaky"): the four badges, with ×n
/// for those earned (1st places) and grey for the rest. A badge opens its
/// detail; "Síň slávy ›" the whole hall.
struct HofAwardsSection: View {
    @ObservedObject private var hof = HallOfFameService.shared
    @ObservedObject private var loc = LocalizationManager.shared

    static let kinds: [HofKind] = [.listenerMonth, .chatMonth, .listenerYear, .chatYear]

    var body: some View {
        if let mine = hof.mine {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.hofAwards)
                        .font(Theme.Typography.Manrope.extraBold(size: 16, relativeTo: .headline))
                        .foregroundStyle(Theme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    NavigationLink(value: ProfileView.Route.hallOfFame) {
                        Text("\(L10n.hofTitle) ›")
                            .font(Theme.Typography.Manrope.bold(size: 14, relativeTo: .subheadline))
                            .foregroundStyle(Theme.mutedText)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .simultaneousGesture(TapGesture().onEnded {
                        Analytics.shared.track(.hallOfFameOpened(source: "profile"))
                    })
                }
                HStack(alignment: .top, spacing: 6) {
                    ForEach(Self.kinds) { kind in
                        badge(kind, count: mine.wins(kind).count)
                    }
                }
            }
        }
    }

    private func badge(_ kind: HofKind, count: Int) -> some View {
        NavigationLink(value: ProfileView.Route.hofBadge(kind)) {
            VStack(spacing: 6) {
                HofMedalFace(kicker: kind.medalKicker, number: "#1", palette: count > 0 ? kind.palette : .locked,
                             width: 72, kickerSize: 8, numberSize: 17)
                    .overlay(alignment: .bottomTrailing) {
                        if count > 0 {
                            Text("×\(count)")
                                .font(.custom("ManropeExtraLight-ExtraBold", fixedSize: 12))
                                .foregroundStyle(Theme.textPrimary)
                                .padding(.horizontal, 6)
                                .frame(minWidth: 26, minHeight: 22)
                                .background(Theme.liveRed, in: Capsule())
                                .overlay(Capsule().strokeBorder(Theme.background, lineWidth: 2))
                                .offset(x: 4, y: -2)
                        }
                    }
                Text(kind.title)
                    .font(Theme.Typography.Manrope.bold(size: 12, relativeTo: .caption))
                    .foregroundStyle(count > 0 ? Theme.textPrimary : Color(hex: 0x8C82A8))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.title), \(count > 0 ? L10n.hofEarnedTimes(count) : L10n.hofNotYet)")
        .accessibilityAddTraits(.isButton)
    }
}

/// "Ukázat mě v Síni slávy" in Profil → Chat (signed in, with a nickname).
struct HofShowMeRow: View {
    @ObservedObject private var hof = HallOfFameService.shared
    @ObservedObject private var loc = LocalizationManager.shared

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.hofShowMe)
                    .font(Theme.Typography.Heading.item)
                    .foregroundStyle(Theme.textPrimary)
                Text(L10n.hofShowMeHint)
                    .font(Theme.Typography.Manrope.medium(size: 13, relativeTo: .footnote))
                    .foregroundStyle(Theme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle(L10n.hofShowMe, isOn: Binding(
                get: { !(hof.mine?.hidden ?? false) },
                set: { show in
                    Task {
                        do {
                            try await hof.setHidden(!show)
                        } catch let error as AccountError {
                            ToastCenter.shared.show(.init(systemImage: "exclamationmark.circle", message: error.userMessage))
                        } catch {}
                    }
                }
            ))
            .labelsHidden()
            .tint(Theme.liveRed)
            .disabled(hof.mine == nil)
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }
}

/// A badge from Profil (canvas "Detail odznaku"): the big hexagon, how often
/// it was earned, what it's for, the wins, the races for this month and
/// year, and for an earned badge the latest win's story.
struct HofBadgeDetailView: View {
    let kind: HofKind

    @ObservedObject private var hof = HallOfFameService.shared
    @ObservedObject private var story = HofStoryVideo.shared
    @ObservedObject private var account = AccountService.shared
    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let wins = hof.mine?.wins(kind) ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                BackHeaderView(title: L10n.hofAwards, onBack: { dismiss() })

                VStack(spacing: 12) {
                    HofMedal(kind: kind, number: "#1", width: 160, palette: wins.isEmpty ? .locked : kind.palette,
                             ringWidth: 2, kickerSize: 14, numberSize: 38,
                             popDelay: 0.1, shineDelay: wins.isEmpty ? nil : 1.0)
                    Text(kind.title)
                        .font(Theme.Typography.Manrope.extraBold(size: 26, relativeTo: .title))
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(wins.isEmpty ? L10n.hofNotYet : L10n.hofEarnedTimes(wins.count))
                        .font(Theme.Typography.Manrope.bold(size: 15, relativeTo: .subheadline))
                        .foregroundStyle(wins.isEmpty ? Theme.mutedText : kind.palette.fill)
                    Text(kind.about)
                        .font(Theme.Typography.Manrope.semibold(size: 14, relativeTo: .subheadline))
                        .foregroundStyle(Theme.mutedText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 12)

                if !wins.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(wins.enumerated()), id: \.offset) { index, win in
                            if index > 0 { ListDivider() }
                            HStack(spacing: 14) {
                                HofMiniBadge(kind: kind, width: 28)
                                Text(HofFormat.periodTitle(win.period, year: kind.isYear))
                                    .font(Theme.Typography.Manrope.extraBold(size: 16, relativeTo: .body))
                                    .foregroundStyle(Theme.textPrimary)
                                Spacer()
                                Text(HofFormat.value(kind, win.value))
                                    .font(Theme.Typography.Manrope.semibold(size: 14, relativeTo: .subheadline))
                                    .foregroundStyle(Theme.mutedText)
                            }
                            .padding(.vertical, 14)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 6)
                    .background(Theme.statsCardRaised, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }

                races

                if let latest = wins.first, let name = account.me?.nickname {
                    let content = HofStoryContent(kind: kind, period: latest.period, name: name, value: latest.value)
                    VStack(spacing: 8) {
                        HofStoryButton(
                            title: L10n.hofSaveStoryFor(HofFormat.periodInSentence(kind, latest.period)),
                            isSaving: story.saving == content
                        ) {
                            story.save(content, source: "profile")
                        }
                        Text(L10n.hofSaveStoryHint)
                            .font(Theme.Typography.Manrope.medium(size: 13, relativeTo: .footnote))
                            .foregroundStyle(Theme.mutedText)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 40)
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            Analytics.shared.track(.hallOfFameBadgeOpened(source: "profile", own: true))
        }
    }

    /// This month's and this year's race for the badge's subject.
    @ViewBuilder
    private var races: some View {
        if let mine = hof.mine, !mine.hidden, mine.eligible, let race = mine.race {
            if let month = race.month(listening: kind.isListening) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(HofFormat.periodTitle(race.month)) · \(L10n.hofSoFar)".uppercased())
                        .font(Theme.Typography.Manrope.bold(size: 12, relativeTo: .caption))
                        .tracking(0.8)
                        .foregroundStyle(kind.palette.fill)
                    Text([L10n.hofYouAre(month.rank), HofFormat.gapLine(month, listening: kind.isListening)].compactMap { $0 }.joined(separator: " "))
                        .font(Theme.Typography.Manrope.semibold(size: 14, relativeTo: .subheadline))
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.statsCardRaised, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityElement(children: .combine)
            }
            if kind.isListening || HofRules.hasChatYear(race.year.year), let year = race.year(listening: kind.isListening) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(L10n.hofYearPeriod(race.year.year).uppercased())
                            .font(Theme.Typography.Manrope.bold(size: 12, relativeTo: .caption))
                            .tracking(0.8)
                            .foregroundStyle(Theme.mutedText)
                        Spacer()
                        Text(HofFormat.value(kind, year.value))
                            .font(Theme.Typography.Manrope.semibold(size: 13, relativeTo: .footnote))
                            .foregroundStyle(Theme.mutedText)
                    }
                    HStack(spacing: 14) {
                        Text("#\(year.rank)")
                            .font(Theme.Typography.Manrope.extraBold(size: 32, relativeTo: .title))
                            .foregroundStyle(Theme.liveRed)
                        Text([HofFormat.gapLine(year, listening: kind.isListening), L10n.hofYearAnnounced].compactMap { $0 }.joined(separator: " "))
                            .font(Theme.Typography.Manrope.semibold(size: 14, relativeTo: .subheadline))
                            .foregroundStyle(Theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.statsCardRaised, lineWidth: 1))
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// The first time the app opens after a 1st place (canvas "Gratulace"):
/// once per award, remembered on the phone.
struct HofCongratsSheet: View {
    let content: HofStoryContent

    @ObservedObject private var story = HofStoryVideo.shared
    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HofMedal(kind: content.kind, number: HofFormat.medalNumber(content.kind, content.period, showYear: true),
                         width: 120, kickerSize: 12, numberSize: 28, popDelay: 0.3, shineDelay: 1.4, shineInterval: 5)
                    .padding(.top, 28)
                VStack(spacing: 2) {
                    Text(L10n.hofCongratulations(content.name).uppercased())
                        .font(Theme.Typography.Manrope.extraBold(size: 12, relativeTo: .caption))
                        .tracking(2)
                        .foregroundStyle(Theme.sunYellow)
                    Text(HofFormat.title(content.kind, content.period).uppercased())
                        .font(Theme.Typography.Manrope.extraBold(size: 30, relativeTo: .largeTitle))
                        .tracking(-0.5)
                        .foregroundStyle(Theme.textPrimary)
                        .minimumScaleFactor(0.6)
                }
                .multilineTextAlignment(.center)
                .rotationEffect(.degrees(-3))
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                Text(L10n.hofCongratsBody(HofFormat.periodInSentence(content.kind, content.period),
                                          HofFormat.valueSentence(content.kind, content.value)))
                    .font(Theme.Typography.Manrope.medium(size: 15, relativeTo: .body))
                    .foregroundStyle(Color(hex: 0xE4DDF7))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HofStoryButton(title: L10n.hofSaveStory, isSaving: story.saving == content) {
                    story.save(content, source: "congrats")
                }
                .padding(.top, 6)
                Text(L10n.hofSaveStoryHint)
                    .font(Theme.Typography.Manrope.medium(size: 13, relativeTo: .footnote))
                    .foregroundStyle(Color(hex: 0xDCD3F5))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button { dismiss() } label: {
                    Text(L10n.hofLater)
                        .font(Theme.Typography.Manrope.bold(size: 15, relativeTo: .body))
                        .foregroundStyle(Color(hex: 0xE4DDF7))
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Theme.brandPurple.ignoresSafeArea())
        .presentationDetents([.fraction(0.8), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.brandPurple)
        .appTextSizeLimit()
        .onAppear { HallOfFameService.shared.congratulated(content) }
    }
}
