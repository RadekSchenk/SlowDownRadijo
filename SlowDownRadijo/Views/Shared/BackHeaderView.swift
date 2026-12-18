import SwiftUI

/// Back-navigation header for screens pushed inside the menu sheet (the app
/// hides the system nav bar everywhere): a header-pill back button + a
/// title at the home screen's 24pt section-heading scale.
struct BackHeaderView: View {
    let title: String
    let onBack: () -> Void
    /// A Mac page opened from the sidebar has nothing to go back to.
    @Environment(\.isMacRootPage) private var isMacRootPage

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            if !isMacRootPage {
                HeaderIconButton(systemName: "chevron.left", action: onBack)
                    .accessibilityIdentifier("header.back")
            }

            Text(title)
                .font(Theme.Typography.Heading.page)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)

            Spacer(minLength: 0)
        }
    }
}
