import SwiftUI

/// The Mac's navigation (docs/mac.md): the iPhone's bottom tab bar turned
/// into a sidebar — the logo, the four pages (⌘1–⌘4 in the menu bar) and,
/// at the bottom, what's on air with play/pause, so the radio can be
/// stopped from any page.
struct MacSidebar: View {
    let selectedTab: Int
    @ObservedObject var nowPlaying: NowPlayingViewModel
    @ObservedObject var player: RadioPlayerService
    let select: (Int) -> Void

    static let width: CGFloat = 248

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // No logo here: every page's header has it. Room for the
            // window's buttons, which sit over the sidebar.
            VStack(spacing: 4) {
                ForEach(AppPage.ordered, id: \.self) { page in
                    item(page)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 52)

            Spacer(minLength: 24)

            nowPlayingCard
                .padding(12)
        }
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
        .background(Theme.tabBarBackground)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Theme.hairline(0.08))
                .frame(width: 1)
        }
    }

    private func item(_ page: AppPage) -> some View {
        let isSelected = selectedTab == page.rawValue
        return Button {
            select(page.rawValue)
        } label: {
            HStack(spacing: 14) {
                Image(page.icon)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
                Text(page.title)
                    .font(Theme.Typography.Manrope.bold(size: 15, relativeTo: .headline))
                Spacer(minLength: 0)
            }
            .foregroundStyle(isSelected ? Theme.textPrimary : Theme.tabBarUnselected)
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? Theme.liveRed : Color.clear)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(MacSidebarButtonStyle(isSelected: isSelected))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("tab.\(page.rawValue)")
    }

    /// What's on air, with play/pause.
    private var nowPlayingCard: some View {
        HStack(spacing: 12) {
            Group {
                if let artwork = nowPlaying.showArtwork {
                    Image(uiImage: artwork).resizable().scaledToFill()
                } else {
                    Image("BrandLogo").resizable().scaledToFit().padding(8)
                        .background(Theme.brandPurple)
                }
            }
            .frame(width: 48, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(nowPlaying.showName)
                    .font(Theme.Typography.Manrope.extraBold(size: 14, relativeTo: .subheadline))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(nowPlaying.displayTitle)
                    .font(Theme.Typography.Manrope.semibold(size: 12, relativeTo: .caption))
                    .foregroundStyle(Theme.mutedText)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                player.togglePlayPause()
            } label: {
                ZStack {
                    Circle().fill(Theme.liveRed)
                    if player.state == .connecting {
                        ProgressView().tint(.white).controlSize(.small)
                    } else {
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .offset(x: isPlaying ? 0 : 1)
                    }
                }
                .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlaying ? L10n.pauseRadio : L10n.playRadio)
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.statsCardRaised)
        }
    }

    private var isPlaying: Bool { player.state == .playing }
}

/// The sidebar row's hover highlight (a pointer, not a finger).
private struct MacSidebarButtonStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        Row(label: configuration.label, isPressed: configuration.isPressed, isSelected: isSelected)
    }

    private struct Row: View {
        let label: Configuration.Label
        let isPressed: Bool
        let isSelected: Bool
        @State private var isHovered = false

        var body: some View {
            label
                .background {
                    if !isSelected && (isHovered || isPressed) {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Theme.hairline(isPressed ? 0.10 : 0.06))
                    }
                }
                .onHover { isHovered = $0 }
        }
    }
}
