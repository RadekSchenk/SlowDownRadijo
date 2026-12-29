import Foundation

/// Saves the recognised songs to Supabase (`record_recognized_tracks`,
/// backend/supabase/sql/039_tracklist.sql). A song goes there from its second
/// match, and again with every next one, so the app knows it is still on.
actor Uploader {
    private static let base = URL(string: "https://toqoqrshyutyezoyxvlj.supabase.co/rest/v1/rpc/")!
    /// The same public key as in the apps; writing needs `key` on top.
    private static let publishableKey = "sb_publishable_KjKHzi03xlmnhNAnxD87oQ_6p-Qb1Su"
    /// Samples kept to tell a new play from one that goes on. Long enough
    /// to send what was missed while the network was down.
    private static let memory: TimeInterval = 6 * 3600

    private let key: String
    private var samples: [Sample]
    private var saved: [TrackRow] = []
    private var days = ScheduleStore.bundledDays
    private var fetchedAt = Date.distantPast

    init(key: String, samples: [Sample]) {
        self.key = key
        self.samples = samples
    }

    func add(_ sample: Sample) async {
        samples.append(sample)
        // Whole songs only: cutting one in half would give it a new start.
        let limit = Date().addingTimeInterval(-Self.memory)
        if let first = samples.first, first.at < limit.addingTimeInterval(-Self.memory) {
            // An hour more than is sent, so a song cut here is never sent.
            samples.removeAll { $0.at < limit.addingTimeInterval(-3600) }
        }
        if Date().timeIntervalSince(fetchedAt) > 15 * 60 {
            fetchedAt = Date()
            if let week = try? await WebScheduleService.fetch(catalog: ScheduleStore.catalog) { days = week }
        }
        let songs = Tracklist.songs(from: samples).filter { $0.start > limit }
        let rows = songs.compactMap { TrackRow($0, days: days) }
        let changed = rows.filter { !saved.contains($0) }.suffix(100)
        guard !changed.isEmpty else { return }
        do {
            try await send(Array(changed))
            saved = rows.filter { saved.contains($0) || changed.contains($0) }
        } catch {
            print("not saved, will try again:", error.localizedDescription)
        }
    }

    /// A call of one of the database's functions, with the public key.
    static func request(_ function: String, timeout: TimeInterval) -> URLRequest {
        var request = URLRequest(url: base.appendingPathComponent(function), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        request.setValue(publishableKey, forHTTPHeaderField: "apikey")
        return request
    }

    private struct Body: Encodable {
        let p_key: String
        let p_tracks: [TrackRow]
    }

    private func send(_ rows: [TrackRow]) async throws {
        var request = Self.request("record_recognized_tracks", timeout: 10)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        request.httpBody = try encoder.encode(Body(p_key: key, p_tracks: rows))
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw NSError(domain: "Supabase", code: (response as? HTTPURLResponse)?.statusCode ?? 0,
                          userInfo: [NSLocalizedDescriptionKey: String(decoding: data.prefix(300), as: UTF8.self)])
        }
    }
}
