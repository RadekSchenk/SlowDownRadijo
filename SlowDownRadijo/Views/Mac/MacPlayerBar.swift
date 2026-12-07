import SwiftUI

/// The Mac's player along the bottom of the window (Figma "Mac/Přehrávač",
/// 12629:115), as in a desktop music app: what's playing on the left,
/// play/pause with the sleep timer and the output in the middle over the
/// show's progress, the volume and the chat on the right.
struct MacPlayerBar: View {
    @ObservedObject var nowPlaying: NowPlayingViewModel
    @ObservedObject var player: RadioPlayerService
    @ObservedObject var scheduleStore: ScheduleStore
    let isChatOpen: Bool
    let toggleChat: () -> Void

    @ObservedObject private var loc = LocalizationManager.shared

    static let height: CGFloat = 88

    var body: some View {
        HStack(spacing: 24) {
            nowPlayingInfo
                .frame(maxWidth: .infinity, alignment: .leading)
            controls
                .frame(width: 520)
            trailing
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 20)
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
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(Theme.Typography.Manrope.extraBold(size: 14, relativeTo: .headline))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    MacLivePill()
                }
                Text(subtitle)
                    .font(Theme.Typography.Manrope.semibold(size: 12, relativeTo: .subheadline))
                    .foregroundStyle(Theme.mutedText)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var cover: some View {
        if let url = nowPlaying.trackArtworkURL {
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

    /// The song, or the show while the stream doesn't say.
    private var title: String {
        if let track = nowPlaying.track {
            return track.title.isEmpty ? track.artist : track.title
        }
        return nowPlaying.showName
    }

    private var subtitle: String {
        if let track = nowPlaying.track, !track.title.isEmpty, !track.artist.isEmpty {
            return "\(track.artist) · \(nowPlaying.showName)"
        }
        if nowPlaying.track != nil { return nowPlaying.showName }
        return nowPlaying.currentShow?.hostName ?? "Slow Down Rádijo"
    }

    // MARK: Middle: play, the timer, the output, the show's progress

    private var controls: some View {
        VStack(spacing: 8) {
            HStack(spacing: 20) {
                SleepTimerButton(player: player, currentShowEndDate: nowPlaying.currentShowEndDate)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(maxWidth: .infinity, alignment: .trailing)

                playButton

                OutputPickerButton(diameter: 34)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let show = nowPlaying.currentShow {
                HStack(spacing: 10) {
                    Text(show.start)
                    progress
                    Text(show.end)
                }
                .font(Theme.Typography.Manrope.semibold(size: 11, relativeTo: .caption).monospacedDigit())
                .foregroundStyle(Theme.lavender)
            }
        }
    }

    private var playButton: some View {
        Button {
            nowPlaying.togglePlayPause()
        } label: {
            ZStack {
                Circle().fill(.white)
                if player.state == .connecting {
                    ProgressView().tint(Theme.background).controlSize(.small)
                } else {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Theme.background)
                        .offset(x: isPlaying ? 0 : 1.5)
                }
            }
            .frame(width: 40, height: 40)
        }
        .buttonStyle(MacHoverStyle())
        .accessibilityLabel(isPlaying ? L10n.pauseRadio : L10n.playRadio)
        .accessibilityIdentifier("mac.play")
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

    private var isPlaying: Bool { player.state == .playing }

    // MARK: Right: volume and chat

    private var trailing: some View {
        HStack(spacing: 18) {
            HStack(spacing: 8) {
                Image(systemName: player.appVolume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.mutedText)
                    .frame(width: 18)
                Slider(value: Binding(
                    get: { Double(player.appVolume) },
                    set: { player.appVolume = Float($0) }
                ), in: 0...1)
                .tint(Theme.textPrimary)
                .frame(width: 110)
            }

            Button(action: toggleChat) {
                HStack(spacing: 7) {
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text(L10n.chatTitle)
                        .font(Theme.Typography.Manrope.extraBold(size: 13, relativeTo: .subheadline))
                }
                .foregroundStyle(isChatOpen ? Theme.liveRed : Theme.textPrimary)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(
                    isChatOpen ? Theme.liveRed.opacity(0.16) : Theme.hairline(0.08),
                    in: Capsule()
                )
                .contentShape(Capsule())
            }
            .buttonStyle(MacHoverStyle())
            .help(L10n.macToggleChat)
            .accessibilityLabel(L10n.macToggleChat)
            .accessibilityAddTraits(isChatOpen ? .isSelected : [])
            .accessibilityIdentifier("mac.chat")
        }
    }
}
