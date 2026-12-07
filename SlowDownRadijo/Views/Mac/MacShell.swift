import SwiftUI

/// The Mac window (docs/mac.md, Figma "Mac app · návrh 3"): the sidebar on
/// the left, the page in the middle, the chat as a panel on the right
/// (⌘J, it stays open from page to page) and the player across the bottom.
struct MacShell: View {
    @Binding var page: MacPage
    @ObservedObject var scheduleStore: ScheduleStore
    @ObservedObject var nowPlaying: NowPlayingViewModel
    @ObservedObject var player: RadioPlayerService
    let voiceMessages: VoiceMessageViewModel

    @EnvironmentObject private var stats: ListeningStatsStore
    @ObservedObject private var loc = LocalizationManager.shared
    /// Pages built so far; each stays alive once built (scroll, state).
    @State private var visited: Set<MacPage> = [.live]
    @AppStorage("mac.chatOpen") private var isChatOpen = false
    /// The show the Program page opens.
    @State private var programSelection: Show?

    static let chatWidth: CGFloat = 340

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                MacSidebar(page: page, select: select)

                pages
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .toastOverlay()

                if isChatOpen {
                    ChatSheetView(nowPlaying: nowPlaying, scheduleStore: scheduleStore, onClose: { setChat(open: false) })
                        .frame(width: Self.chatWidth)
                        .frame(maxHeight: .infinity)
                        .background(Theme.statsCard)
                        .overlay(alignment: .leading) {
                            Rectangle().fill(Theme.hairline(0.08)).frame(width: 1)
                        }
                        .transition(.move(edge: .trailing))
                }
            }

            MacPlayerBar(
                nowPlaying: nowPlaying,
                player: player,
                scheduleStore: scheduleStore,
                isChatOpen: isChatOpen,
                toggleChat: { setChat(open: !isChatOpen, source: "mac_player_bar") }
            )
        }
        .background(Theme.background)
        // Switches as on the phone, not the Mac's small checkboxes.
        .toggleStyle(.switch)
        .ignoresSafeArea()
        .onReceive(AppNavigator.shared.chatToggles) { _ in
            setChat(open: !isChatOpen, source: "mac_shortcut")
        }
        // "Otevřít chat" after linking a DJ account.
        .onReceive(ChatService.shared.$openRequestID.compactMap { $0 }) { _ in
            setChat(open: true, source: "invite")
        }
        .onChange(of: page) { _, newPage in
            visited.insert(newPage)
            Analytics.shared.screen(newPage.analyticsScreen)
            if newPage == .stats {
                Analytics.shared.track(.statsOpened(communityUnlocked: stats.communityUnlocked))
                Task { await stats.refreshAll() }
            }
        }
    }

    private func select(_ target: MacPage) {
        page = target
    }

    private func setChat(open: Bool, source: String = "mac") {
        guard open != isChatOpen else { return }
        if open {
            Analytics.shared.track(.chatOpened(source: source, account: AccountService.shared.analyticsAccount))
            Analytics.shared.screen(.chat)
        }
        withAnimation(Motion.smoothOut(Motion.fast)) { isChatOpen = open }
    }

    // MARK: Pages

    private var pages: some View {
        ZStack {
            pageView(.live) {
                MacLiveView(
                    nowPlaying: nowPlaying,
                    scheduleStore: scheduleStore,
                    openPage: select,
                    openShow: { show in
                        programSelection = show
                        select(.program)
                    }
                )
            }
            pageView(.program) {
                MacProgramView(scheduleStore: scheduleStore, nowPlaying: nowPlaying, selection: $programSelection)
            }
            pageView(.stats) { StatsView() }
            pageView(.message) {
                MessageView(viewModel: voiceMessages) { select(.live) }
            }
            pageView(.news) { stack(column: true) { NewsListView() } }
            pageView(.listen) { stack(column: true) { ListenView() } }
            pageView(.about) { stack(column: true) { AboutView() } }
            pageView(.feedback) { stack(column: true) { FeedbackView() } }
            pageView(.settings) { stack { SettingsView() } }
            pageView(.profile) {
                ProfileView(scheduleStore: scheduleStore, onOpenStats: { select(.stats) })
            }
        }
    }

    /// A page from the phone's Menu, which pushes inside it: its own stack,
    /// with no back button at the top (`isMacRootPage`).
    /// `column`: a reading width (760) for pages made for the phone.
    private func stack<Content: View>(column: Bool = false, @ViewBuilder _ content: () -> Content) -> some View {
        NavigationStack {
            content()
                .toolbar(.hidden, for: .navigationBar)
                .frame(maxWidth: column ? 760 : .infinity)
                .padding(.top, column ? 24 : 0)
                .frame(maxWidth: .infinity)
                .background(Theme.background)
        }
        .environment(\.isMacRootPage, true)
    }

    @ViewBuilder
    private func pageView<Content: View>(_ target: MacPage, @ViewBuilder content: () -> Content) -> some View {
        if visited.contains(target) || page == target {
            let isSelected = page == target
            content()
                .opacity(isSelected ? 1 : 0)
                .allowsHitTesting(isSelected)
                .accessibilityHidden(!isSelected)
                .zIndex(isSelected ? 1 : 0)
        }
    }
}
