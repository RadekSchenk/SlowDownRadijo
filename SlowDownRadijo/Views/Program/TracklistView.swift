import SwiftUI

/// "O pořadu | Tracklist" on the show's page (1.8).
enum ShowDetailTab: Hashable {
    case about, tracklist
}

struct ShowDetailTabs: View {
    @Binding var selection: ShowDetailTab
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            tab(.about, L10n.showTabAbout)
            tab(.tracklist, L10n.showTabTracklist)
        }
        .padding(Theme.Spacing.xs)
        .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: Theme.Radius.toast, style: .continuous))
    }

    private func tab(_ tab: ShowDetailTab, _ title: String) -> some View {
        let isSelected = selection == tab
        return Button {
            withAnimation(Motion.tabsSliding) { selection = tab }
        } label: {
            Text(title)
                .font(isSelected ? Theme.Typography.Copy.bodyStrong
                                 : Theme.Typography.Copy.body)
                .foregroundStyle(isSelected ? Theme.textPrimary : Theme.subtleText)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
                            .fill(Theme.divider)
                            .matchedGeometryEffect(id: "tab", in: pill)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(tab == .about ? "show.tab.about" : "show.tab.tracklist")
    }
}

/// One broadcast's songs, with the picker of other broadcasts above.
struct ShowTracklistView: View {
    let show: Show
    @ObservedObject var model: ShowTracklistModel

    @ObservedObject private var loc = LocalizationManager.shared
    /// The radio keeps the app running in the background; the list needn't.
    @Environment(\.scenePhase) private var scenePhase
    @State private var isChoosing = false
    @State private var attempt = 0

    private struct Following: Hashable {
        let broadcast: Date?
        let attempt: Int
        let isActive: Bool
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            picker
            content
        }
        .task(id: Following(broadcast: model.selected, attempt: attempt, isActive: scenePhase != .background)) {
            if scenePhase != .background { await model.follow() }
        }
        .sheet(isPresented: $isChoosing) {
            BroadcastPickerSheet(broadcasts: model.broadcasts, selected: model.selected) { model.select($0) }
        }
    }

    @ViewBuilder
    private var picker: some View {
        if let broadcast = model.selectedBroadcast {
            let canChoose = model.broadcasts.count > 1
            Button {
                isChoosing = true
            } label: {
                HStack(spacing: Theme.Spacing.sm) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(broadcast.isLive(at: AppClock.now) ? L10n.tracklistNow : L10n.tracklistDay(broadcast.startsAt))
                            .font(Theme.Typography.Heading.item)
                            .foregroundStyle(Theme.textPrimary)
                        Text(summary(broadcast))
                            .font(Theme.Typography.Copy.label)
                            .foregroundStyle(Theme.subtleText)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    if canChoose {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                    }
                }
                .padding(.bottom, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // Not `disabled`, which would dim the date.
            .allowsHitTesting(canChoose)
            .accessibilityElement(children: .combine)
            .accessibilityRemoveTraits(canChoose ? [] : .isButton)
            .accessibilityHint(canChoose ? L10n.tracklistChooseHint : "")
            .accessibilityIdentifier("tracklist.picker")
        }
    }

    private func summary(_ broadcast: TracklistBroadcast) -> String {
        // The songs on screen, once they're here: while on air the list is
        // newer than the broadcast's own count.
        let songs = model.tracks?.count ?? broadcast.songs
        if broadcast.isLive(at: AppClock.now) {
            return L10n.tracklistLiveSummary(since: TracklistTime.text(broadcast.startsAt), songs: songs)
        }
        return "\(TracklistTime.range(broadcast)) · \(L10n.songsCount(songs))"
    }

    @ViewBuilder
    private var content: some View {
        if let tracks = model.tracks {
            if tracks.isEmpty {
                message(L10n.tracklistEmpty)
            } else {
                list(tracks)
            }
        } else if model.failed {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                message(L10n.tracklistFailed)
                SecondaryActionButton(title: L10n.statsRetry) { attempt += 1 }
            }
        } else {
            ProgressView()
                .tint(Theme.mutedText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.Spacing.xl)
        }
    }

    private func list(_ tracks: [RecognizedTrack]) -> some View {
        let isLive = model.selectedBroadcast?.isLive(at: AppClock.now) == true
        let playing = isLive ? tracks.last.flatMap { Tracklist.isPlaying($0, at: AppClock.now) ? $0.id : nil } : nil
        return LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Tracklist.rows(tracks, newestFirst: isLive)) { row in
                ListDivider()
                switch row {
                case .song(let track):
                    TracklistSongRow(track: track, isPlaying: track.id == playing, showID: show.id)
                case .gap(let minutes, _):
                    TracklistGapRow(minutes: minutes)
                }
            }
            ListDivider()
            Text(L10n.tracklistNote)
                .font(Theme.Typography.Copy.textSmall)
                .foregroundStyle(Theme.subtleText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
        }
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(Theme.Typography.Copy.body)
            .foregroundStyle(Theme.mutedText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, Theme.Spacing.sm)
    }
}

/// A song: when it started, its cover, title and artist. Opens a Spotify
/// search, as the song in the home page's header; the note beside it opens
/// Apple Music, which Apple asks for with ShazamKit's songs.
private struct TracklistSongRow: View {
    let track: RecognizedTrack
    let isPlaying: Bool
    let showID: String

    @Environment(\.openURL) private var openURL
    @ScaledMetric(relativeTo: .footnote) private var timeWidth: CGFloat = 40

    var body: some View {
        HStack(spacing: 0) {
            spotifyButton
            if let url = track.appleMusicLink {
                AppleMusicButton(url: url, artist: track.artist, title: track.title, showID: showID, source: "tracklist")
            }
        }
    }

    private var spotifyButton: some View {
        Button {
            guard let url = spotifySearchURL(artist: track.artist, title: track.title) else { return }
            Analytics.shared.track(.spotifyOpened(showID: showID, source: "tracklist"))
            openURL(url)
        } label: {
            HStack(spacing: 12) {
                Text(TracklistTime.text(track.playedAt))
                    .font(Theme.Typography.Copy.body.monospacedDigit())
                    .foregroundStyle(isPlaying ? Theme.liveRed : Theme.subtleText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(width: timeWidth, alignment: .leading)
                RemoteArtworkView(url: track.thumbnailURL, cornerRadius: 4)
                    .frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 3) {
                    if isPlaying {
                        Text(L10n.tracklistPlaying)
                            .font(Theme.Typography.Copy.captionStrong)
                            .foregroundStyle(Theme.liveRed)
                    }
                    Text(track.title)
                        .font(Theme.Typography.Copy.button)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)
                    Text(track.artist)
                        .font(Theme.Typography.Copy.textSmall)
                        .foregroundStyle(Theme.subtleText)
                        .lineLimit(1)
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
        .accessibilityLabel([isPlaying ? L10n.tracklistPlaying : TracklistTime.text(track.playedAt), track.artist, track.title].joined(separator: ", "))
        .accessibilityHint(L10n.spotifyFindAction)
        .accessibilityAddTraits([.isButton, .isLink])
    }
}

/// The note beside a recognised song: opens it in Apple Music.
struct AppleMusicButton: View {
    let url: URL
    let artist: String
    let title: String
    let showID: String?
    /// For `appleMusicOpened`: "tracklist" / "now_playing".
    let source: String

    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            Analytics.shared.track(.appleMusicOpened(showID: showID, source: source))
            openURL(url)
        } label: {
            Image(systemName: "music.note")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.subtleText)
                .frame(width: 44, height: 44, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Apple Music, \(artist), \(title)")
        .accessibilityHint(L10n.tracklistAppleMusicHint)
        .accessibilityAddTraits(.isLink)
    }
}

private struct TracklistGapRow: View {
    let minutes: Int
    @ScaledMetric(relativeTo: .footnote) private var timeWidth: CGFloat = 40

    var body: some View {
        HStack(spacing: 12) {
            Color.clear.frame(width: timeWidth, height: 1)
            Text("?")
                .font(Theme.Typography.Heading.item)
                .foregroundStyle(Theme.subtleText)
                .frame(width: 52, height: 36)
                .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                .accessibilityHidden(true)
            Text(L10n.tracklistGap(minutes: minutes))
                .font(Theme.Typography.Copy.textSmall)
                .foregroundStyle(Theme.subtleText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }
}

/// "Vysílání": the show's broadcasts by month.
private struct BroadcastPickerSheet: View {
    let broadcasts: [TracklistBroadcast]
    let selected: Date?
    let onSelect: (TracklistBroadcast) -> Void

    @Environment(\.dismiss) private var dismiss

    private var months: [(title: String, broadcasts: [TracklistBroadcast])] {
        var months: [(title: String, broadcasts: [TracklistBroadcast])] = []
        for broadcast in broadcasts {
            let title = L10n.tracklistMonth(broadcast.startsAt)
            if months.last?.title == title {
                months[months.count - 1].broadcasts.append(broadcast)
            } else {
                months.append((title, [broadcast]))
            }
        }
        return months
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(L10n.tracklistBroadcastsTitle)
                        .font(Theme.Typography.Heading.hero)
                        .foregroundStyle(Theme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    HeaderIconButton(systemName: "xmark") { dismiss() }
                        .accessibilityLabel(L10n.close)
                }
                ForEach(months, id: \.title) { month in
                    Text(month.title)
                        .font(Theme.Typography.Copy.labelBold)
                        .foregroundStyle(Theme.subtleText)
                        .padding(.top, Theme.Spacing.lg)
                        .padding(.bottom, Theme.Spacing.sm)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(month.broadcasts) { broadcast in
                        ListDivider()
                        row(broadcast)
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.top, 28)
            .padding(.bottom, Theme.Spacing.lg)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.Radius.sheet)
        .presentationBackground(Theme.statsCard)
        .appTextSizeLimit()
    }

    private func row(_ broadcast: TracklistBroadcast) -> some View {
        let isSelected = broadcast.startsAt == selected
        return Button {
            onSelect(broadcast)
            dismiss()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(broadcast.isLive(at: AppClock.now) ? L10n.tracklistNow : L10n.tracklistShortDay(broadcast.startsAt))
                        .font(Theme.Typography.Copy.button)
                        .foregroundStyle(Theme.textPrimary)
                    Text("\(TracklistTime.range(broadcast)) · \(L10n.songsCount(broadcast.songs))")
                        .font(Theme.Typography.Copy.textSmall)
                        .foregroundStyle(Theme.subtleText)
                }
                Spacer(minLength: Theme.Spacing.sm)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.liveRed)
                }
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Up to three covers laid over each other.
struct TracklistCovers: View {
    let urls: [URL]
    var size: CGFloat = 28
    /// What they lie on, for the ring between them.
    var ring: Color = Theme.background

    var body: some View {
        HStack(spacing: -size * 0.36) {
            ForEach(Array(urls.enumerated()), id: \.element) { index, url in
                RemoteArtworkView(url: url, cornerRadius: 4)
                    .frame(width: size, height: size)
                    .padding(2)
                    .background(ring, in: RoundedRectangle(cornerRadius: Theme.Radius.badge, style: .continuous))
                    .zIndex(Double(urls.count - index))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Times of the tracklist, in the station's zone: "9:05", "9:00–12:00".
enum TracklistTime {
    static func text(_ date: Date) -> String {
        let parts = ScheduleStore.stationCalendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }

    static func range(_ broadcast: TracklistBroadcast) -> String {
        "\(text(broadcast.startsAt))–\(text(broadcast.endsAt))"
    }
}
