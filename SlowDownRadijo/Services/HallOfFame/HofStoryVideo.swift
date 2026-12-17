import AVFoundation
import Photos
import SwiftUI

/// The winner's story (`docs/hall-of-fame.md`): `HofStoryFrame` drawn frame
/// by frame (Core Graphics straight into the encoder's buffers) into a short vertical video (1080 × 1920, 30 fps, H.264, about
/// 6 s) and added to Photos. Add-only access: the app never reads the
/// library. No Instagram or Facebook integration; the listener adds the
/// video to their story themselves.
@MainActor
final class HofStoryVideo: ObservableObject {
    static let shared = HofStoryVideo()

    /// The story being saved now (the buttons show "Ukládám story…").
    @Published private(set) var saving: HofStoryContent?

    enum SaveError: Error { case noAccess, failed }

    static let fps: Int32 = 30
    static let pixelSize = CGSize(width: 1080, height: 1920)

    private init() {}

    /// Renders and saves, with the toasts; `source` for analytics
    /// (`congrats`, `profile`, `chat`).
    func save(_ content: HofStoryContent, source: String) {
        guard saving == nil else { return }
        saving = content
        ToastCenter.shared.show(.init(systemImage: "arrow.down.circle", message: L10n.hofStorySaving))
        Task {
            defer { saving = nil }
            do {
                try await Self.requestAccess()
                let url = try await Self.render(content)
                defer { try? FileManager.default.removeItem(at: url) }
                try await Self.addToPhotos(url)
                Analytics.shared.track(.hallOfFameStorySaved(kind: content.kind.rawValue, source: source))
                ToastCenter.shared.show(.init(systemImage: "checkmark.circle", message: L10n.hofStorySaved))
            } catch SaveError.noAccess {
                ToastCenter.shared.show(.init(systemImage: "exclamationmark.circle", message: L10n.hofStoryNoAccess,
                                              actionTitle: L10n.settingsTitle, action: Self.openSettings))
            } catch {
                ToastCenter.shared.show(.init(systemImage: "exclamationmark.circle", message: L10n.hofStorySaveFailed))
            }
        }
    }

    // MARK: - Photos

    private static func requestAccess() async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw SaveError.noAccess }
    }

    private static func addToPhotos(_ url: URL) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            let options = PHAssetResourceCreationOptions()
            options.shouldMoveFile = false
            request.addResource(with: .video, fileURL: url, options: options)
        }
    }

    private static func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Rendering

    /// Writes the video to a temporary file and returns it.
    static func render(_ content: HofStoryContent) async throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("slowdownradijo-story-\(UUID().uuidString).mp4")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: Int(pixelSize.width),
            AVVideoHeightKey: Int(pixelSize.height),
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 8_000_000,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoExpectedSourceFrameRateKey: Int(fps),
            ],
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: Int(pixelSize.width),
            kCVPixelBufferHeightKey as String: Int(pixelSize.height),
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
        ])
        guard writer.canAdd(input) else { throw SaveError.failed }
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? SaveError.failed }
        writer.startSession(atSourceTime: .zero)

        guard let story = HofStoryFrame(content) else { throw SaveError.failed }
        let frames = Int(HofStoryFrame.duration * Double(fps))
        for index in 0..<frames {
            let time = Double(index) / Double(fps)
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(for: .milliseconds(5))
            }
            guard let pool = adaptor.pixelBufferPool, let buffer = pixelBuffer(pool: pool, draw: { story.draw(at: time, in: $0) }) else {
                throw SaveError.failed
            }
            guard adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(index), timescale: fps)) else {
                throw writer.error ?? SaveError.failed
            }
            // Lets the screen breathe between frames.
            await Task.yield()
        }
        input.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? SaveError.failed }
        return url
    }

    /// One frame at 3× the design's 360 × 640.
    static func frameImage(_ content: HofStoryContent, time: Double) -> CGImage? {
        HofStoryFrame(content)?.image(at: time)
    }

    private static func pixelBuffer(pool: CVPixelBufferPool, draw: (CGContext) -> Void) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
        guard let buffer else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: Int(pixelSize.width),
            height: Int(pixelSize.height),
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return nil }
        draw(context)
        return buffer
    }
}
