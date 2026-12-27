import SwiftUI

/// Profil's "Uložené skladby" (1.8): how many, and the covers of the last
/// four. Shown without an account too.
struct SavedSongsSection: View {
    @ObservedObject private var store = SavedSongsStore.shared
    @ObservedObject private var loc = LocalizationManager.shared

    /// The Mac's column is twice as wide.
    private static let covers = Platform.isMac ? 8 : 4

    var body: some View {
        NavigationLink(value: ProfileView.Route.savedSongs) {
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                HStack(spacing: 6) {
                    Text(L10n.savedSongsTitle)
                        .font(Theme.Typography.Heading.section)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: Theme.Spacing.sm)
                    if !store.songs.isEmpty {
                        Text("\(store.songs.count)")
                            .font(Theme.Typography.Copy.body)
                            .foregroundStyle(Theme.mutedText)
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.subtleText)
                }
                if store.songs.isEmpty {
                    Text(L10n.savedSongsHint)
                        .font(Theme.Typography.Copy.textSmall)
                        .foregroundStyle(Theme.mutedText)
                        .multilineTextAlignment(.leading)
                } else {
                    HStack(spacing: Theme.Spacing.sm) {
                        ForEach(0..<Self.covers, id: \.self) { index in
                            Color.clear
                                .aspectRatio(1, contentMode: .fit)
                                .overlay {
                                    if index < store.songs.count {
                                        RemoteArtworkView(url: store.songs[index].thumbnailURL, cornerRadius: Theme.Radius.badge)
                                    }
                                }
                        }
                    }
                }
            }
            .padding(.vertical, Platform.isMac ? 0 : Theme.Spacing.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(store.songs.isEmpty ? "\(L10n.savedSongsTitle). \(L10n.savedSongsHint)" : "\(L10n.savedSongsTitle), \(L10n.songsCount(store.songs.count))")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("profile.savedSongs")
    }
}

/// The saved songs, the last one first.
struct SavedSongsView: View {
    /// To Profil, where the sign-in is.
    let onSignIn: () -> Void

    @ObservedObject private var store = SavedSongsStore.shared
    @ObservedObject private var account = AccountService.shared
    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                BackHeaderView(title: L10n.savedSongsTitle, onBack: { dismiss() })
                if store.songs.isEmpty {
                    empty
                } else {
                    if !account.isSignedIn, account.state != .loading { onDeviceNote }
                    list
                }
            }
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.top, Theme.Spacing.md)
            .padding(.bottom, 36)
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            Analytics.shared.screen(.savedSongs)
            store.scheduleSync(after: 0)
        }
    }

    private var list: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(store.songs) { song in
                VStack(spacing: 0) {
                    ListDivider()
                    let heard = L10n.savedSongHeard(show: song.showName, song.playedAt)
                    SongRow(
                        song: song, note: heard,
                        accessibilityLabel: [song.artist, song.title, heard].filter { !$0.isEmpty }.joined(separator: ", "),
                        source: "saved"
                    ) {}
                }
                .transition(.opacity)
            }
            ListDivider()
        }
        .animation(Motion.smoothOut(Motion.medium), value: store.songs)
    }

    private var onDeviceNote: some View {
        Button(action: onSignIn) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(L10n.savedSongsOnDevice)
                    .font(Theme.Typography.Copy.textSmall)
                    .foregroundStyle(Theme.mutedText)
                Text(L10n.savedSongsSignIn)
                    .font(Theme.Typography.Copy.labelBold)
                    .foregroundStyle(Theme.liveText)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.md)
            .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: Theme.Radius.toast, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var empty: some View {
        VStack(spacing: Theme.Spacing.sm) {
            Image(systemName: "heart")
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(Theme.subtleText)
                .padding(.bottom, Theme.Spacing.xs)
                .accessibilityHidden(true)
            Text(L10n.savedSongsEmptyTitle)
                .font(Theme.Typography.Heading.item)
                .foregroundStyle(Theme.textPrimary)
            Text(L10n.savedSongsEmptyBody)
                .font(Theme.Typography.Copy.body)
                .foregroundStyle(Theme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Theme.Spacing.lg)
        .padding(.top, 72)
    }
}
