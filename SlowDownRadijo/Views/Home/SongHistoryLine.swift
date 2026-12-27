import SwiftUI
import UIKit

/// The song line under the show title (Figma "Frame 42"): the song playing
/// now and, swiped sideways, the ones before it — up to ten, each opening
/// its own Spotify search, with how long ago it played under it. After the
/// last one a note says there are no earlier ones here.
///
/// Only songs from the show on air: the ones recognised in the broadcast
/// (1.8), each with when it played; without them the server's log of the
/// stream's titles (`RecentSongs`). When nothing is recognised right now the
/// line stays on the last song, with how long ago it played. Swiping right goes back in time (the way Spotify's player goes
/// to the previous track). Left alone for 10 seconds it slides back to the
/// song playing now.
///
/// A paging horizontal `ScrollView`, not a drag gesture: the system sorts
/// sideways swipes from the page's vertical scroll (a drag gesture here
/// kept the page from scrolling when the finger started on the song), and
/// a swipe never counts as a tap on the song. The line takes the height of
/// the song showing, so a long earlier song doesn't leave a gap under a
/// short one.
struct SongHistoryLine: View {
    let line: SongLine
    /// When the show on air began.
    let showStart: Date?
    /// The schedule, for `TrackTrust`'s placeholder check.
    let shows: [Show]
    /// For the `spotifyOpened` event.
    let showID: String?
    /// `.compact` is the home screen's compact player (Figma "Právě
    /// hraje", node 12390:286): left-aligned 14pt text, the Spotify mark at
    /// the row's right end. `.centered` the earlier big-card layout.
    var layout: Layout = .centered

    enum Layout {
        case centered
        case compact
    }

    private var isCompact: Bool { layout == .compact }
    private var textAlignment: TextAlignment { isCompact ? .leading : .center }
    private var frameAlignment: Alignment { isCompact ? .leading : .center }

    @Environment(\.openURL) private var openURL

    /// From the log of the stream's titles, when the line has none itself.
    @State private var logged: [RecentSong] = []
    private var earlier: [RecentSong] { line.earlier ?? logged }
    private var current: NowPlayingTrack { NowPlayingTrack(artist: line.song.artist, title: line.song.title) }
    /// The page showing: 0 is the song playing now, 1…`earlier.count` the
    /// earlier ones, then the end note.
    @State private var visible: Int? = 0
    /// Each page's height, by page.
    @State private var heights: [Int: CGFloat] = [:]

    /// How far the row is scrolled (its content's left edge, negative)
    /// and how wide a page is, for `rowHeight`.
    @State private var contentX: CGFloat = 0
    @State private var pageWidth: CGFloat = 0
    /// Each song's own height without "před 6 min", for the heart beside it.
    @State private var songHeights: [Int: CGFloat] = [:]

    /// Above and below each page, so a one-line song is 44 pt to the touch;
    /// taken back outside, the line looks no taller.
    private var touchPadding: CGFloat { isCompact ? 12 : 0 }

    /// The row's height follows the finger: between two pages it blends
    /// their heights by how far the swipe has got, so the progress bar and
    /// text below glide instead of jumping when a one-line song gives way
    /// to a two-line one.
    private var rowHeight: CGFloat? {
        let order = Array(pageIDs.reversed())
        let settled = heights[visible ?? 0] ?? heights[0]
        guard pageWidth > 0, order.count > 1 else { return settled }
        let position = min(max(-contentX / pageWidth, 0), CGFloat(order.count - 1))
        let lower = Int(position.rounded(.down))
        let upper = min(lower + 1, order.count - 1)
        guard let from = heights[order[lower]], let to = heights[order[upper]] else { return settled }
        return from + (to - from) * (position - CGFloat(lower))
    }

    private var pageIDs: [Int] { earlier.isEmpty ? [0] : Array(0...(earlier.count + 1)) }

    var body: some View {
        if Platform.isMac {
            // A mouse can't swipe.
            HStack(alignment: .top, spacing: Theme.Spacing.sm) {
                if !earlier.isEmpty {
                    arrow("chevron.left", label: L10n.songEarlier, isOn: (visible ?? 0) < earlier.count + 1) { visible = (visible ?? 0) + 1 }
                }
                macPage
                heart
                if !earlier.isEmpty {
                    arrow("chevron.right", label: L10n.songLater, isOn: (visible ?? 0) > 0) { visible = max((visible ?? 0) - 1, 0) }
                }
            }
            // Outside the page: a new page must not restart them.
            .modifier(PageTasks(line: self))
        } else {
            HStack(alignment: .top, spacing: 0) {
                pager
                heart
            }
        }
    }

    /// The heart of the song showing. Beside the pages, not in them: a page
    /// is cut to its line of text, and the heart needs more to be easy to hit.
    @ViewBuilder
    private var heart: some View {
        let id = visible ?? 0
        if isCompact, let song = song(at: id) {
            SongHeartButton(song: saved(song), source: "now_playing")
                .frame(height: 44)
                .frame(height: songHeights[id] ?? 20)
        } else if isCompact {
            // The end note: the pages keep their width.
            Color.clear.frame(width: SongHeartButton.width, height: 1)
        }
    }

    private func song(at id: Int) -> RecentSong? {
        id == 0 ? line.song : id <= earlier.count ? earlier[id - 1] : nil
    }

    private func saved(_ song: RecentSong) -> SavedSong {
        // A song from the stream's titles is the show's on air.
        let id = song.showID ?? showID
        return SavedSong(artist: song.artist, title: song.title, artworkURL: song.artworkURL, appleMusicURL: song.appleMusicURL,
                         showID: id, showName: shows.first { $0.id == id }?.displayTitle, playedAt: song.playedAt)
    }

    private func arrow(_ symbol: String, label: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button { withAnimation(.smooth(duration: 0.35), action) } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.mutedText)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isOn ? 1 : 0.3)
        .disabled(!isOn)
        .accessibilityLabel(label)
    }

    private var pager: some View {
        ScrollView(.horizontal) {
            // Oldest on the left, the song playing now on the right.
            HStack(alignment: .top, spacing: 0) {
                ForEach(pageIDs.reversed(), id: \.self) { id in
                    page(id)
                        .padding(.vertical, touchPadding)
                        .frame(maxWidth: .infinity, alignment: frameAlignment)
                        // Its own full height, whatever the row allows.
                        .fixedSize(horizontal: false, vertical: true)
                        .containerRelativeFrame(.horizontal)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[id] = $0 }
                }
            }
            .scrollTargetLayout()
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .scrollView).minX } action: { contentX = $0 }
            // As tall as the page showing, pages hanging from the top: a
            // taller earlier song (two lines and "před 6 min") would
            // otherwise make the row taller than the frame below, and the
            // scroll view would centre it, pulling the song playing now up
            // towards the host line.
            .frame(height: rowHeight, alignment: .top)
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $visible, anchor: .center)
        .defaultScrollAnchor(.trailing)
        .scrollIndicators(.hidden)
        .scrollDisabled(earlier.isEmpty)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pageWidth = $0 }
        .frame(height: rowHeight)
        .padding(.vertical, -touchPadding)
        .modifier(PageTasks(line: self))
    }

    /// The Mac: only the page the arrows chose, no scrolling. A scroll view
    /// kept its offset in points when its width changed (the arrows
    /// appearing, the window resized) and showed the end of one page and
    /// the start of the next.
    private var macPage: some View {
        let id = min(visible ?? 0, pageIDs.last ?? 0)
        return page(id)
            .frame(maxWidth: .infinity, alignment: frameAlignment)
            .fixedSize(horizontal: false, vertical: true)
            .id(id)
            .transition(.opacity)
    }

    /// Loads the logged songs for a new song, and goes back to the song
    /// playing 10 s after the listener looked back.
    private struct PageTasks: ViewModifier {
        let line: SongHistoryLine

        func body(content: Content) -> some View {
            content
                .task(id: line.current) { await line.songChanged() }
                .task(id: line.visible) { await line.lookedBack() }
        }
    }

    private func songChanged() async {
        showNow()
        logged = []
        guard line.earlier == nil else { return }
        logged = await RecentSongs.load(before: current, since: showStart, shows: shows)
    }

    private func lookedBack() async {
        guard (visible ?? 0) != 0 else { return }
        try? await Task.sleep(for: .seconds(10))
        guard !Task.isCancelled else { return }
        showNow()
    }

    private func showNow() {
        guard (visible ?? 0) != 0 else { return }
        withAnimation(.smooth(duration: 0.5)) { visible = 0 }
    }

    @ViewBuilder
    private func page(_ id: Int) -> some View {
        if id == 0 {
            if line.isPlaying {
                songLink(line.song, id: id, isDated: false)
            } else {
                datedSong(line.song, id: id)
            }
        } else if id <= earlier.count {
            datedSong(earlier[id - 1], id: id)
        } else {
            Text(L10n.noEarlierSongs)
                .font(isCompact ? Theme.Typography.Copy.body : Theme.Typography.Copy.lead)
                .foregroundStyle(Theme.mutedText)
                .multilineTextAlignment(textAlignment)
                .manropeLineHeight(isCompact ? 20.3 : 22.4, fontSize: isCompact ? 14 : 16)
        }
    }

    /// A song with how long ago it played.
    private func datedSong(_ song: RecentSong, id: Int) -> some View {
        VStack(alignment: isCompact ? .leading : .center, spacing: Theme.Spacing.xs) {
            songLink(song, id: id, isDated: true)
            TimelineView(.periodic(from: .now, by: 30)) { context in
                Text(L10n.playedAgo(minutes: Int(context.date.timeIntervalSince(song.playedAt) / 60)))
                    .font(Theme.Typography.Copy.label)
                    .foregroundStyle(Theme.mutedText)
            }
        }
    }

    /// "Artist – Title" in white with the green Spotify mark after the last
    /// word; text and mark open a Spotify search for artist + title.
    @ViewBuilder
    private func songLink(_ song: RecentSong, id: Int, isDated: Bool) -> some View {
        if isCompact {
            compactSongLink(saved(song), id: id, isDated: isDated)
        } else {
            centeredSongLink(artist: song.artist, title: song.title)
        }
    }

    /// Figma "Právě hraje": the song on the left, up to two lines, the
    /// Spotify mark 8pt after it at the row's right end. Held (a right
    /// click on the Mac): Apple Music.
    private func compactSongLink(_ song: SavedSong, id: Int, isDated: Bool) -> some View {
        Button {
            SlowDownRadijo.openSpotify(song, source: "now_playing", with: openURL)
        } label: {
            HStack(spacing: Theme.Spacing.sm) {
                Text(verbatim: "\(song.artist) – \(song.title)")
                    .font(Theme.Typography.Copy.body)
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .manropeLineHeight(20.3, fontSize: 14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentTransition(.opacity)
                Image("SpotifyIcon")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 19, height: 19.62)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { songHeights[id] = $0 }
            .contentShape(TouchArea(above: touchPadding, below: isDated ? Theme.Spacing.xs : touchPadding))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(song.artist) – \(song.title)")
        .accessibilityHint(L10n.spotifyFindAction)
        .accessibilityAddTraits(.isButton)
        .songMenu(song, source: "now_playing")
    }

    /// The song's touch area, over the padding around the line.
    private struct TouchArea: Shape {
        let above: CGFloat
        let below: CGFloat

        func path(in rect: CGRect) -> Path {
            Path(CGRect(x: rect.minX, y: rect.minY - above, width: rect.width, height: rect.height + above + below))
        }
    }

    private func centeredSongLink(artist: String, title: String) -> some View {
        Button {
            if let url = spotifySearchURL(artist: artist, title: title) {
                Analytics.shared.track(.spotifyOpened(showID: showID, source: "now_playing"))
                openURL(url)
            }
        } label: {
            // The mark is part of the text, so when the song wraps it ends
            // the last line; the word joiner keeps it from wrapping onto a
            // line of its own, and it's lowered 4pt to sit centred on the
            // text.
            Text("\(Text(verbatim: "\(artist) – \(title)\u{2060}"))\(Text(Image(uiImage: Self.spotifyMark).renderingMode(.original)).baselineOffset(-4))")
                .font(Theme.Typography.Copy.lead)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
                // Three lines rather than two: a truncated song would lose
                // the mark at its end.
                .lineLimit(3)
                .manropeLineHeight(22.4, fontSize: 16)
                // A new song playing now crossfades in.
                .contentTransition(.opacity)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(artist) – \(title)")
        .accessibilityHint(L10n.spotifyFindAction)
    }

    /// Figma's 19 × 19.6 Spotify mark with the 8pt gap before it built in,
    /// for use inside `Text`.
    private static let spotifyMark: UIImage = {
        guard let icon = UIImage(named: "SpotifyIcon") else { return UIImage() }
        let gap: CGFloat = 8
        let size = CGSize(width: gap + 19, height: 19.623)
        return UIGraphicsImageRenderer(size: size).image { _ in
            icon.draw(in: CGRect(x: gap, y: 0, width: 19, height: 19.623))
        }
    }()
}

struct RecentSong: Equatable {
    let artist: String
    let title: String
    let playedAt: Date
    /// For a recognised song: Apple asks for the link with ShazamKit's songs.
    var appleMusicURL: URL?
    var artworkURL: URL?
    /// The show it was recognised in; `nil` for the stream's titles.
    var showID: String?
}

extension RecentSong {
    init(_ track: RecognizedTrack) {
        self.init(artist: track.artist, title: track.title, playedAt: track.playedAt, appleMusicURL: track.appleMusicURL,
                  artworkURL: track.artworkURL, showID: track.showID)
    }
}

/// What the header's song line shows.
struct SongLine: Equatable {
    let song: RecentSong
    /// `false`: the last song recognised, nothing is known to play now.
    let isPlaying: Bool
    /// `nil`: to be read from the log of the stream's titles.
    let earlier: [RecentSong]?
}

/// The songs before the one playing now, from the server's play log
/// (`played_tracks`, written every minute by `collect-now-playing`).
enum RecentSongs {
    static let limit = 10
    /// Two starts further apart than this mean a hole — a long talk, a
    /// mix, or the log missing a stretch — and the list stops there.
    static let maximumGap: TimeInterval = 15 * 60

    static func load(before current: NowPlayingTrack, since showStart: Date?, shows: [Show]) async -> [RecentSong] {
        guard let showStart,
              let rows = try? await RemoteHistoryService.fetchPage(before: nil, windowStart: showStart, limit: 30)
        else { return [] }

        var songs: [RecentSong] = []
        // The start of the entry after the one being looked at.
        var later = Date()
        for (position, row) in rows.enumerated() {
            let playedAt = row.playedAt
            // The newest entry is usually the song playing now.
            if position == 0, TrackTrust.matches(current, artist: row.artist, title: row.title) {
                later = playedAt
                continue
            }
            guard later.timeIntervalSince(playedAt) <= maximumGap else { break }
            later = playedAt
            guard TrackTrust.isRealSong(artist: row.artist, title: row.title, shows: shows) else { continue }
            if let previous = songs.last,
               TrackTrust.normalized(previous.artist) == TrackTrust.normalized(row.artist),
               TrackTrust.normalized(previous.title) == TrackTrust.normalized(row.title) {
                continue
            }
            songs.append(RecentSong(artist: row.artist, title: row.title, playedAt: playedAt))
            if songs.count == limit { break }
        }
        return songs
    }
}
