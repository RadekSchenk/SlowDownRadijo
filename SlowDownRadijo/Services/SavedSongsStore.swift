import Combine
import Foundation
import Supabase
import UIKit

/// "Uložené skladby" (1.8): the songs saved with the heart. Kept on the
/// device, so it works without an account and offline; with an account the
/// server has them too (`sync_saved_songs`), for the listener's other devices.
///
/// Every change waits in `pending` until the server has it. The server
/// answers with the account's whole list, and what the listener sees is that
/// list with the waiting changes on top. As `SavedSongsStore.kt` on Android.
@MainActor
final class SavedSongsStore: ObservableObject {
    static let shared = SavedSongsStore()

    /// Newest first.
    @Published private(set) var songs: [SavedSong] = []
    @Published private(set) var keys: Set<String> = []
    /// "Zobrazit" in the toast: Profil opens the list, whatever is on screen.
    @Published private(set) var openRequest: UUID?

    struct Change: Codable, Equatable {
        let song: SavedSong
        let saved: Bool
        let at: Date
    }

    /// What `sync_saved_songs` reads.
    struct SentChange: Encodable {
        let artist: String, title: String, saved: Bool, at: String
        let artwork_url: String?, apple_music_url: String?, show_id: String?, show_name: String?, played_at: String?

        init(_ change: Change) {
            let song = change.song
            artist = song.artist
            title = song.title
            saved = change.saved
            at = SavedSongsStore.stamp(change.at)
            artwork_url = song.artworkURL?.absoluteString
            apple_music_url = song.appleMusicURL?.absoluteString
            show_id = song.showID
            show_name = song.showName
            played_at = song.playedAt.map(SavedSongsStore.stamp)
        }
    }

    private struct File: Codable {
        var songs: [SavedSong] = []
        var pending: [String: Change] = [:]
    }

    /// By song key: what the server doesn't have yet.
    private(set) var pending: [String: Change] = [:]

    private let file: URL
    private let isSignedIn: () -> Bool
    private let send: ([SentChange]) async throws -> Data
    private var isSyncing = false
    private var syncAgain = false
    /// Changes when the list is emptied, so an answer on its way is dropped.
    private var epoch = 0
    private var syncTask: Task<Void, Never>?
    private var observers = Set<AnyCancellable>()

    /// The server takes this many at once.
    static let batch = 500

    init(file: URL, isSignedIn: @escaping () -> Bool, send: @escaping ([SentChange]) async throws -> Data) {
        self.file = file
        self.isSignedIn = isSignedIn
        self.send = send
        if let data = try? Data(contentsOf: file), let stored = try? Tracklist.decoder().decode(File.self, from: data) {
            pending = stored.pending
            show(stored.songs)
        }
    }

    private convenience init() {
        self.init(
            file: URL.applicationSupportDirectory.appending(path: "SavedSongs.json"),
            isSignedIn: {
                #if DEBUG
                if StoreDemo.isOn { return false }
                #endif
                return AccountService.shared.isSignedIn
            },
            send: { changes in
                struct Params: Encodable { let p_changes: [SentChange] }
                return try await AppSupabase.client.rpc("sync_saved_songs", params: Params(p_changes: changes)).execute().data
            }
        )
        #if DEBUG
        if StoreDemo.isOn {
            pending = [:]
            show(StoreDemo.savedSongs)
            return
        }
        #endif
        AccountService.shared.$state
            .map { state in if case .signedIn = state { return true } else { return false } }
            .removeDuplicates()
            .filter { $0 }
            .sink { [weak self] _ in self?.scheduleSync(after: 0) }
            .store(in: &observers)
        NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)
            .sink { [weak self] _ in self?.scheduleSync(after: 0) }
            .store(in: &observers)
    }

    // MARK: The heart

    func isSaved(artist: String, title: String) -> Bool {
        keys.contains(SavedSong.key(artist: artist, title: title))
    }

    /// Saves the song or takes it out, with a toast that leads to the list
    /// or takes the removal back. `source`: "now_playing", "tracklist", "saved".
    func toggle(_ song: SavedSong, source: String) {
        if let saved = songs.first(where: { $0.key == song.key }) {
            remove(saved)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            Analytics.shared.track(.songUnsaved(showID: saved.showID, source: source))
            ToastCenter.shared.show(.init(systemImage: "heart", message: L10n.songUnsavedToast, actionTitle: L10n.songUnsavedUndo) { [weak self] in
                // Back to its place in the list, not to the top.
                self?.save(saved)
                Analytics.shared.track(.songSaved(showID: saved.showID, source: source))
            })
        } else {
            var song = song
            song.savedAt = Date()
            save(song)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            Analytics.shared.track(.songSaved(showID: song.showID, source: source))
            ToastCenter.shared.show(.init(systemImage: "heart.fill", message: L10n.songSavedToast, actionTitle: L10n.songSavedShow) { [weak self] in
                self?.openRequest = UUID()
            })
        }
    }

    func finishOpenRequest() { openRequest = nil }

    func save(_ song: SavedSong) {
        change(Change(song: song, saved: true, at: song.savedAt))
    }

    func remove(_ song: SavedSong) {
        // Never before it was saved: another device's clock may be ahead.
        change(Change(song: song, saved: false, at: max(Date(), song.savedAt.addingTimeInterval(0.001))))
    }

    private func change(_ change: Change) {
        pending[change.song.key] = change
        show(songs)
        store()
        scheduleSync(after: 1)
    }

    // MARK: The account

    func scheduleSync(after seconds: Double) {
        guard isSignedIn() else { return }
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            if seconds > 0 { try? await Task.sleep(for: .seconds(seconds)) }
            guard !Task.isCancelled else { return }
            // Not cancelled by the next change once it is on its way.
            Task { await self?.sync() }
        }
    }

    /// Sends what waits and takes the account's list. Without an answer
    /// nothing changes; the next save, launch or return to the app tries again.
    func sync() async {
        guard !isSyncing else {
            syncAgain = true
            return
        }
        isSyncing = true
        defer { isSyncing = false }
        repeat {
            syncAgain = false
            guard isSignedIn() else { return }
            let started = epoch
            let sent = Array(pending.sorted { $0.value.at < $1.value.at }.prefix(Self.batch))
            guard let data = try? await send(sent.map { SentChange($0.value) }),
                  let answer = try? Tracklist.decoder().decode([SavedSong].self, from: data),
                  epoch == started
            else { return }
            // Changed again meanwhile: that one still waits.
            for (key, change) in sent where pending[key] == change { pending[key] = nil }
            show(answer)
            store()
            if sent.count == Self.batch, !pending.isEmpty { syncAgain = true }
        } while syncAgain
    }

    /// Before signing out: a last chance for what waits, but not a long one.
    func syncBeforeSignOut() async {
        guard isSignedIn(), !pending.isEmpty else { return }
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.sync() }
            group.addTask { try? await Task.sleep(for: .seconds(4)) }
            await group.next()
            group.cancelAll()
        }
    }

    /// After signing out: the account's songs stay in the account. Those it
    /// doesn't have yet stay here; removals are dropped, they must not
    /// touch the next account's list.
    func signedOut() {
        epoch += 1
        pending = pending.filter(\.value.saved)
        show([])
        store()
    }

    /// The account was deleted, and its songs with it.
    func deleteAll() {
        epoch += 1
        pending = [:]
        show([])
        store()
    }

    // MARK: -

    /// `list` with the waiting changes on top.
    private func show(_ list: [SavedSong]) {
        var byKey = Dictionary(list.map { ($0.key, $0) }, uniquingKeysWith: { first, _ in first })
        for (key, change) in pending {
            byKey[key] = change.saved ? byKey[key] ?? change.song : nil
        }
        songs = byKey.values.sorted { ($0.savedAt, $1.key) > ($1.savedAt, $0.key) }
        keys = Set(byKey.keys)
    }

    private func store() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(Self.stamp(date))
        }
        guard let data = try? encoder.encode(File(songs: songs, pending: pending)) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
    }

    nonisolated static func stamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }
}
