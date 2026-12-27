import XCTest
@testable import SlowDownRadijo

/// "Uložené skladby" (1.8): what the device keeps and how it meets the
/// account's list. As `SavedSongsTest.kt` on Android.
@MainActor
final class SavedSongsTests: XCTestCase {
    /// `sync_saved_songs` in short, with what it was sent.
    private final class Server {
        var rows: [String: (SavedSongsStore.SentChange, at: String)] = [:]
        var calls: [[SavedSongsStore.SentChange]] = []
        var isDown = false
        var signedIn = true
        /// Runs while the request is on its way.
        var meanwhile: (@MainActor () -> Void)?

        @MainActor
        func sync(_ changes: [SavedSongsStore.SentChange]) throws -> Data {
            calls.append(changes)
            meanwhile?()
            meanwhile = nil
            if isDown { throw URLError(.notConnectedToInternet) }
            for change in changes {
                let key = SavedSong.key(artist: change.artist, title: change.title)
                if !change.saved { rows[key] = nil } else if rows[key] == nil { rows[key] = (change, change.at) }
            }
            return try JSONSerialization.data(withJSONObject: rows.values.map { ["artist": $0.0.artist, "title": $0.0.title, "saved_at": $0.at] })
        }
    }

    private var file: URL!
    private var server: Server!

    override func setUp() async throws {
        file = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).json")
        server = Server()
    }

    private func store() -> SavedSongsStore {
        let server = server!
        return SavedSongsStore(file: file, isSignedIn: { server.signedIn }, send: { try await server.sync($0) })
    }

    private func song(_ title: String, at seconds: Double = 0) -> SavedSong {
        SavedSong(artist: "A", title: title, savedAt: Date(timeIntervalSince1970: 1_790_000_000 + seconds))
    }

    func testKeptOnTheDeviceNewestFirst() {
        server.signedIn = false
        let first = store()
        first.save(song("1"))
        first.save(song("2", at: 1))
        let again = store()
        XCTAssertEqual(again.songs.map(\.title), ["2", "1"])
        XCTAssertTrue(again.isSaved(artist: "a", title: " 1 "))
        again.remove(again.songs[0])
        XCTAssertEqual(store().songs.map(\.title), ["1"])
    }

    func testSongsSavedWithoutAnAccountGoToIt() async {
        server.signedIn = false
        let store = store()
        store.save(song("1"))
        await store.sync()
        XCTAssertTrue(server.calls.isEmpty)
        server.signedIn = true
        await store.sync()
        XCTAssertEqual(server.rows.count, 1)
        XCTAssertTrue(store.pending.isEmpty)
        XCTAssertEqual(store.songs.map(\.title), ["1"])
    }

    func testOfflineNothingIsLost() async {
        server.isDown = true
        let store = store()
        store.save(song("1"))
        await store.sync()
        XCTAssertEqual(store.songs.count, 1)
        XCTAssertEqual(store.pending.count, 1)
        server.isDown = false
        await store.sync()
        XCTAssertTrue(store.pending.isEmpty)
    }

    func testAnotherDevicesChangesArrive() async {
        let phone = store()
        phone.save(song("1"))
        await phone.sync()
        server.rows = ["a|2": (.init(.init(song: song("2"), saved: true, at: Date())), SavedSongsStore.stamp(Date()))]
        await phone.sync()
        XCTAssertEqual(phone.songs.map(\.title), ["2"])
    }

    func testRemovedWhileTheSaveIsOnItsWay() async {
        let store = store()
        store.save(song("1"))
        server.meanwhile = { store.remove(store.songs[0]) }
        await store.sync()
        XCTAssertTrue(store.songs.isEmpty)
        XCTAssertEqual(store.pending.count, 1)
        await store.sync()
        XCTAssertTrue(server.rows.isEmpty)
    }

    func testSignedOutTheAccountsSongsLeaveTheDevice() async {
        let store = store()
        store.save(song("1"))
        await store.sync()
        server.isDown = true
        store.save(song("2", at: 1))
        store.remove(store.songs.last!)
        store.signedOut()
        // Only what the account doesn't have yet.
        XCTAssertEqual(store.songs.map(\.title), ["2"])
        XCTAssertEqual(store.pending.map(\.value.saved), [true])
    }

    func testAnAnswerAfterDeletingTheAccountIsDropped() async {
        let store = store()
        store.save(song("1"))
        server.meanwhile = { store.deleteAll() }
        await store.sync()
        XCTAssertTrue(store.songs.isEmpty)
        XCTAssertTrue(self.store().songs.isEmpty)
    }

    func testMoreThanTheServerTakesAtOnce() async {
        let store = store()
        server.signedIn = false
        for i in 0..<501 { store.save(song("\(i)", at: Double(i))) }
        server.signedIn = true
        await store.sync()
        XCTAssertEqual(server.calls.map(\.count), [500, 1])
        XCTAssertEqual(store.songs.count, 501)
    }

    func testRemovalIsNeverOlderThanTheSave() {
        let store = store()
        store.save(SavedSong(artist: "A", title: "1", savedAt: Date().addingTimeInterval(300)))
        store.remove(store.songs[0])
        XCTAssertGreaterThan(store.pending["a|1"]!.at, Date().addingTimeInterval(299))
    }

    func testReadsTheServersAnswer() throws {
        let json = #"[{"title":"T","artist":"A","show_id":null,"saved_at":"2026-12-27T10:18:15.570778+00:00","played_at":"2026-12-25T09:00:00+00:00","show_name":"Beat Brunch","artwork_url":null,"apple_music_url":null}]"#
        let song = try XCTUnwrap(Tracklist.decoder().decode([SavedSong].self, from: Data(json.utf8)).first)
        XCTAssertEqual(song.savedAt.timeIntervalSince1970, 1_798_366_695.57, accuracy: 0.01)
        LocalizationManager.shared.language = .cs
        XCTAssertEqual(L10n.savedSongHeard(show: song.showName, song.playedAt), "Beat Brunch · 25. 12.")
        XCTAssertEqual(L10n.savedSongHeard(show: nil, nil), "")
    }
}
