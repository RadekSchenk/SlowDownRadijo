import AVFoundation

/// Keeps the last seconds of the live MP3 stream and reconnects when it drops.
final class StreamBuffer: NSObject, URLSessionDataDelegate {
    /// Where the stream is when the server doesn't say (`address()`).
    private static let url = URL(string: "https://stream.slowdownradijo.cz/slowdown.mp3")!
    private static let capacity = 600_000 // ~30 s at 160 kbit/s

    private let lock = NSLock()
    private var bytes = Data()
    private var lastData = Date.distantPast
    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 7 * 24 * 3600
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    func start() {
        Task {
            var request = URLRequest(url: await Self.address())
            request.setValue("Mozilla/5.0 (Macintosh)", forHTTPHeaderField: "User-Agent")
            session.dataTask(with: request).resume()
        }
    }

    /// The MP3 stream's address as the apps get it (045_stream_addresses.sql),
    /// asked for at every connection: moving the broadcast needs no new build.
    private static func address() async -> URL {
        struct Addresses: Decodable { let mp3: URL }
        guard let (data, _) = try? await URLSession.shared.data(for: Uploader.request("stream_addresses", timeout: 10)),
              let mp3 = try? JSONDecoder().decode(Addresses.self, from: data).mp3, mp3.scheme == "https" else { return url }
        return mp3
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        let ok = (response as? HTTPURLResponse)?.statusCode == 200
        completionHandler(ok ? .allow : .cancel)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.withLock {
            bytes.append(data)
            if bytes.count > Self.capacity { bytes = Data(bytes.suffix(Self.capacity)) }
            lastData = Date()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        lock.withLock { bytes.removeAll() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 5) { self.start() }
    }

    /// The last `seconds` of sound; `nil` while there isn't enough of it.
    func latest(seconds: Double) throws -> AVAudioPCMBuffer? {
        let (data, last) = lock.withLock { (bytes, lastData) }
        guard Date().timeIntervalSince(last) < 10, !data.isEmpty else { return nil }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("tracklist-\(UUID().uuidString).mp3")
        defer { try? FileManager.default.removeItem(at: file) }
        try data.write(to: file)
        return try Self.tail(of: file, seconds: seconds)
    }

    /// The last `seconds` of a sound file; `nil` when it's shorter.
    static func tail(of file: URL, seconds: Double) throws -> AVAudioPCMBuffer? {
        let audio = try AVAudioFile(forReading: file)
        let format = audio.processingFormat
        let wanted = AVAudioFramePosition(seconds * format.sampleRate)
        guard audio.length >= wanted,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(wanted))
        else { return nil }
        audio.framePosition = audio.length - wanted
        try audio.read(into: buffer, frameCount: AVAudioFrameCount(wanted))
        return buffer
    }
}
