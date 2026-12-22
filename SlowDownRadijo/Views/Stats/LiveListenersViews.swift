import SwiftUI

/// "Právě poslouchá" at the top of Statistiky (1.8): how many people listen
/// in the apps now, by platform, and the whole station. Nothing at all for
/// anyone but admins and the superadmin; the yellow dashed edge and the
/// "Vidí jen admini" label tell them so.
struct LiveListenersCard: View {
    @ObservedObject private var account = AccountService.shared
    @ObservedObject private var live = LiveListeners.shared
    @ObservedObject private var loc = LocalizationManager.shared

    var body: some View {
        if LiveListeners.canSee(account.me) {
            card(live.snapshot)
        }
    }

    private func card(_ now: LiveListeners.Snapshot?) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
        return VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Spacing.sm) {
                    title
                    Spacer(minLength: Theme.Spacing.sm)
                    AdminsOnlyLabel()
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    title
                    AdminsOnlyLabel()
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.sm) {
                PopNumberText(text: now.map { "\($0.total)" } ?? "–", font: Theme.Typography.Numeral.display, color: Theme.textPrimary)
                Text(L10n.liveListenersPeople(now?.total ?? 0))
                    .font(Theme.Typography.Copy.body)
                    .foregroundStyle(Theme.mutedText)
            }
            .accessibilityElement(children: .combine)
            HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                platform(now?.ios, L10n.liveListenersApple)
                platform(now?.android, "Android")
                platform(now?.mac, "Mac")
            }
            .padding(.vertical, 12)
            .overlay {
                VStack {
                    Rectangle().fill(Theme.hairline(0.08)).frame(height: 1)
                    Spacer()
                    Rectangle().fill(Theme.hairline(0.08)).frame(height: 1)
                }
            }
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                if let station = now?.station, let at = now?.stationAt {
                    Text(L10n.liveListenersStation("\(station)", Self.time.string(from: at)))
                        .font(Theme.Typography.Copy.label)
                        .foregroundStyle(Theme.textPrimary)
                }
                Text(L10n.liveListenersNote)
                    .font(Theme.Typography.Copy.caption)
                    .foregroundStyle(Theme.mutedText)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.statsCardRaised, in: shape)
        .overlay(shape.strokeBorder(Theme.sunYellow.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
        .accessibilityIdentifier("stats.liveListeners")
    }

    private var title: some View {
        HStack(spacing: Theme.Spacing.sm) {
            ListeningDot()
            Text(L10n.liveListenersTitle)
                .font(Theme.Typography.Copy.leadStrong)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
        }
    }

    private func platform(_ count: Int?, _ name: String) -> some View {
        VStack(spacing: 2) {
            Text(count.map { "\($0)" } ?? "–")
                .font(Theme.Typography.Copy.leadStrong)
                .foregroundStyle(Theme.textPrimary)
            Text(name)
                .font(Theme.Typography.Copy.caption)
                .foregroundStyle(Theme.mutedText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private static let time: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "H:mm"
        return formatter
    }()
}

/// The yellow "Vidí jen admini" with a lock.
private struct AdminsOnlyLabel: View {
    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            Image(systemName: "lock.fill")
                .imageScale(.small)
            Text(L10n.liveListenersAdminsOnly)
                .lineLimit(1)
        }
        .font(Theme.Typography.Copy.captionStrong)
        .foregroundStyle(Theme.background)
        .padding(.horizontal, 10)
        .padding(.vertical, Theme.Spacing.xs)
        .background(Theme.sunYellow, in: Capsule())
        .fixedSize()
    }
}

/// The same number on the home page, small, with the admins' yellow lock;
/// opens Statistiky. Nothing for anyone else.
struct LiveListenersChip: View {
    let onOpen: () -> Void
    /// Beside the Mac's "Právě vysíláme" (`MacLivePill`): its size and type.
    var matchesLivePill = false
    @ObservedObject private var account = AccountService.shared
    @ObservedObject private var live = LiveListeners.shared

    var body: some View {
        if LiveListeners.canSee(account.me), let now = live.snapshot {
            Button(action: onOpen) {
                HStack(spacing: matchesLivePill ? Theme.Spacing.xs : 6) {
                    Image(systemName: "lock.fill")
                        .imageScale(.small)
                        .foregroundStyle(Theme.sunYellow)
                    Text("\(now.total)")
                        .foregroundStyle(Theme.textPrimary)
                        .monospacedDigit()
                }
                .font(matchesLivePill ? Theme.Typography.Copy.microStrong : Theme.Typography.Copy.labelStrong)
                .padding(.horizontal, matchesLivePill ? Theme.Spacing.sm : 12)
                .padding(.vertical, matchesLivePill ? Theme.Spacing.xs : 6)
                .fixedSize()
                .background(Theme.hairline(0.12), in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(L10n.liveListenersTitle): \(now.total) \(L10n.liveListenersPeople(now.total)). \(L10n.liveListenersAdminsOnly)")
            .accessibilityHint(L10n.liveListenersOpenHint)
            .accessibilityIdentifier("home.liveListeners")
        }
    }
}
