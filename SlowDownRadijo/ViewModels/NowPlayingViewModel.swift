import Combine
import Foundation
import SwiftUI
import UIKit

@MainActor
final class NowPlayingViewModel: ObservableObject {
    @Published private(set) var playbackState: PlaybackState = .idle
    @Published private(set) var track: NowPlayingTrack?
    /// When we first observed `track`'s current title via ICY metadata. Not
    /// an authoritative "track started" timestamp (the stream doesn't send
    /// one) — it's the moment our poller first saw this title, so it can lag
    /// the real start by up to the poll interval (20s). Shown so the "now
    /// playing" card lines up with the timestamps in "Co hrálo" below it.
    @Published private(set) var trackStartedAt: Date?
    /// The current track's own artwork, resolved via the public iTunes
    /// Search API. `nil` until resolved (or if no match is found — e.g. a
    /// DJ mix block that isn't a real "song"), in which case the UI should
    /// fall back to `currentShow`'s artwork.
    @Published private(set) var trackArtworkURL: URL?
    /// True once the iTunes lookup for the *current* track has come back
    /// with nothing (a jingle, station ID, DJ mix block — not a real
    /// catalogable song). Mirrors `HistoryTrack.hasNoITunesMatch`; gates
    /// the "Nyní" row's preview badge the same way (see `HomeView`) —
    /// there's genuinely no clip to play, so the button shouldn't show.
    @Published private(set) var currentTrackHasNoITunesMatch = false
    @Published private(set) var currentShow: Show?
    /// The song playing right now: recognised in the broadcast (1.8), or
    /// `track` while `TrackTrust` is sure it's a real one.
    @Published private(set) var verifiedTrack: NowPlayingTrack?
    /// What the home screen shows under the host: `verifiedTrack`, or the
    /// last song recognised in the show, and the ones before it.
    @Published private(set) var songLine: SongLine?
    /// The recognised song's cover, while it plays.
    @Published private(set) var songArtworkURL: URL?
    /// The show on air repeats the episode that was first on then (1.8);
    /// `nil` until enough songs heard say so.
    @Published private(set) var rerunOf: Date?
    /// The airing whose premiere's songs are in `premiereSongs`.
    private var rerunStart: Date?
    private var premiereSongs: Set<String>?
    private var premiereFetchedAt = Date.distantPast
    @Published private(set) var showArtwork: UIImage?
    /// Fraction (0...1) of `currentShow`'s scheduled block elapsed right now.
    @Published private(set) var showProgress: Double = 0
    @Published private(set) var showRemainingMinutes: Int = 0

    let player: RadioPlayerService
    private let metadataService: ICYMetadataService
    private let scheduleStore: ScheduleStore
    private let historyStore: PlayHistoryStore

    private var cancellables = Set<AnyCancellable>()
    private var showRefreshTimer: Timer?
    private var showArtworkTask: Task<Void, Never>?
    private var trackArtworkTask: Task<Void, Never>?
    /// Downloaded bytes for `trackArtworkURL`, used for MPNowPlayingInfoCenter
    /// (which needs actual image data, not a URL).
    private var trackArtworkImage: UIImage?
    /// When the current `track` really started, if we know: we saw the
    /// metadata change to it, or the server logged its start. `nil` right
    /// after launch until one of those confirms it.
    private var trackConfirmedStart: Date?
    private var lastServerCheck = Date.distantPast
    private var serverCheckTask: Task<Void, Never>?
    /// The last songs recognised in the broadcast.
    private var recognized: [RecognizedTrack] = []
    private var recognizedFetchedAt = Date.distantPast
    private var recognizedTask: Task<Void, Never>?
    /// Every other tick of the 20s timer.
    private static let recognizedInterval: TimeInterval = 30
    private var allShows: [Show] { scheduleStore.days.flatMap(\.shows) }
    private var playbackAnalytics: PlaybackAnalytics?

    init(
        player: RadioPlayerService,
        metadataService: ICYMetadataService,
        scheduleStore: ScheduleStore,
        historyStore: PlayHistoryStore
    ) {
        self.player = player
        self.metadataService = metadataService
        self.scheduleStore = scheduleStore
        self.historyStore = historyStore

        // Listening stats: credit playback time to whichever show is airing
        // at each tick. Every way of playing goes through `player.state`, so
        // this one hook covers the lock screen, headphones and CarPlay too.
        ListeningTracker.shared.configure(
            showProvider: { [weak scheduleStore] in scheduleStore?.currentShow()?.id },
            // Which stream plays and the quality setting, summed on the
            // server as totals only (027).
            streamProvider: { [weak player] in (player?.currentStream?.rawValue, StreamQuality.current.rawValue) }
        )

        playbackAnalytics = PlaybackAnalytics(player: player) { [weak scheduleStore] in
            scheduleStore?.currentShow()?.id
        }

        // "Hraje na tvém Macu": the account's other devices (1.6).
        ListeningDevicesService.shared.start(player: player)

        player.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.playbackState = state
                ListeningTracker.shared.update(isPlaying: state == .playing)
            }
            .store(in: &cancellables)

        // The lock screen's "Hosted by" follows the app's language.
        LocalizationManager.shared.$language
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.publishNowPlaying() }
            .store(in: &cancellables)

        metadataService.$currentTrack
            .receive(on: DispatchQueue.main)
            .sink { [weak self] newTrack in
                self?.handleTrackChange(newTrack)
            }
            .store(in: &cancellables)

        // A new week from the web (a special broadcast) changes what's on.
        scheduleStore.$days
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateShowState()
                self?.updateVerifiedTrack()
            }
            .store(in: &cancellables)

        updateShowState()
        refreshRecognized()
        // Back in the app after a while: the song now, not at the next tick.
        // On the Mac also a window that was covered or on another desktop.
        for name in [UIApplication.didBecomeActiveNotification, UIScene.willEnterForegroundNotification, UIScene.didActivateNotification] {
            NotificationCenter.default.publisher(for: name)
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in
                    self?.updateShowState()
                    self?.updateVerifiedTrack()
                    self?.refreshRecognized()
                }
                .store(in: &cancellables)
        }
        // Ticks every 20s so the progress bar advances smoothly rather than
        // jumping once a minute; recomputing the schedule lookup is cheap.
        showRefreshTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateShowState()
                self?.updateVerifiedTrack()
                self?.refreshRecognized()
                // At most every `ScheduleStore.refreshInterval`.
                await self?.scheduleStore.refresh()
                await self?.refreshReruns()
                await StreamAddresses.refresh()
            }
        }

        metadataService.start()
    }

    deinit {
        showRefreshTimer?.invalidate()
        showArtworkTask?.cancel()
        trackArtworkTask?.cancel()
        serverCheckTask?.cancel()
        recognizedTask?.cancel()
    }

    var displayTitle: String {
        track?.displayText ?? currentShow?.localizedName ?? "Slow Down Rádijo"
    }

    var showName: String {
        currentShow?.localizedName ?? "Slow Down Rádijo"
    }

    /// Whether the show on air is a premiere or a rerun, by its slot.
    var currentAiring: Airing? {
        guard let currentShow, let currentShowStart else { return nil }
        return Reruns.shared.airing(showID: currentShow.id, startsAt: currentShowStart)
    }

    /// When the show on air began (yesterday for one over midnight).
    var currentShowStart: Date? {
        guard let currentShow, let start = scheduleStore.startDate(for: currentShow, relativeTo: AppClock.now) else { return nil }
        return start > AppClock.now ? start.addingTimeInterval(-24 * 3600) : start
    }

    /// For the sleep timer's "Konec pořadu" option.
    var currentShowEndDate: Date? {
        guard let currentShow else { return nil }
        return scheduleStore.endDate(for: currentShow)
    }

    func togglePlayPause() {
        player.togglePlayPause()
    }

    /// A track is only written to the local play log once we see it get
    /// replaced by the next one — at that point we know it actually played
    /// for a real stretch, not just flickered past in one poll. This also
    /// avoids showing the exact same track twice: once as "now playing" and
    /// again as the newest "Co hrálo" row.
    private func handleTrackChange(_ newTrack: NowPlayingTrack?) {
        guard newTrack != track else { return }

        // A change we watched happen dates the new title; the first title
        // after launch could have been there for an hour, so it waits for
        // the server's log to say when it started.
        trackConfirmedStart = (track != nil && newTrack != nil) ? Date() : nil
        serverCheckTask?.cancel()
        lastServerCheck = .distantPast

        if let endedTrack = track, let startedAt = trackStartedAt,
           !endedTrack.artist.isEmpty, !endedTrack.title.isEmpty {
            let show = scheduleStore.show(at: startedAt)
            let record = historyStore.record(
                artist: endedTrack.artist,
                title: endedTrack.title,
                playedAt: startedAt,
                showName: show?.name,
                showImageURL: show?.imageURL
            )
            Task {
                if let artworkURL = await ITunesArtworkService.shared.artworkURL(
                    artist: endedTrack.artist,
                    title: endedTrack.title
                ) {
                    await MainActor.run {
                        self.historyStore.updateArtwork(for: record.id, to: artworkURL)
                    }
                } else {
                    await MainActor.run {
                        self.historyStore.markNoITunesMatch(for: record.id)
                    }
                }
            }
        }

        trackStartedAt = AppClock.now
        // Animated so the now-playing row crossfades to the new track
        // instead of snapping instantly — paired with `.contentTransition`
        // on the artwork/text in `TrackDetailsRow`.
        withAnimation(.easeInOut(duration: 0.35)) {
            track = newTrack
        }
        loadTrackArtwork(for: newTrack)
        publishNowPlaying()
        updateVerifiedTrack()
    }

    /// Re-run on every track change and every 20s, so a title that gets
    /// stuck disappears once it's older than `TrackTrust.maximumAge`.
    private func updateVerifiedTrack() {
        #if DEBUG
        // Screenshot tests: `-debugVerifiedTrack "Artist - Title"` shows a
        // song line without waiting for one on the live stream.
        if let forced = UserDefaults.standard.string(forKey: "debugVerifiedTrack") {
            verifiedTrack = NowPlayingTrack.parse(streamTitle: forced)
            songLine = verifiedTrack.map { SongLine(song: RecentSong(artist: $0.artist, title: $0.title, playedAt: AppClock.now), isPlaying: true, earlier: nil) }
            // `-debugSongAgo 37`: the song heard 37 min ago, with earlier ones to page through.
            let ago = UserDefaults.standard.integer(forKey: "debugSongAgo")
            if ago > 0, let song = verifiedTrack {
                let at = AppClock.now.addingTimeInterval(TimeInterval(-ago * 60))
                verifiedTrack = nil
                songLine = SongLine(
                    song: RecentSong(artist: song.artist, title: song.title, playedAt: at), isPlaying: false,
                    earlier: (1...3).map { RecentSong(artist: "Khruangbin", title: "Maria También \($0)", playedAt: at.addingTimeInterval(TimeInterval(-$0 * 300))) }
                )
            }
            return
        }
        #endif
        let now = AppClock.now
        var trusted: NowPlayingTrack?
        if let track, TrackTrust.isRealSong(track, shows: allShows) {
            if let start = trackConfirmedStart {
                let showStart = currentShow?.hostName == nil
                    ? nil
                    : currentShow.flatMap { scheduleStore.startDate(for: $0, relativeTo: now) }
                if TrackTrust.isCurrent(start: start, now: now, showStart: showStart) {
                    trusted = track
                }
            } else if now.timeIntervalSince(lastServerCheck) >= 60 {
                checkServerStart(for: track)
            }
        }
        // What was heard goes before what the stream says.
        var line: SongLine?
        if let currentShow, let currentShowStart {
            line = Tracklist.songLine(recognized, showID: currentShow.id, startsAt: currentShowStart, at: now)
        }
        var artwork: URL?
        if let heard = line, heard.isPlaying {
            trusted = NowPlayingTrack(artist: heard.song.artist, title: heard.song.title)
            artwork = recognized.first { $0.playedAt == heard.song.playedAt }?.thumbnailURL
        } else if let song = trusted {
            let earlier = line.map { [$0.song] + ($0.earlier ?? []) }?
                .filter { !TrackTrust.matches(song, artist: $0.artist, title: $0.title) }
            line = SongLine(song: RecentSong(artist: song.artist, title: song.title, playedAt: trackConfirmedStart ?? now), isPlaying: true, earlier: earlier)
        }
        if artwork != songArtworkURL { songArtworkURL = artwork }
        if line != songLine {
            withAnimation(.easeInOut(duration: 0.35)) { songLine = line }
        }
        guard trusted != verifiedTrack else { return }
        withAnimation(.easeInOut(duration: 0.35)) {
            verifiedTrack = trusted
        }
        publishNowPlaying()
    }

    /// By the scenes, not `applicationState`: a Mac window beside the one
    /// being worked in is still seen.
    private var isOnScreen: Bool {
        UIApplication.shared.connectedScenes.contains { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive }
    }

    /// Reads the last recognised songs, while someone sees or hears
    /// them. On failure what was read stays; it ages by itself.
    private func refreshRecognized() {
        guard Date().timeIntervalSince(recognizedFetchedAt) >= Self.recognizedInterval,
              playbackState == .playing || isOnScreen else { return }
        recognizedFetchedAt = Date()
        recognizedTask?.cancel()
        recognizedTask = Task { [weak self] in
            guard let tracks = try? await TracklistService.latest(), !Task.isCancelled, let self else { return }
            self.recognized = tracks
            self.updateRerun()
            self.updateVerifiedTrack()
        }
    }

    /// The server's rules (1.8): the labels everywhere follow a change.
    private func refreshReruns() async {
        guard await Reruns.refresh() else { return }
        rerunStart = nil
        updateRerun()
        objectWillChange.send()
        scheduleStore.objectWillChange.send()
    }

    /// Compares the songs heard in a rerun with those of its premiere.
    private func updateRerun() {
        guard let currentShow, let start = currentShowStart,
              let premiere = Reruns.shared.premiere(showID: currentShow.id, startsAt: start) else {
            rerunStart = nil
            if rerunOf != nil { rerunOf = nil }
            return
        }
        if rerunStart != start {
            rerunStart = start
            premiereSongs = nil
            premiereFetchedAt = .distantPast
            if rerunOf != nil { rerunOf = nil }
        }
        guard rerunOf == nil else { return }
        guard let premiereSongs else {
            guard Date().timeIntervalSince(premiereFetchedAt) > 60 else { return }
            premiereFetchedAt = Date()
            Task { [weak self] in
                guard let songs = try? await TracklistService.songs(showID: currentShow.id, startsAt: premiere),
                      let self, self.rerunStart == start else { return }
                self.premiereSongs = Set(songs.map { Tracklist.key(artist: $0.artist, title: $0.title) })
                self.updateRerun()
            }
            return
        }
        let heard = recognized.filter { $0.showID == currentShow.id && $0.startsAt == start }
        if Tracklist.isSameEpisode(premiereSongs, Set(heard.map { Tracklist.key(artist: $0.artist, title: $0.title) })) { rerunOf = premiere }
    }

    /// Asks `played_tracks` (logged every minute by `collect-now-playing`)
    /// when the current title started. Retried each minute until it shows
    /// up there.
    private func checkServerStart(for track: NowPlayingTrack) {
        lastServerCheck = AppClock.now
        serverCheckTask?.cancel()
        serverCheckTask = Task { [weak self] in
            guard let rows = try? await RemoteHistoryService.fetchPage(
                before: nil,
                windowStart: Date().addingTimeInterval(-3 * 3600),
                limit: 1
            ), let latest = rows.first, !Task.isCancelled else { return }
            guard let self, self.track == track,
                  TrackTrust.matches(track, artist: latest.artist, title: latest.title) else { return }
            self.trackConfirmedStart = latest.playedAt
            self.updateVerifiedTrack()
        }
    }

    private func loadTrackArtwork(for track: NowPlayingTrack?) {
        trackArtworkTask?.cancel()
        trackArtworkURL = nil
        trackArtworkImage = nil
        currentTrackHasNoITunesMatch = false

        guard let track, !track.artist.isEmpty, !track.title.isEmpty else { return }

        trackArtworkTask = Task { [weak self] in
            guard let url = await ITunesArtworkService.shared.artworkURL(artist: track.artist, title: track.title) else {
                guard !Task.isCancelled else { return }
                await MainActor.run { self?.currentTrackHasNoITunesMatch = true }
                return
            }
            guard !Task.isCancelled else { return }

            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.35)) {
                    self?.trackArtworkURL = url
                }
            }

            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  !Task.isCancelled,
                  let image = UIImage(data: data) else { return }

            await MainActor.run {
                self?.trackArtworkImage = image
                self?.publishNowPlaying()
            }
        }
    }

    private func updateShowState() {
        let now = AppClock.now
        let show = scheduleStore.currentShow(at: now)
        if show != currentShow {
            currentShow = show
            loadShowArtwork(for: show)
        }
        updateRerun()

        if let show {
            showProgress = scheduleStore.progress(for: show, at: now)
            showRemainingMinutes = scheduleStore.remainingMinutes(for: show, at: now)
        } else {
            showProgress = 0
            showRemainingMinutes = 0
        }
    }

    private func loadShowArtwork(for show: Show?) {
        showArtworkTask?.cancel()
        // A bundled photo is there at once, no download.
        if let name = show?.artworkName, let image = UIImage(named: name) {
            showArtwork = image
            publishNowPlaying()
            return
        }
        guard let url = show?.imageURL else {
            showArtwork = nil
            publishNowPlaying()
            return
        }
        showArtworkTask = Task { [weak self] in
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  let image = UIImage(data: data) else { return }
            guard !Task.isCancelled else { return }
            await MainActor.run {
                self?.showArtwork = image
                self?.publishNowPlaying()
            }
        }
    }

    /// The lock screen, Control Center and CarPlay show what the home
    /// screen shows: the song only when `TrackTrust` vouches for it (never
    /// the raw stream title — promos, show placeholders, stuck songs), with
    /// the show below; otherwise the show and its host. Always the show's
    /// own photo, as on the home card.
    private func publishNowPlaying() {
        let showTitle = currentShow?.displayTitle ?? "Slow Down Rádijo"
        let title: String
        let subtitle: String
        if let song = verifiedTrack {
            title = "\(song.artist) – \(song.title)"
            subtitle = showTitle
        } else {
            title = showTitle
            subtitle = currentShow?.hostName.map { "\(L10n.hostedByKicker) \($0)" } ?? "Slow Down Rádijo"
        }
        player.updateNowPlaying(title: title, subtitle: subtitle, artwork: showArtwork)
    }
}
