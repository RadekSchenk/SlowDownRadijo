import SwiftUI

/// "Premiéra" or "Repríza" beside a show that repeats its episodes (1.8).
struct AiringTag: View {
    let airing: Airing

    var body: some View {
        Text(airing == .premiere ? L10n.airingPremiere : L10n.airingRerun)
            .font(Theme.Typography.Copy.microStrong)
            .foregroundStyle(airing == .premiere ? Theme.liveText : Theme.mutedText)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                airing == .premiere ? Theme.liveRed.opacity(0.16) : Theme.divider,
                in: RoundedRectangle(cornerRadius: Theme.Radius.badge, style: .continuous)
            )
    }
}

/// The show on air: "Repríza ze čtvrtka 24. 12." The day comes once the
/// songs heard confirm which episode it is (`NowPlayingViewModel.rerunOf`).
struct OnAirAiringLine: View {
    let airing: Airing
    let rerunOf: Date?

    var body: some View {
        HStack(spacing: 6) {
            AiringTag(airing: airing)
            if airing == .rerun, let rerunOf {
                Text(L10n.airingRerunFrom(rerunOf))
                    .font(Theme.Typography.Copy.caption)
                    .foregroundStyle(Theme.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("onair.airing")
    }
}
