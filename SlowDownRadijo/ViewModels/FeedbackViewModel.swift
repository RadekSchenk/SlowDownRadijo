import Foundation

enum FeedbackState: Equatable {
    case idle
    case sending
    case sent
    case failed
}

@MainActor
final class FeedbackViewModel: ObservableObject {
    @Published var message = ""
    /// Optional, so the station can ask about the details (1.5). Not shown
    /// to a registered listener with a known e-mail: theirs is used.
    @Published var email = ""

    /// A registered listener's e-mail, when the account has one.
    var accountEmail: String? {
        if case .signedIn(_, let email, _) = AccountService.shared.state, let email, !email.isEmpty { return email }
        return nil
    }

    private var isSignedIn: Bool {
        if case .signedIn = AccountService.shared.state { return true }
        return false
    }

    /// Empty, or something that looks like an e-mail.
    var isEmailValid: Bool {
        let text = email.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || Self.looksLikeEmail(text)
    }

    static func looksLikeEmail(_ text: String) -> Bool {
        text.count <= 254 && text.range(of: #"^[^\s@<>",;]+@[^\s@<>",;]+\.[^\s@<>",;]{2,}$"#, options: .regularExpression) != nil
    }
    @Published private(set) var state: FeedbackState = .idle

    private static let minLength = 3

    var canSubmit: Bool {
        message.trimmingCharacters(in: .whitespacesAndNewlines).count >= Self.minLength && state != .sending && isEmailValid
    }

    func submit() {
        guard canSubmit else { return }
        let text = message.trimmingCharacters(in: .whitespacesAndNewlines)
        let typed = accountEmail == nil ? email.trimmingCharacters(in: .whitespacesAndNewlines) : ""
        let emailKind = accountEmail != nil ? "account" : (typed.isEmpty ? "none" : "typed")
        state = .sending

        Task {
            // Only a registered listener's session: the server reads the
            // account's e-mail from it.
            var token: String?
            if isSignedIn {
                token = (try? await SupabaseSession.accessToken(creatingAnonymous: false)) ?? nil
            }
            do {
                try await FeedbackUploadService.send(message: text, email: typed.isEmpty ? nil : typed, accessToken: token)
                message = ""
                state = .sent
                Analytics.shared.track(.feedbackSent(success: true, email: emailKind))
            } catch {
                state = .failed
                Analytics.shared.track(.feedbackSent(success: false, email: emailKind))
            }
        }
    }

    /// Lets the user try again after a failure, or start a fresh message
    /// after a successful send (see `SettingsView`).
    func reset() {
        state = .idle
    }
}
