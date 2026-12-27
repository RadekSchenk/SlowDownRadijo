import Foundation

enum VoiceMessageState: Equatable {
    case ready
    case recording
    case recorded(url: URL, duration: TimeInterval)
    case sending(url: URL, duration: TimeInterval)
    case sent
}

@MainActor
final class VoiceMessageViewModel: ObservableObject {
    @Published private(set) var state: VoiceMessageState = .ready
    @Published var permissionDeniedAlert = false
    @Published var uploadFailedAlert = false
    /// Optional, so the station can reply (1.8). Not shown to a registered
    /// listener with a known e-mail: theirs is used. Kept for the next message.
    @Published var email = ""

    /// A registered listener's e-mail, when the account has one.
    var accountEmail: String? { ReplyEmailField.accountEmail }

    /// Empty, or something that looks like an e-mail.
    var isEmailValid: Bool { ReplyEmailField.isValid(email) }

    let recorder: VoiceMessageRecorder
    private let radioPlayer: RadioPlayerService

    init(radioPlayer: RadioPlayerService, recorder: VoiceMessageRecorder? = nil) {
        self.radioPlayer = radioPlayer
        self.recorder = recorder ?? VoiceMessageRecorder()
        self.recorder.onMaxDurationReached = { [weak self] url, duration in
            self?.state = .recorded(url: url, duration: duration)
        }
        #if DEBUG
        // Screenshot tests: `-debugRecordedVoiceMessage YES` opens Vzkaz on
        // a 38-second recorded message (the CI simulator has no microphone).
        if UserDefaults.standard.bool(forKey: "debugRecordedVoiceMessage") {
            let levels: [Float] = [0.35, 0.7, 0.55, 0.9, 0.6, 0.8, 0.45, 0.95, 0.65, 0.5, 0.85, 0.4, 0.75]
            self.recorder.showDemoWaveform(levels + [Float](repeating: 0, count: VoiceMessageRecorder.waveformSegmentCount - levels.count))
            state = .recorded(url: FileManager.default.temporaryDirectory.appendingPathComponent("demo.m4a"), duration: 38)
        }
        #endif
    }

    var recordingURL: URL? {
        switch state {
        case .recorded(let url, _), .sending(let url, _): return url
        case .ready, .recording, .sent: return nil
        }
    }

    var recordingDuration: TimeInterval {
        switch state {
        case .recorded(_, let duration), .sending(_, let duration): return duration
        case .ready, .recording, .sent: return 0
        }
    }

    func startRecording() {
        Task {
            let granted = await recorder.requestPermissionIfNeeded()
            guard granted else {
                permissionDeniedAlert = true
                return
            }
            // Recording through the same shared audio session as the live
            // stream would either conflict or bleed radio audio into the
            // mic — pause playback first.
            radioPlayer.pause(reason: .voiceMessage)
            do {
                try recorder.startRecording()
                state = .recording
            } catch {
                state = .ready
            }
        }
    }

    func stopRecording() {
        guard let result = recorder.stopRecording() else { return }
        state = .recorded(url: result.url, duration: result.duration)
    }

    func cancelRecording() {
        if case .recording = state, let result = recorder.stopRecording() {
            recorder.discardRecording(at: result.url)
        }
        radioPlayer.reactivatePlaybackAudioSession()
        state = .ready
    }

    /// Out of the "recorded" step without sending: the recording is
    /// deleted and the tab is back where it started.
    func discardRecording() {
        guard case .recorded(let url, _) = state else { return }
        recorder.stopPlayback()
        recorder.discardRecording(at: url)
        radioPlayer.reactivatePlaybackAudioSession()
        state = .ready
    }

    func retry() {
        if let url = recordingURL {
            recorder.discardRecording(at: url)
        }
        startRecording()
    }

    func togglePlayback() {
        guard let url = recordingURL else { return }
        recorder.togglePlayback(url: url)
    }

    /// Uploads the recording to our relay endpoint (see
    /// `VoiceMessageUploadService`), which forwards it as an email — no
    /// system mail composer, no user-visible mail step.
    func submit() {
        guard case .recorded(let url, let duration) = state, isEmailValid else { return }
        recorder.stopPlayback()
        state = .sending(url: url, duration: duration)
        let typed = accountEmail == nil ? email.trimmingCharacters(in: .whitespacesAndNewlines) : ""
        let emailKind = accountEmail != nil ? "account" : (typed.isEmpty ? "none" : "typed")
        let signedIn: Bool = {
            if case .signedIn = AccountService.shared.state { return true }
            return false
        }()

        Task {
            // Only a registered listener's session: the server reads the
            // account's e-mail from it.
            var token: String?
            if signedIn {
                token = (try? await SupabaseSession.accessToken(creatingAnonymous: false)) ?? nil
            }
            do {
                try await VoiceMessageUploadService.upload(fileURL: url, email: typed.isEmpty ? nil : typed, accessToken: token)
                recorder.discardRecording(at: url)
                radioPlayer.reactivatePlaybackAudioSession()
                state = .sent
                Analytics.shared.track(.messageSent(success: true, seconds: Int(duration), email: emailKind))
                // "Hlasové vzkazy" on the Profil dashboard.
                Task { await AccountService.shared.countVoiceMessage() }
            } catch {
                Analytics.shared.track(.messageSent(success: false, seconds: Int(duration), email: emailKind))
                uploadFailedAlert = true
                state = .recorded(url: url, duration: duration)
            }
        }
    }

    func recordAnother() {
        state = .ready
    }
}
