import SwiftUI

/// The Mac window (docs/mac.md, Figma "Mac app · návrh 3"): the sidebar on
/// the left, the page in the middle, the chat always on the right and the
/// player across the bottom.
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
    /// The show the Program page opens.
    @State private var programSelection: Show?

    /// The chat is where listeners do things (the page beside it mostly
    /// shows): it takes about 40 % of what the sidebar leaves, 400–560 pt.
    static func chatWidth(window: CGFloat) -> CGFloat {
        min(560, max(400, ((window - MacSidebar.width) * 0.4).rounded()))
    }

    var body: some View {
        GeometryReader { proxy in
            content(chatWidth: Self.chatWidth(window: proxy.size.width))
        }
        .ignoresSafeArea()
    }

    private func content(chatWidth: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                MacSidebar(page: page, select: select)

                // A page narrower than its content is cut on the right,
                // never pushed under the sidebar.
                pages
                    .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .clipped()
                    .toastOverlay()

                // Always there: the station's conversation runs beside
                // whatever the listener is looking at.
                ChatSheetView(nowPlaying: nowPlaying, scheduleStore: scheduleStore, isPanel: true)
                    .frame(width: chatWidth)
                    .frame(maxHeight: .infinity)
                    .background(Theme.statsCard)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(Theme.hairline(0.08)).frame(width: 1)
                    }
            }

            MacPlayerBar(nowPlaying: nowPlaying, player: player)
        }
        .background(Theme.background)
        // Switches as on the phone, not the Mac's small checkboxes.
        .toggleStyle(.switch)
        .ignoresSafeArea()
        .onAppear { Analytics.shared.screen(.chat) }
        #if DEBUG
        .onReceive(AppNavigator.shared.showRequests) { id in
            select(.program)
            programSelection = scheduleStore.days.flatMap(\.shows).first { $0.id == id }
        }
        #endif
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
        // Program in the sidebar is the list, also from a show's page.
        if target == .program { programSelection = nil }
        page = target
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
                        select(.program)
                        programSelection = show
                    }
                )
            }
            pageView(.program) {
                MacProgramView(scheduleStore: scheduleStore, nowPlaying: nowPlaying, selection: $programSelection)
            }
            // Its own stack: "Všichni vítězové ›" opens Síň slávy inside the
            // page (with a back arrow), not as a sheet over the window.
            pageView(.stats) {
                NavigationStack {
                    StatsView()
                        .toolbar(.hidden, for: .navigationBar)
                }
            }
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
