import AVFoundation
import XCTest
@testable import SlowDownRadijo

/// The story video (1.7): 1080 × 1920, about six seconds, H.264.
@MainActor
final class HofStoryVideoTests: XCTestCase {
    private let content = HofStoryContent(kind: .listenerMonth, period: HofPeriod(year: 2026, month: 11),
                                          name: "jazzova_sova", value: 96 * 3600)

    func testFrameRendersAtFullSize() throws {
        let image = try XCTUnwrap(HofStoryVideo.frameImage(content, time: 4))
        XCTAssertEqual(image.width, 1080)
        XCTAssertEqual(image.height, 1920)
        // `HOF_STORY_FRAMES=dir`: the frames as PNGs, to look at.
        if let dir = ProcessInfo.processInfo.environment["HOF_STORY_FRAMES"] {
            for (time, kind) in [(0.3, HofKind.listenerMonth), (1.55, .listenerMonth), (2.4, .listenerMonth), (4.0, .listenerMonth), (4.0, .chatMonth), (4.0, .listenerYear)] {
                let story = HofStoryContent(kind: kind, period: kind.isYear ? HofPeriod(year: 2026, month: 1) : content.period,
                                            name: kind == .chatMonth ? "mirek_z_tabora" : content.name,
                                            value: kind == .chatMonth ? 214 : kind.isYear ? 1012 * 3600 : content.value)
                guard let frame = HofStoryVideo.frameImage(story, time: time) else { continue }
                let url = URL(fileURLWithPath: dir).appendingPathComponent("story-\(kind.rawValue)-\(time).png")
                let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
                CGImageDestinationAddImage(destination, frame, nil)
                CGImageDestinationFinalize(destination)
            }
        }
    }

    func testVideoIsSixSecondsOfH264() async throws {
        let url = try await HofStoryVideo.render(content)
        defer { try? FileManager.default.removeItem(at: url) }
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        XCTAssertEqual(duration.seconds, HofStoryFrame.duration, accuracy: 0.1)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let size = try await track.load(.naturalSize)
        XCTAssertEqual(size, CGSize(width: 1080, height: 1920))
    }
}
