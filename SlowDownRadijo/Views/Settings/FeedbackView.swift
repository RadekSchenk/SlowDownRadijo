import SwiftUI

/// Pushed from the hamburger menu, always last — an in-app feedback form
/// that relays to `jsem@radekschenk.cz` via the `send-feedback` Edge
/// Function. Styled like the Vzkaz tab (shared action buttons, muted
/// subtitle, header-pill surfaces).
struct FeedbackView: View {
    @StateObject private var feedbackViewModel = FeedbackViewModel()
    @Environment(\.dismiss) private var dismiss

    private static let successGreen = Theme.successGreen

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                BackHeaderView(title: L10n.settingsFeedbackTitle, onBack: { dismiss() })

                Text(L10n.settingsFeedbackIntro)
                    .font(Theme.Typography.Copy.body)
                    .foregroundStyle(Theme.mutedText)

                switch feedbackViewModel.state {
                case .idle, .sending, .failed:
                    VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                        feedbackForm
                        if feedbackViewModel.state == .failed {
                            Text(L10n.settingsFeedbackFailed)
                                .font(Theme.Typography.Manrope.semibold(size: 14, relativeTo: .footnote))
                                .foregroundStyle(Theme.statusError)
                        }
                    }
                    // Library P12 — error shake when sending fails.
                    .shake(when: feedbackViewModel.state == .failed)
                case .sent:
                    sentConfirmation
                }
            }
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.top, 20)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private var feedbackForm: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            ZStack(alignment: .topLeading) {
                if feedbackViewModel.message.isEmpty {
                    Text(L10n.settingsFeedbackPlaceholder)
                        .font(Theme.Typography.Copy.reading)
                        .foregroundStyle(Theme.subtleText)
                        .padding(.horizontal, 13)
                        .padding(.vertical, Theme.Spacing.md)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $feedbackViewModel.message)
                    .font(Theme.Typography.Copy.reading)
                    .foregroundStyle(Theme.textPrimary)
                    .tint(Theme.liveRed)
                    .scrollContentBackground(.hidden)
                    .padding(Theme.Spacing.sm)
                    .frame(minHeight: 160)
                    .disabled(feedbackViewModel.state == .sending)
            }
            .background(Theme.hairline(0.08), in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))

            emailSection

            PrimaryActionButton(
                title: feedbackViewModel.state == .sending ? L10n.settingsFeedbackSending : L10n.settingsFeedbackSend,
                systemImage: "paperplane.fill",
                isEnabled: feedbackViewModel.canSubmit,
                action: feedbackViewModel.submit
            )
        }
    }

    /// 1.5: an optional e-mail so we can ask about the details; a
    /// registered listener's account e-mail is used instead.
    @ViewBuilder
    private var emailSection: some View {
        if let accountEmail = feedbackViewModel.accountEmail {
            Label {
                Text(L10n.settingsFeedbackEmailAccount(accountEmail))
            } icon: {
                Image(systemName: "envelope")
            }
            .font(Theme.Typography.Copy.label)
            .foregroundStyle(Theme.mutedText)
        } else {
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                Text(L10n.settingsFeedbackEmailLabel)
                    .font(Theme.Typography.Copy.link)
                    .foregroundStyle(Theme.textPrimary)
                TextField("", text: $feedbackViewModel.email, prompt: Text(L10n.settingsFeedbackEmailPlaceholder).foregroundColor(Theme.subtleText))
                    .font(Theme.Typography.Copy.reading)
                    .foregroundStyle(Theme.textPrimary)
                    .tint(Theme.liveRed)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .disabled(feedbackViewModel.state == .sending)
                    .padding(.horizontal, 13)
                    .frame(height: 48)
                    .background(Theme.hairline(0.08), in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                    .accessibilityLabel(L10n.settingsFeedbackEmailLabel)
                if feedbackViewModel.isEmailValid {
                    Text(L10n.settingsFeedbackEmailHint)
                        .font(Theme.Typography.Copy.label)
                        .foregroundStyle(Theme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(L10n.settingsFeedbackEmailInvalid)
                        .font(Theme.Typography.Copy.label)
                        .foregroundStyle(Theme.statusError)
                }
            }
        }
    }

    private var sentConfirmation: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            // Library P10 — success check.
            SuccessCheck()

            // Same badge as the Vzkaz tab's "ODESLÁNO".
            HStack(spacing: Theme.Spacing.sm) {
                Circle()
                    .fill(Self.successGreen)
                    .frame(width: 10, height: 10)
                Text(L10n.sentBadge)
                    .font(Theme.Typography.Manrope.extraBold(size: 14))
                    .foregroundStyle(Self.successGreen)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Self.successGreen.opacity(0.15), in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))

            Text(L10n.settingsFeedbackSent)
                .font(Theme.Typography.Copy.link)
                .foregroundStyle(Theme.textPrimary)

            SecondaryActionButton(title: L10n.settingsFeedbackSendAnother) {
                feedbackViewModel.reset()
            }
        }
    }
}
