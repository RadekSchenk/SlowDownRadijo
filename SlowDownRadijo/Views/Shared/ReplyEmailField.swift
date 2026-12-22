import SwiftUI

/// An optional e-mail so the station can get back to the listener: Zpětná
/// vazba (1.5) and Vzkaz (1.8). A registered listener with an account
/// e-mail sees a line about it instead of the field.
struct ReplyEmailField: View {
    @Binding var email: String
    let accountEmail: String?
    /// Under the field while what's typed is empty or looks like an e-mail.
    let hint: String
    /// The line for a registered listener, given their account e-mail.
    let accountNote: (String) -> String
    var isDisabled = false

    var body: some View {
        if let accountEmail {
            Label {
                Text(accountNote(accountEmail))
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
                TextField("", text: $email, prompt: Text(L10n.settingsFeedbackEmailPlaceholder).foregroundColor(Theme.subtleText))
                    .font(Theme.Typography.Copy.reading)
                    .foregroundStyle(Theme.textPrimary)
                    .tint(Theme.liveRed)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .disabled(isDisabled)
                    .padding(.horizontal, 12)
                    .frame(height: 48)
                    .background(Theme.hairline(0.08), in: RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous))
                    .accessibilityLabel(L10n.settingsFeedbackEmailLabel)
                if Self.isValid(email) {
                    Text(hint)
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

    /// Empty, or something that looks like an e-mail.
    static func isValid(_ email: String) -> Bool {
        let text = email.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || looksLikeEmail(text)
    }

    static func looksLikeEmail(_ text: String) -> Bool {
        text.count <= 254 && text.range(of: #"^[^\s@<>",;]+@[^\s@<>",;]+\.[^\s@<>",;]{2,}$"#, options: .regularExpression) != nil
    }

    /// A registered listener's e-mail, when the account has one.
    @MainActor static var accountEmail: String? {
        if case .signedIn(_, let email, _) = AccountService.shared.state, let email, !email.isEmpty { return email }
        return nil
    }
}
