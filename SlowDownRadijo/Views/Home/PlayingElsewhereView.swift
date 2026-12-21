import SwiftUI

/// "Hraje na tvém Macu · Pustit tady" (1.6): another device of the account
/// plays, this one doesn't (`ListeningDevicesService`). "Pustit tady" moves
/// the radio here; the other device goes quiet by itself.
struct PlayingElsewhereView: View {
    @ObservedObject var devices = ListeningDevicesService.shared
    @ObservedObject var player: RadioPlayerService
    /// The Mac's player bar: one line, smaller.
    var compact = false

    @ObservedObject private var loc = LocalizationManager.shared

    var body: some View {
        if let device = devices.otherPlaying, !isPlayingHere {
            HStack(spacing: compact ? 8 : 10) {
                Image(systemName: Self.symbol(for: device.kind))
                    .font(.system(size: compact ? 12 : 14, weight: .semibold))
                    .foregroundStyle(Theme.liveRed)
                    .symbolEffect(.pulse, options: .repeating)
                    .accessibilityHidden(true)
                Text(Self.label(for: device.kind))
                    .font(compact ? Theme.Typography.Copy.captionStrong : Theme.Typography.Copy.labelBold)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .fixedSize(horizontal: compact, vertical: false)
                if !compact { Spacer(minLength: 4) }
                Button {
                    player.play(trigger: .handoff)
                } label: {
                    Text(L10n.listenHere)
                        .font(compact ? Theme.Typography.Copy.microStrong : Theme.Typography.Copy.captionStrong)
                        .foregroundStyle(.white)
                        .padding(.horizontal, compact ? 10 : 12)
                        .frame(height: compact ? 24 : 28)
                        .background(Theme.liveRed, in: Capsule())
                        .fixedSize()
                }
                .buttonStyle(.plain)
                .accessibilityHint(L10n.listenHereHint)
                .accessibilityIdentifier("player.listenHere")
            }
            .padding(.leading, compact ? 10 : 14)
            .padding(.trailing, compact ? 4 : 6)
            .padding(.vertical, compact ? 4 : 6)
            .background(Theme.hairline(0.08), in: Capsule())
            .accessibilityElement(children: .combine)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
    }

    private var isPlayingHere: Bool {
        player.state == .playing || player.state == .connecting
    }

    static func symbol(for kind: String) -> String {
        switch kind {
        case "mac": return "laptopcomputer"
        case "ipad", "android_tablet": return "ipad"
        default: return "iphone"
        }
    }

    static func label(for kind: String) -> String {
        switch kind {
        case "iphone": return L10n.listeningOnIPhone
        case "ipad": return L10n.listeningOnIPad
        case "mac": return L10n.listeningOnMac
        case "android_phone": return L10n.listeningOnAndroidPhone
        case "android_tablet": return L10n.listeningOnAndroidTablet
        default: return L10n.listeningOnOtherDevice
        }
    }
}
