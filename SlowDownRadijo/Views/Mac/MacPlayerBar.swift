import SwiftUI

/// The Mac's player along the bottom of the window (Figma "Mac/Přehrávač",
/// 12629:115), as in a desktop music app: what's playing on the left,
/// play/pause and the output in the middle over the show's progress, the
/// volume on the right. No sleep timer: a desktop app is closed, not
/// fallen asleep to. The chat is always beside the page (`MacShell`).
struct MacPlayerBar: View {
    @ObservedObject var nowPlaying: NowPlayingViewModel
    @ObservedObject var player: RadioPlayerService

    @ObservedObject private var loc = LocalizationManager.shared

    static let height: CGFloat = 88

    var body: some View {
        HStack(spacing: Theme.Spacing.lg) {
            nowPlayingInfo
                .frame(maxWidth: .infinity, alignment: .leading)
            controls
                .frame(minWidth: 280, idealWidth: 460, maxWidth: 460)
            volume
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, Theme.Spacing.lg)
        .frame(height: Self.height)
        .background(Theme.tabBarBackground)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.hairline(0.08))
                .frame(height: 1)
        }
    }

    // MARK: Left: the song

    private var nowPlayingInfo: some View {
        HStack(spacing: 14) {
            cover
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))

            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                HStack(spacing: Theme.Spacing.sm) {
                    Text(title)
                        .font(Theme.Typography.Copy.bodyStrong)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    MacLivePill()
                }
                Text(subtitle)
                    .font(Theme.Typography.Copy.caption)
                    .foregroundStyle(Theme.mutedText)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var cover: some View {
        if let url = nowPlaying.songArtworkURL ?? nowPlaying.trackArtworkURL {
            AsyncImage(url: url) { phase in
                if case .success(let image) = phase {
                    image.resizable().scaledToFill()
                } else {
                    showCover
                }
            }
        } else {
            showCover
        }
    }

    @ViewBuilder
    private var showCover: some View {
        if let artwork = nowPlaying.showArtwork {
            Image(uiImage: artwork).resizable().scaledToFill()
        } else if let show = nowPlaying.currentShow {
            MacShowImage(show: show, cornerRadius: 0)
        } else {
            ShowArtworkPlaceholder(cornerRadius: 0)
        }
    }

    /// The song recognised or vouched for, else the stream's title.
    private var song: NowPlayingTrack? { nowPlaying.verifiedTrack ?? nowPlaying.track }

    /// The song, or the show while the stream doesn't say.
    private var title: String {
        if let track = song {
            return track.title.isEmpty ? track.artist : track.title
        }
        return nowPlaying.showName
    }

    private var subtitle: String {
        if let track = song, !track.title.isEmpty, !track.artist.isEmpty {
            return "\(track.artist) · \(nowPlaying.showName)"
        }
        if song != nil { return nowPlaying.showName }
        return nowPlaying.currentShow?.hostName ?? "Slow Down Rádijo"
    }

    // MARK: Middle: play, the output, the show's progress

    private var controls: some View {
        VStack(spacing: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.md) {
                // Keeps play in the middle: the same width as the output.
                Color.clear.frame(width: 30, height: 30)
                playButton
                OutputPickerButton(diameter: 30)
            }

            if let show = nowPlaying.currentShow {
                HStack(spacing: 10) {
                    Text(show.start)
                    progress
                    Text(show.end)
                }
                .font(Theme.Typography.Copy.micro.monospacedDigit())
                .foregroundStyle(Theme.lavender)
            }
        }
    }

    /// While the stream connects it already shows pause (the click was
    /// heard) with a ring turning around it.
    private var playButton: some View {
        Button {
            nowPlaying.togglePlayPause()
        } label: {
            ZStack {
                Circle().fill(.white)
                Image(systemName: showsPause ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.background)
                    .offset(x: showsPause ? 0 : 1.5)
            }
            .frame(width: 40, height: 40)
            .overlay {
                if player.state == .connecting {
                    ConnectingRing()
                        .frame(width: 48, height: 48)
                }
            }
            .contentShape(Circle())
        }
        .buttonStyle(MacHoverStyle())
        .accessibilityLabel(showsPause ? L10n.pauseRadio : L10n.playRadio)
        .accessibilityIdentifier("mac.play")
    }

    private var showsPause: Bool {
        player.state == .playing || player.state == .connecting
    }

    private var progress: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.hairline(0.12))
                Capsule()
                    .fill(Theme.liveRed)
                    .frame(width: max(4, proxy.size.width * nowPlaying.showProgress))
            }
        }
        .frame(height: 4)
        .accessibilityElement()
        .accessibilityLabel(L10n.showEndsIn(MacFormat.minutes(nowPlaying.showRemainingMinutes)))
    }

    // MARK: Right: volume

    private var volume: some View {
        HStack(spacing: 10) {
            // Another of the listener's devices plays (1.6).
            PlayingElsewhereView(player: player, compact: true)
                .padding(.trailing, 12)
            Button {
                player.appVolume = player.appVolume == 0 ? 1 : 0
            } label: {
                Image(systemName: volumeSymbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.mutedText)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(MacHoverStyle())
            .accessibilityHidden(true)

            MacVolumeSlider(value: Binding(
                get: { Double(player.appVolume) },
                set: { player.appVolume = Float($0) }
            ))
            .frame(width: 120)
        }
    }

    private var volumeSymbol: String {
        switch player.appVolume {
        case 0: return "speaker.slash.fill"
        case ..<0.5: return "speaker.wave.1.fill"
        default: return "speaker.wave.2.fill"
        }
    }
}

/// The volume: a thin track filled in the app's lavender, a white knob
/// that shows on hover and while dragging — not the Mac's accent-coloured
/// system slider.
struct MacVolumeSlider: View {
    @Binding var value: Double
    @State private var isHovered = false
    @State private var isDragging = false

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let x = width * value
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.hairline(0.14)).frame(height: 4)
                Capsule()
                    .fill(isHovered || isDragging ? Theme.textPrimary : Theme.mutedText)
                    .frame(width: max(4, x), height: 4)
                Circle()
                    .fill(.white)
                    .frame(width: 12, height: 12)
                    .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                    .offset(x: min(max(0, x - 6), width - 12))
                    .opacity(isHovered || isDragging ? 1 : 0)
            }
            .frame(height: proxy.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        isDragging = true
                        value = min(1, max(0, drag.location.x / max(width, 1)))
                    }
                    .onEnded { _ in isDragging = false }
            )
        }
        .frame(height: 20)
        .onHover { isHovered = $0 }
        .animation(Motion.smoothOut(Motion.fast), value: isHovered)
        .accessibilityElement()
        .accessibilityLabel(L10n.macVolume)
        .accessibilityValue("\(Int((value * 100).rounded())) %")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(1, value + 0.1)
            case .decrement: value = max(0, value - 0.1)
            @unknown default: break
            }
        }
    }
}

/// A red arc turning around the play button while the stream connects.
private struct ConnectingRing: View {
    @State private var isTurning = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .trim(from: 0, to: 0.28)
            .stroke(Theme.liveRed, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            .rotationEffect(.degrees(isTurning ? 360 : 0))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) {
                    isTurning = true
                }
            }
            .accessibilityHidden(true)
    }
}
