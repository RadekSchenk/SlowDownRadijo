import Foundation

enum FeedbackUploadError: LocalizedError {
    case server(String)
    case transport

    var errorDescription: String? {
        switch self {
        case .server(let message): return message
        case .transport: return "Network error"
        }
    }
}

/// Sends an in-app feedback message to the `send-feedback` Supabase Edge
/// Function, which relays it as an email via Resend — mirrors
/// `VoiceMessageUploadService`. Deployed with `--no-verify-jwt`, the Resend
/// key stays server-side; a registered listener's session goes along only
/// so the server can reply to the account's e-mail.
enum FeedbackUploadService {
    static let endpoint = URL(string: "https://toqoqrshyutyezoyxvlj.supabase.co/functions/v1/send-feedback")!

    /// `email`: typed in the form (optional). `accessToken`: a registered
    /// listener's session, so the server can use the account's e-mail (1.5).
    static func send(message: String, email: String? = nil, accessToken: String? = nil) async throws {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let accessToken {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONEncoder().encode(Payload(message: message, device: .current(), email: email))

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw FeedbackUploadError.transport
        }

        guard let httpResponse = response as? HTTPURLResponse, (200..<300).contains(httpResponse.statusCode) else {
            let serverMessage = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error
            throw FeedbackUploadError.server(serverMessage ?? "Server error")
        }
    }

    private struct Payload: Encodable {
        let message: String
        let device: DeviceInfo
        let email: String?
    }

    private struct ErrorBody: Decodable {
        let error: String
    }
}
