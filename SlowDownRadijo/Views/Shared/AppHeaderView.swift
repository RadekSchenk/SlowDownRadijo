import SwiftUI

/// Persistent masthead used at the top of every tab (Figma "app-header",
/// node 12341:1628): the Menu pill on the left and the ON-AIR badge on the
/// right — replacing the native navigation bar title across the whole app
/// (see `RootTabView`, which hides the system nav bar). The brand mark is
/// no longer part of it: the home page carries it, between these two.
///
/// "Menu" opens `HubView` as a sheet — settings, news, notifications,
/// feedback and the language switch, rather than surfacing every control
/// directly here.
struct AppHeaderView: View {
    /// Every tab puts the header this far below the true top edge of the
    /// screen (Figma: the 40pt status bar), not at the system safe-area
    /// inset, so it sits at the same height on every tab.
    static let topInset: CGFloat = 40
    /// 34pt pills with 16pt above and below (Figma "app-header").
    static let height: CGFloat = 66

    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.isHostedShowOnAir) private var isHostedShowOnAir
    @State private var isShowingHub = false

    var body: some View {
        // The Mac has a sidebar and a menu bar instead (docs/mac.md): only
        // the room above the page's title stays.
        if Platform.isMac {
            Color.clear.frame(height: 32)
        } else {
            header
        }
    }

    private var header: some View {
        HStack(spacing: Theme.Spacing.sm) {
            menuButton
            Spacer(minLength: 0)
            // Only with a host on air (see `isHostedShowOnAir`).
            if isHostedShowOnAir {
                OnAirBadge(isFilled: false)
            }
        }
        // Keeps the header's height when the badge is away.
        .frame(minHeight: Self.height - 2 * Theme.Spacing.md)
        // Matches the Figma "app-header" frame's own auto-layout padding
        // (20 horizontal — already provided by every tab root's own outer
        // inset, so not repeated here — and 16 vertical).
        .padding(.vertical, Theme.Spacing.md)
        .sheet(isPresented: $isShowingHub) {
            HubView()
                .appTextSizeLimit()
                .macLargeSheet()
        }
    }

    private var menuButton: some View {
        Button {
            isShowingHub = true
        } label: {
            HStack(spacing: 6) {
                hamburger
                Text(L10n.hubTitle.uppercased())
                    .font(Theme.Typography.Manrope.extraBold(size: 13, relativeTo: .caption))
                    .foregroundStyle(Theme.textPrimary)
            }
            .padding(.leading, 12)
            .padding(.trailing, 10)
            .padding(.vertical, Theme.Spacing.sm)
            // No pill behind it any more (Figma); the padding stays as
            // the tap area.
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.hubTitle)
    }

    /// Three 14 × 2 lines, 2pt apart.
    private var hamburger: some View {
        VStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 1)
                    .fill(Theme.textPrimary)
                    .frame(width: 14, height: 2)
            }
        }
        .accessibilityHidden(true)
    }
}
