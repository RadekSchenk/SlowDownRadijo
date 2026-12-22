import AVFoundation
import Foundation
import ShazamKit

// listen <log.jsonl> [minutes]        recognises the live stream into a log
// run <log.jsonl> <key file>          the same without end, and saves the songs to Supabase
// report <log.jsonl>                  songs and success rate by show
// rows <log.jsonl>                    the songs as rows for the database (JSON)
// match <file>                        recognises one recording (checks the whole path)
// selftest

let encoder = JSONEncoder()
encoder.dateEncodingStrategy = .iso8601
let decoder = JSONDecoder()
decoder.dateDecodingStrategy = .iso8601
setvbuf(stdout, nil, _IOLBF, 0)

/// "com.apple.ShazamCore 102 < AMSErrorDomain 306 HTTP 401": Apple's reason
/// is in the underlying errors. 401 = the App ID has no ShazamKit.
func describe(_ error: Error) -> String {
    var parts: [String] = []
    var current: NSError? = error as NSError
    while let error = current {
        let status = error.userInfo["AMSStatusCode"].map { " HTTP \($0)" } ?? ""
        parts.append("\(error.domain) \(error.code)\(status)")
        current = error.userInfo[NSUnderlyingErrorKey] as? NSError
    }
    return parts.joined(separator: " < ")
}

func recognise(with session: SHSession, sound: () throws -> AVAudioPCMBuffer?) async -> Sample {
    let now = Date()
    do {
        guard let sound = try sound() else {
            return Sample(at: now, status: .error, error: "no sound")
        }
        let generator = SHSignatureGenerator()
        try generator.append(sound, at: nil)
        switch await session.result(from: generator.signature()) {
        case .match(let match):
            guard let item = match.mediaItems.first else { return Sample(at: now, status: .noMatch) }
            return Sample(at: now, status: .match, artist: item.artist, title: item.title,
                          isrc: item.isrc, artworkURL: item.artworkURL,
                          appleMusicURL: item.appleMusicURL, offset: item.matchOffset)
        case .noMatch:
            return Sample(at: now, status: .noMatch)
        case .error(let error, _):
            return Sample(at: now, status: .error, error: describe(error))
        @unknown default:
            return Sample(at: now, status: .error, error: "unknown result")
        }
    } catch {
        return Sample(at: now, status: .error, error: error.localizedDescription)
    }
}

func listen(log path: String, minutes: Double, heard: (Sample) async -> Void = { _ in }) async throws {
    if !FileManager.default.fileExists(atPath: path) { FileManager.default.createFile(atPath: path, contents: nil) }
    let file = try FileHandle(forWritingTo: URL(fileURLWithPath: path))
    let stream = StreamBuffer()
    let session = SHSession()
    let end = Date().addingTimeInterval(minutes * 60)
    stream.start()
    try await Task.sleep(for: .seconds(14))
    while Date() < end {
        let sample = await recognise(with: session) { try stream.latest(seconds: 11) }
        try file.seekToEnd()
        try file.write(contentsOf: encoder.encode(sample) + Data("\n".utf8))
        print(sample.at.formatted(date: .omitted, time: .standard), sample.status.rawValue,
              sample.artist ?? "", "–", sample.title ?? sample.error ?? "")
        await heard(sample)
        try await Task.sleep(for: .seconds(15))
    }
}

func readLog(_ path: String) throws -> [Sample] {
    try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n")
        .compactMap { try? decoder.decode(Sample.self, from: Data($0.utf8)) }
}

func run(log path: String, keyFile: String) async throws {
    let key = try String(contentsOfFile: keyFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
    // The Mac must not go to sleep while it listens.
    let activity = ProcessInfo.processInfo.beginActivity(options: [.idleSystemSleepDisabled, .userInitiated],
                                                         reason: "Tracklist listens to the radio")
    defer { ProcessInfo.processInfo.endActivity(activity) }
    let uploader = Uploader(key: key, samples: (try? readLog(path)) ?? [])
    try await listen(log: path, minutes: .infinity) { await uploader.add($0) }
}

func report(log path: String) throws {
    let samples = try readLog(path)
    let days = ScheduleStore.bundledDays
    let songs = Tracklist.songs(from: samples)
    let byShow = Dictionary(grouping: samples) { Broadcast.at($0.at, in: days)?.start ?? .distantPast }
    for (start, samples) in byShow.sorted(by: { $0.key < $1.key }) {
        let heard = samples.filter { $0.status != .error }
        let matched = heard.filter { $0.status == .match }.count
        let percent = heard.isEmpty ? 0 : matched * 100 / heard.count
        let broadcast = Broadcast.at(start, in: days)
        print("\n\(start.formatted(date: .numeric, time: .shortened)) \(broadcast?.show.name ?? "?"): \(percent) % (\(matched)/\(heard.count)), chyb \(samples.count - heard.count)")
        for song in songs where Broadcast.at(song.start, in: days)?.start == start {
            print("  \(song.start.formatted(date: .omitted, time: .shortened))  \(song.artist) – \(song.title)  (\(song.matches)×)")
        }
    }
}

func selftest() {
    let zero = Date(timeIntervalSince1970: 1_798_000_000)
    func hit(_ seconds: Double, _ title: String) -> Sample {
        Sample(at: zero.addingTimeInterval(seconds), status: .match, artist: "A", title: title)
    }
    // A hidden stretch stays one play, a lone match is dropped, a blend
    // keeps both songs, and a later repeat is a new play.
    let songs = Tracklist.songs(from: [hit(0, "One"), hit(15, "One"), hit(30, "Wrong"), hit(120, "one"),
                                       hit(135, "Two"), hit(150, "One"), hit(165, "Two"),
                                       hit(900, "One"), hit(915, "One")])
    precondition(songs.map(\.title) == ["One", "Two", "One"], "\(songs)")
    precondition(songs[0].matches == 4 && songs[0].start == zero)
    func show(_ id: String, _ start: String, _ end: String) -> Show {
        Show(id: id, name: id, start: start, end: end, imageURL: nil)
    }
    let days = [ScheduleDay(weekday: 2, dayName: "", shows: [show("a", "13:00", "14:00"), show("b", "22:00", "00:00")])]
    let monday = ISO8601DateFormatter().date(from: "2026-12-21T12:59:50Z")!
    precondition(Broadcast.at(monday, in: days)?.show.id == "a")
    precondition(Broadcast.at(monday.addingTimeInterval(10), in: days) == nil)
    // To midnight, and a song that started in a show stays with it.
    let late = ISO8601DateFormatter().date(from: "2026-12-21T22:59:00Z")!
    let row = TrackRow(PlayedSong(artist: "A", title: "T", start: late, lastHeard: late.addingTimeInterval(200), matches: 3), days: days)
    precondition(row?.show_id == "b" && row?.ends_at == late.addingTimeInterval(60))
    print("selftest OK")
}

let arguments = CommandLine.arguments
switch arguments.count > 1 ? arguments[1] : "" {
case "listen" where arguments.count > 2:
    try await listen(log: arguments[2], minutes: arguments.count > 3 ? Double(arguments[3]) ?? .infinity : .infinity)
case "run" where arguments.count > 3:
    try await run(log: arguments[2], keyFile: arguments[3])
case "report" where arguments.count > 2:
    try report(log: arguments[2])
case "rows" where arguments.count > 2:
    let rows = Tracklist.songs(from: try readLog(arguments[2])).compactMap { TrackRow($0, days: ScheduleStore.bundledDays) }
    print(String(decoding: try encoder.encode(rows), as: UTF8.self))
case "match" where arguments.count > 2:
    let session = SHSession()
    // The first request after a start can end with 401; the next one passes.
    for _ in 0..<3 {
        let sample = await recognise(with: session) {
            try StreamBuffer.tail(of: URL(fileURLWithPath: arguments[2]), seconds: 11)
        }
        print(sample.status.rawValue, sample.artist ?? "", "–", sample.title ?? sample.error ?? "")
        if sample.status != .error { break }
        try await Task.sleep(for: .seconds(2))
    }
case "selftest":
    selftest()
default:
    print("listen <log.jsonl> [minutes] | run <log.jsonl> <key file> | report <log.jsonl> | rows <log.jsonl> | match <file> | selftest")
    exit(2)
}
