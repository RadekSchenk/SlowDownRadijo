import Foundation

/// Where the two live streams are (1.8.1), from the server
/// (045_stream_addresses.sql), so that moving the broadcast needs no new
/// version; until it answers, the addresses shipped with the app. As
/// `StreamAddresses.kt` on Android.
struct StreamAddresses: Codable, Equatable {
    let mp3: URL
    let aac: URL

    /// The addresses shipped with the app: the station's own domain.
    static let bundled = StreamAddresses(
        mp3: URL(string: "https://stream.slowdownradijo.cz/slowdown.mp3")!,
        aac: URL(string: "https://stream.slowdownradijo.cz/slowdown.aac")!
    )

    /// The addresses in use: the server's last ones, else the bundled ones.
    /// A radio already playing keeps its own; the next start takes these.
    static var shared: StreamAddresses { state.withLock { $0.addresses } }

    func url(of stream: LiveStream) -> URL { stream == .mp3 ? mp3 : aac }

    /// The address for a start after `attempt` failed ones. A wrong address
    /// on the server must not silence the radio: after three tries every
    /// other pair of attempts (3, 4, 7, 8, ...) goes to the bundled ones.
    static func url(of stream: LiveStream, attempt: Int, server: StreamAddresses = .shared) -> URL {
        let usesBundled = attempt >= 3 && ((attempt - 3) / 2) % 2 == 0
        return (usesBundled ? bundled : server).url(of: stream)
    }

    /// `nil` for an answer that can't be the addresses: both are needed, over HTTPS.
    static func parse(_ data: Data) -> StreamAddresses? {
        guard let addresses = try? JSONDecoder().decode(StreamAddresses.self, from: data),
              [addresses.mp3, addresses.aac].allSatisfy({ $0.scheme == "https" && !($0.host ?? "").isEmpty }) else { return nil }
        return addresses
    }

    private struct State {
        var addresses: StreamAddresses
        var fetchedAt = Date.distantPast
    }

    private static let state = LockedValue(State(addresses: cacheURL.flatMap { try? Data(contentsOf: $0) }.flatMap(parse) ?? bundled))

    private static var cacheURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("streams-web.json")
    }

    /// Asks the server, at most as often as the programme is asked for; on
    /// failure the addresses stay as they were.
    static func refresh() async {
        let isDue = state.withLock { state -> Bool in
            guard Date().timeIntervalSince(state.fetchedAt) > ScheduleStore.refreshInterval else { return false }
            state.fetchedAt = Date()
            return true
        }
        guard isDue else { return }
        guard let data = try? await TracklistService.streamAddresses(), let fetched = parse(data) else {
            // Offline: tried again in a minute, not in a quarter of an hour.
            state.withLock { $0.fetchedAt = Date().addingTimeInterval(60 - ScheduleStore.refreshInterval) }
            return
        }
        if let cacheURL { try? data.write(to: cacheURL, options: .atomic) }
        state.withLock { $0.addresses = fetched }
    }
}
