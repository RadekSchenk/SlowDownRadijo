import SwiftUI

/// The Mac's sidebar (Figma "Mac/Sidebar", 12629:11): the logo, the pages
/// (⌘1–⌘5), the shows with the bell on ("Připomenu ti") and, at the
/// bottom, the listener with their profile and the settings. The chat
/// isn't here: it's always on the right. How to listen, About and
/// Feedback are in Nastavení ▸ Ostatní and the Help menu.
struct MacSidebar: View {
    let page: MacPage
    let select: (MacPage) -> Void

    @ObservedObject private var reminders = ShowReminderStore.shared
    @ObservedObject private var account = AccountService.shared
    @ObservedObject private var loc = LocalizationManager.shared

    static let width: CGFloat = 240

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Made at exactly this size (64 pt tall, 1x–3x): scaling the
            // big wordmark down at run time left it soft.
            Image("SidebarLogo")
                .padding(.leading, 26)
                // Room for the window's buttons above it.
                .padding(.top, 44)
                .padding(.bottom, 28)
                .accessibilityLabel("Slow Down Rádijo")

            VStack(spacing: 2) {
                item(.live)
                item(.program)
                item(.stats)
                item(.message)
                Rectangle()
                    .fill(Theme.hairline(0.08))
                    .frame(height: 1)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 12)
                item(.news)
            }
            .padding(.horizontal, 14)

            remindersSection
                .padding(.top, 28)

            Spacer(minLength: 16)

            footer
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

    // MARK: Pages

    private func item(_ target: MacPage) -> some View {
        let isSelected = page == target
        return Button {
            select(target)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: target.symbol)
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 22)
                    .foregroundStyle(isSelected ? Theme.liveRed : Theme.mutedText)
                Text(target.title)
                    .font(Theme.Typography.Manrope.bold(size: 14, relativeTo: .headline))
                    .foregroundStyle(isSelected ? Theme.textPrimary : Theme.mutedText)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .contentShape(Rectangle())
        }
        .buttonStyle(MacCardButtonStyle(cornerRadius: Theme.Radius.control, isSelected: isSelected))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("mac.page.\(target.rawValue)")
    }

    // MARK: Připomenu ti

    private var remindersSection: some View {
        let starts = Array(reminders.nextStarts().prefix(5))
        return VStack(alignment: .leading, spacing: 10) {
            MacKicker(text: L10n.macRemindersTitle)
                .padding(.horizontal, 26)

            if starts.isEmpty {
                Text(L10n.macRemindersHint)
                    .font(Theme.Typography.Manrope.medium(size: 12, relativeTo: .caption))
                    .foregroundStyle(Theme.lavender)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 26)
            } else {
                VStack(spacing: 2) {
                    ForEach(starts, id: \.show.id) { item in
                        Button {
                            select(.program)
                        } label: {
                            HStack(spacing: 10) {
                                MacShowImage(show: item.show, cornerRadius: 7)
                                    .frame(width: 32, height: 32)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.show.localizedName)
                                        .font(Theme.Typography.Manrope.bold(size: 13, relativeTo: .subheadline))
                                        .foregroundStyle(Theme.textPrimary)
                                        .lineLimit(1)
                                    Text(MacFormat.dayAndTime(item.start))
                                        .font(Theme.Typography.Manrope.semibold(size: 11, relativeTo: .caption))
                                        .foregroundStyle(Theme.lavender)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(MacCardButtonStyle(cornerRadius: Theme.Radius.control))
                    }
                }
                .padding(.horizontal, 14)
            }
        }
    }

    // MARK: The listener

    private var footer: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Theme.hairline(0.08))
                .frame(height: 1)

            HStack(spacing: 6) {
                Button {
                    select(.profile)
                } label: {
                    HStack(spacing: 10) {
                        avatar
                        VStack(alignment: .leading, spacing: 1) {
                            Text(account.me?.nickname ?? L10n.tabProfile)
                                .font(Theme.Typography.Manrope.extraBold(size: 13, relativeTo: .subheadline))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text(L10n.macMyProfile)
                                .font(Theme.Typography.Manrope.semibold(size: 11, relativeTo: .caption))
                                .foregroundStyle(Theme.lavender)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(Theme.Spacing.sm)
                    .contentShape(Rectangle())
                }
                .buttonStyle(MacCardButtonStyle(cornerRadius: Theme.Radius.control, isSelected: page == .profile))
                .accessibilityIdentifier("mac.page.profile")

                Button {
                    select(.settings)
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(page == .settings ? Theme.textPrimary : Theme.mutedText)
                        .frame(width: 40, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(MacCardButtonStyle(cornerRadius: Theme.Radius.control, isSelected: page == .settings))
                .accessibilityLabel(L10n.hubSettingsRow)
                .accessibilityIdentifier("mac.page.settings")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
        }
    }

    private var avatar: some View {
        ZStack {
            Circle().fill(Theme.brandPurple)
            if let initial = account.me?.nickname?.first {
                Text(String(initial).uppercased())
                    .font(Theme.Typography.Manrope.extraBold(size: 14))
                    .foregroundStyle(.white)
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.mutedText)
            }
        }
        .frame(width: 34, height: 34)
        .accessibilityHidden(true)
    }
}
