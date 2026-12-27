import SwiftUI

/// The heart beside a song (1.8): saves it to "Uložené skladby". The touch
/// area is far bigger than the heart: 44 pt, the full height of the row and,
/// in a list, all the way to the page's edge.
struct SongHeartButton: View {
    let song: SavedSong
    /// For analytics: "now_playing", "tracklist", "saved".
    let source: String

    @ObservedObject private var store = SavedSongsStore.shared
    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let width: CGFloat = 44

    var body: some View {
        let isSaved = store.keys.contains(song.key)
        Button { store.toggle(song, source: source) } label: {
            Image(systemName: isSaved ? "heart.fill" : "heart")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(isSaved ? Theme.liveRed : Theme.subtleText)
                .symbolEffect(.bounce, options: .speed(1.4), value: reduceMotion ? false : isSaved)
                .frame(width: Self.width, alignment: .trailing)
                .padding(.trailing, Theme.Spacing.page)
                .frame(minHeight: 44, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Over the page's margin, for a thumb coming from the edge.
        .padding(.trailing, -Theme.Spacing.page)
        .accessibilityLabel("\(isSaved ? L10n.songUnsave : L10n.songSave), \(song.artist), \(song.title)")
        .accessibilityIdentifier("song.heart")
    }
}

/// A song in a list: its cover, title, artist and what goes under them,
/// opening a Spotify search (hold for Apple Music), and the heart.
struct SongRow<Leading: View>: View {
    let song: SavedSong
    /// Over the title: "Právě hraje".
    var kicker: String?
    /// Under the artist: where a saved song was heard.
    var note: String?
    let accessibilityLabel: String
    let source: String
    @ViewBuilder let leading: Leading

    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(spacing: 0) {
            Button {
                openSpotify(song, source: source, with: openURL)
            } label: {
                HStack(spacing: 12) {
                    leading
                    RemoteArtworkView(url: song.thumbnailURL, cornerRadius: 4)
                        .frame(width: 52, height: 52)
                    VStack(alignment: .leading, spacing: 3) {
                        if let kicker {
                            Text(kicker)
                                .font(Theme.Typography.Copy.captionStrong)
                                .foregroundStyle(Theme.liveRed)
                        }
                        Text(song.title)
                            .font(Theme.Typography.Copy.button)
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(2)
                        Text(song.artist)
                            .font(Theme.Typography.Copy.textSmall)
                            .foregroundStyle(Theme.subtleText)
                            .lineLimit(1)
                        if let note, !note.isEmpty {
                            Text(note)
                                .font(Theme.Typography.Copy.textSmall)
                                .foregroundStyle(Theme.subtleText)
                                .lineLimit(1)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image("SpotifyIcon")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 19, height: 19.62)
                }
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityHint(L10n.spotifyFindAction)
            .accessibilityAddTraits([.isButton, .isLink])
            .songMenu(song, source: source)

            SongHeartButton(song: song, source: source)
        }
        // The heart takes the row's whole height.
        .fixedSize(horizontal: false, vertical: true)
    }
}

@MainActor
func openSpotify(_ song: SavedSong, source: String, with openURL: OpenURLAction) {
    guard let url = spotifySearchURL(artist: song.artist, title: song.title) else { return }
    Analytics.shared.track(.spotifyOpened(showID: song.showID, source: source))
    openURL(url)
}

/// Holding a song (a right click on the Mac): Spotify and Apple Music,
/// which Apple asks for with the songs ShazamKit recognised.
private struct SongMenu: ViewModifier {
    let song: SavedSong
    let source: String
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        content
            .contextMenu {
                Button { openSpotify(song, source: source, with: openURL) } label: {
                    Label(L10n.spotifyFindAction, systemImage: "magnifyingglass")
                }
                Button(action: openAppleMusic) {
                    Label(L10n.appleMusicOpenAction, systemImage: "music.note")
                }
            }
            .accessibilityAction(named: L10n.appleMusicOpenAction, openAppleMusic)
    }

    private func openAppleMusic() {
        guard let url = Tracklist.appleMusicLink(song.appleMusicURL, artist: song.artist, title: song.title) else { return }
        Analytics.shared.track(.appleMusicOpened(showID: song.showID, source: source))
        openURL(url)
    }
}

extension View {
    func songMenu(_ song: SavedSong, source: String) -> some View {
        modifier(SongMenu(song: song, source: source))
    }
}
