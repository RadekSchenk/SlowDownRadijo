import SwiftUI

struct RootTabView: View {
    @ObservedObject private var loc = LocalizationManager.shared
    @StateObject private var scheduleStore: ScheduleStore
    @StateObject private var player: RadioPlayerService
    @StateObject private var metadataService: ICYMetadataService

    @StateObject private var nowPlayingViewModel: NowPlayingViewModel
    @StateObject private var historyViewModel: HistoryViewModel
    @StateObject private var voiceMessageViewModel: VoiceMessageViewModel
    @StateObject private var favoriteTrackStore = FavoriteTrackStore()
    @StateObject private var previewPlayer: PreviewPlayerService
    @StateObject private var statsStore: ListeningStatsStore

    /// The Statistiky page's tab tag (0 radio, 1–2 feature-flagged, 3 Vzkaz,
    /// 4 Podpora).
    private static let statsTab = 5
    /// Profil (1.3): signing in, the nickname, the account.
    private static let profileTab = 6

    /// Figma's `bottom-nav` is 70pt tall; below it the design reserves a
    /// (hidden) 19pt strip for the home indicator. A real iPhone's bottom
    /// safe area is 34pt, which would leave the labels 44pt above the screen
    /// edge instead of the design's 29pt — see `bottomNav`.
    private static let homeIndicatorZone: CGFloat = 19

    /// The window's bottom safe-area inset: 34pt on iPhones with a home
    /// indicator, 0 on those without. Read from UIKit once, in `.onAppear`,
    /// and kept in state: reading it inside `body` (as this view once did)
    /// stopped SwiftUI from updating this view on iOS 26 — taps landed, but
    /// the selected tab never changed on screen.
    @State private var bottomSafeInset: CGFloat = 0

    @State private var selectedTab = 0
    /// The Mac's page (`MacShell`), in place of the tabs.
    @State private var macPage: MacPage = .live
    /// Pages built so far (see `tabPage`).
    @State private var visitedTabs: Set<Int> = [0]
    /// Taps on the already selected tab, per tab: each one scrolls that
    /// page back to the top (`.scrollsToTopOnTabReselect()`).
    @State private var reselectCounts: [Int: Int] = [:]
    /// `init()` isn't a safe place for the autoplay side effect — SwiftUI
    /// re-invokes it (e.g. when `AppRootView` re-renders as the splash
    /// dismisses), which previously spun up a second `RadioPlayerService`
    /// and started a second, overlapping stream. The guard lives in
    /// `AppServices` (once per launch): a view's own state starts again
    /// with every new Mac window.
    /// Toggle lives in `SettingsView` — off means the user has to tap Play
    /// themselves instead of the stream starting the instant the app opens.
    @AppStorage("autoplayEnabled") private var autoplayEnabled = true
    /// The last notification tap acted on (see `ShowReminderStore.OpenRequest`).
    @State private var handledOpenRequestID: UUID?
    @ObservedObject private var chat = ChatService.shared
    @ObservedObject private var hallOfFame = HallOfFameService.shared

    init() {
        // The app's one player, schedule and now-playing state, shared with
        // CarPlay (`AppServices`).
        let services = AppServices.shared

        _scheduleStore = StateObject(wrappedValue: services.schedule)
        _player = StateObject(wrappedValue: services.player)
        _metadataService = StateObject(wrappedValue: services.metadata)
        _nowPlayingViewModel = StateObject(wrappedValue: services.nowPlaying)
        _historyViewModel = StateObject(wrappedValue: HistoryViewModel(historyStore: services.historyStore))
        _voiceMessageViewModel = StateObject(wrappedValue: VoiceMessageViewModel(radioPlayer: services.player))
        _previewPlayer = StateObject(wrappedValue: PreviewPlayerService(radioPlayer: services.player))
        _statsStore = StateObject(wrappedValue: ListeningStatsStore(scheduleStore: services.schedule))
    }

    var body: some View {
        // Our own tab container instead of `TabView`: the bottom bar is
        // hand-built (Figma `bottom-nav`), and on iOS 26 a hidden system tab
        // bar under it kept the highlight stuck on Rádio. Each page is built
        // on its first visit and then kept alive (scroll position, state),
        // only the selected one is shown.
        //
        // The pages and the bar are stacked, not overlapped: nothing of a
        // page may reach under the bar, or it takes the bar's taps.
        //
        // On the Mac the tabs are a sidebar on the left instead (docs/mac.md).
        Group {
            if Platform.isMac {
                MacShell(
                    page: $macPage,
                    scheduleStore: scheduleStore,
                    nowPlaying: nowPlayingViewModel,
                    player: player,
                    voiceMessages: voiceMessageViewModel
                )
            } else {
                VStack(spacing: 0) {
                    pages
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .toastOverlay()

                    bottomNav
                }
                // The bar reaches the screen's bottom edge itself (see `bottomNav`).
                .ignoresSafeArea(.container, edges: .bottom)
            }
        }
        .tint(Theme.liveRed)
        .environmentObject(favoriteTrackStore)
        .environmentObject(previewPlayer)
        .environmentObject(statsStore)
        .environment(\.isHostedShowOnAir, nowPlayingViewModel.currentShow?.hostName != nil)
        .onAppear {
            #if DEBUG
            StoreDemo.apply(stats: statsStore)
            #endif
            bottomSafeInset = Self.windowBottomInset()
            configureNavigationBarAppearance()
            // Autoplay: a radio app should start making sound as soon as it
            // opens, not wait for a tap — unless the user turned it off.
            let services = AppServices.shared
            if !services.hasAutoplayed {
                services.hasAutoplayed = true
                if autoplayEnabled, player.state != .playing, player.state != .connecting {
                    // Once the launch cover has faded: starting the stream
                    // activates the audio session, which can hold up the
                    // main thread — and with it the first frames — for a
                    // moment. The stream takes longer than this to connect
                    // anyway.
                    Task {
                        try? await Task.sleep(for: .milliseconds(300))
                        player.play(trigger: .autoplay)
                    }
                }
            }
            // Once per launch, like autoplay — see `NewsNotificationManager`.
            if !services.hasCheckedNewsNotifications {
                services.hasCheckedNewsNotifications = true
                Task { await NewsNotificationManager.checkForNewPost() }
            }
            ShowReminderStore.shared.reschedule()
            // The week as the web has it (special broadcasts).
            Task { await scheduleStore.refresh(force: true) }
            Analytics.shared.screen(.home)
        }
        // Back in the app: the week again, if it's a while since the last
        // look (`ScheduleStore.refreshInterval`).
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            Task { await scheduleStore.refresh() }
        }
        // A DJ invite link (`https://slowdownradijo.cz/dj/<code>`).
        .sheet(item: $chat.pendingInvite) { invite in
            HostInviteSheet(code: invite.code) {
                selectedTab = 0
                macPage = .live
                chat.requestOpen()
            }
            .appTextSizeLimit()
        }
        // Síň slávy (1.7): the first open after winning a 1st place.
        .sheet(item: $hallOfFame.congrats) { congrats in
            HofCongratsSheet(content: congrats.story)
        }
        // A tap on a "Právě začíná" notification: home, and the radio for
        // "Poslouchat".
        .onReceive(ShowReminderStore.shared.$openRequest.compactMap { $0 }) { request in
            ShowReminderStore.shared.finishOpenRequest(request)
            guard request.id != handledOpenRequestID else { return }
            handledOpenRequestID = request.id
            selectedTab = 0
            macPage = .live
            Analytics.shared.track(.showNotificationOpened(showID: request.showID, listen: request.listen))
            if request.listen, player.state != .playing {
                player.play(trigger: .notification)
            }
        }
        // The Mac's menu bar: Zobrazení → Živě, Program, … (⌘1–⌘5), ⌘, …
        .onReceive(AppNavigator.shared.pageRequests) { page in
            macPage = page
        }
        .onChange(of: selectedTab) { _, tab in
            let isFirstVisit = visitedTabs.insert(tab).inserted
            Analytics.shared.screen(Self.analyticsScreen(for: tab))
            if tab == Self.statsTab {
                Analytics.shared.track(.statsOpened(communityUnlocked: statsStore.communityUnlocked))
                // The page refreshes itself when first built; it then stays
                // alive, so later visits refresh from here.
                if !isFirstVisit {
                    Task { await statsStore.refreshAll() }
                }
            }
        }
    }

    /// The tab pages, one above the other; see `tabPage`.
    private var pages: some View {
        ZStack {
            tabPage(0) {
                HomeView(
                    nowPlaying: nowPlayingViewModel,
                    history: historyViewModel,
                    scheduleStore: scheduleStore,
                    onOpenStats: { selectedTab = Self.statsTab }
                )
            }

            if FeatureFlags.standaloneProgramTab {
                tabPage(1) { ProgramView(scheduleStore: scheduleStore) }
            }

            if FeatureFlags.nowPlayingHistoryAndFavorites {
                tabPage(2) { FavoritesView() }
            }

            tabPage(3) {
                MessageView(viewModel: voiceMessageViewModel) {
                    selectedTab = 0
                }
            }

            if FeatureFlags.supportTab {
                tabPage(4) { SupportView() }
            }

            tabPage(Self.statsTab) { StatsView() }

            tabPage(Self.profileTab) { ProfileView(scheduleStore: scheduleStore, onOpenStats: { selectedTab = Self.statsTab }) }
        }
    }

    /// One page of the tab container: built on its first visit, then kept
    /// in the hierarchy and only shown while selected.
    @ViewBuilder
    private func tabPage<Content: View>(_ tag: Int, @ViewBuilder content: () -> Content) -> some View {
        if visitedTabs.contains(tag) || selectedTab == tag {
            let isSelected = selectedTab == tag
            // No `NavigationStack`: the pages push nothing (the menu has its
            // own), and a UIKit navigation view only adds a layer that can
            // catch touches.
            content()
                .environment(\.tabReselectCount, reselectCounts[tag, default: 0])
                .opacity(isSelected ? 1 : 0)
                .allowsHitTesting(isSelected)
                .accessibilityHidden(!isSelected)
                .zIndex(isSelected ? 1 : 0)
                #if DEBUG
                // Lets the UI tests see which page is on screen.
                .overlay(alignment: .topLeading) {
                    if isSelected {
                        Color.clear
                            .frame(width: 1, height: 1)
                            .accessibilityElement()
                            .accessibilityLabel("page \(tag)")
                            .accessibilityIdentifier("page.\(tag)")
                    }
                }
                #endif
        }
    }

    /// The hand-built tab bar (Figma `bottom-nav`, node 12294:257: 40pt
    /// side insets, tabs spread across the width). Visible tabs are
    /// hardcoded (not derived from the pages above):
    /// Rádio, Statistiky, Vzkaz, Profil (Figma 12318:5147; Profil since
    /// 1.3, in the place of the hidden Podpora page). The other feature-flagged pages are
    /// kept out of the nav entirely, not just hidden from this bar.
    private var bottomNav: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Theme.hairline(0.08))
                .frame(height: 1)

            HStack(spacing: 0) {
                // Rádio, Statistiky, Vzkaz, Profil (Figma bottom-nav, 1.3):
                // Profil took the place of the hidden Podpora.
                tabBarButton(tag: 0, title: L10n.tabRadio, image: "TabIconRadio")
                Spacer(minLength: 0)
                tabBarButton(tag: Self.statsTab, title: L10n.tabStats, image: "TabIconStats")
                Spacer(minLength: 0)
                tabBarButton(tag: 3, title: L10n.tabMessage, image: "TabIconMessage")
                Spacer(minLength: 0)
                tabBarButton(tag: Self.profileTab, title: L10n.tabProfile, image: "TabIconProfile")
            }
            .padding(.horizontal, DesignTokens.Layout.tabBarSidePadding)
            .padding(.top, 10)
            .padding(.bottom, 6)
            // Tablets: the tabs stay over the content column, the bar's
            // background runs edge to edge.
            .contentColumn()
        }
        // The bar runs to the screen's bottom edge (`body` ignores the bottom
        // safe area); below the tabs it keeps the design's 19pt home-indicator
        // strip instead of the real 34pt safe area.
        .padding(.bottom, bottomSafeInset > 0 ? Self.homeIndicatorZone : 0)
        .background(Theme.tabBarBackground)
        // Like the system tab bar: the labels stop growing past the larger
        // text sizes (four of them no longer fit across the screen and
        // pushed every page wider than it), and a long press shows the tab
        // enlarged instead (Large Content Viewer).
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// See `bottomSafeInset`. Never call from `body`.
    private static func windowBottomInset() -> CGFloat {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        return (windows.first(where: \.isKeyWindow) ?? windows.first)?.safeAreaInsets.bottom ?? 0
    }

    private static func analyticsScreen(for tab: Int) -> AnalyticsScreen {
        switch tab {
        case 3: return .message
        case 4: return .support
        case statsTab: return .stats
        case profileTab: return .profile
        default: return .home
        }
    }

    /// A tap on a tab: shows its page, or scrolls the shown page to the top.
    private func select(_ tag: Int) {
        if selectedTab == tag {
            reselectCounts[tag, default: 0] += 1
        } else {
            selectedTab = tag
        }
    }

    private func tabBarButton(tag: Int, title: String, image: String) -> some View {
        let isSelected = selectedTab == tag
        return Button {
            select(tag)
        } label: {
            // 22pt icons, 11pt Bold labels 4pt below: a step under the
            // page's 13pt labels, so the bar frames the page instead of
            // competing with it.
            VStack(spacing: Theme.Spacing.xs) {
                Image(image)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
                Text(title)
                    .font(Theme.Typography.Manrope.bold(size: 11))
                    .frame(height: 15)
            }
            .foregroundStyle(isSelected ? Theme.liveRed : Theme.tabBarUnselected)
            // The whole tab is tappable, not just the icon and label glyphs.
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer {
            Image(image).renderingMode(.template)
            Text(title)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("tab.\(tag)")
    }

    private func configureNavigationBarAppearance() {
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        navAppearance.backgroundColor = UIColor(Theme.background)
        navAppearance.titleTextAttributes = [
            .foregroundColor: UIColor.white,
            .font: Theme.Typography.Manrope.uiFont(weight: "Bold", size: 17)
        ]
        navAppearance.largeTitleTextAttributes = [
            .foregroundColor: UIColor.white,
            .font: Theme.Typography.Manrope.uiFont(weight: "ExtraBold", size: 34)
        ]
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
    }
}
