import Combine
import SwiftUI
import UIKit

/// The Mac app (Mac Catalyst, "Optimize for Mac") — the same services and
/// screens as on the iPhone, put together the way a desktop app is: a
/// sidebar, a player bar along the bottom, the chat as a panel beside the
/// page (`MacShell`). See docs/mac.md; `Platform.isMac` is in Theme.swift
/// (shared with the widget).

/// The Mac's pages: everything the phone keeps in its tab bar and its Menu,
/// side by side in the sidebar.
enum MacPage: String, CaseIterable, Hashable {
    case live, program, stats
    case message
    case news, listen, about
    case profile, settings, feedback

    var title: String {
        switch self {
        case .live: return L10n.macLive
        case .program: return L10n.tabProgram
        case .stats: return L10n.tabStats
        case .message: return L10n.tabMessage
        case .news: return L10n.hubNewsRow
        case .listen: return L10n.hubListenRow
        case .about: return L10n.hubAboutRow
        case .profile: return L10n.tabProfile
        case .settings: return L10n.hubSettingsRow
        case .feedback: return L10n.hubFeedbackRow
        }
    }

    var symbol: String {
        switch self {
        case .live: return "dot.radiowaves.left.and.right"
        case .program: return "calendar"
        case .stats: return "chart.bar.fill"
        case .message: return "mic.fill"
        case .news: return "newspaper.fill"
        case .listen: return "antenna.radiowaves.left.and.right"
        case .about: return "info.circle.fill"
        case .profile: return "person.crop.circle.fill"
        case .settings: return "gearshape.fill"
        case .feedback: return "envelope.fill"
        }
    }

    var analyticsScreen: AnalyticsScreen {
        switch self {
        case .live: return .home
        case .program: return .program
        case .stats: return .stats
        case .message: return .message
        case .news: return .news
        case .listen: return .listen
        case .about: return .about
        case .profile: return .profile
        case .settings: return .settings
        case .feedback: return .feedback
        }
    }

    /// ⌘1–⌘5 in Zobrazení.
    var shortcut: KeyEquivalent? {
        switch self {
        case .live: return "1"
        case .program: return "2"
        case .stats: return "3"
        case .message: return "4"
        case .news: return "5"
        default: return nil
        }
    }
}

/// The menu bar asks the window to show a page; `RootTabView` listens.
@MainActor
final class AppNavigator {
    static let shared = AppNavigator()
    let pageRequests = PassthroughSubject<MacPage, Never>()
    #if DEBUG
    /// The store's pictures open a show's page by its id.
    let showRequests = PassthroughSubject<String, Never>()
    #endif
    private init() {}
}

/// The Mac menu bar: Rádio (play/pause), the pages and the chat under
/// Zobrazení, Nastavení under the app menu (⌘,).
struct MacCommands: Commands {
    @ObservedObject private var loc = LocalizationManager.shared

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button(L10n.hubSettingsRow) {
                AppNavigator.shared.pageRequests.send(.settings)
            }
            .keyboardShortcut(",", modifiers: .command)
        }
        CommandMenu(L10n.tabRadio) {
            Button("\(L10n.playRadio) / \(L10n.pauseRadio)") {
                AppServices.shared.player.togglePlayPause()
            }
            .keyboardShortcut("p", modifiers: .command)
        }
        CommandGroup(before: .toolbar) {
            ForEach(MacPage.allCases.filter { $0.shortcut != nil }, id: \.self) { page in
                Button(page.title) {
                    AppNavigator.shared.pageRequests.send(page)
                }
                .keyboardShortcut(page.shortcut!, modifiers: .command)
            }
            Divider()
        }
        // What the sidebar leaves out: how to listen, about, feedback.
        CommandGroup(replacing: .help) {
            Button(L10n.hubListenRow) {
                AppNavigator.shared.pageRequests.send(.listen)
            }
            Button(L10n.hubAboutRow) {
                AppNavigator.shared.pageRequests.send(.about)
            }
            Divider()
            Button(L10n.hubFeedbackRow) {
                AppNavigator.shared.pageRequests.send(.feedback)
            }
        }
        // Nothing to make, open or print.
        CommandGroup(replacing: .newItem) {}
        CommandGroup(replacing: .printItem) {}
        #if DEBUG && targetEnvironment(macCatalyst)
        // Mac App Store screenshots (with `-storeDemo YES`): the window at
        // 1440 × 900, saved at 2880 × 1800. Debug builds only.
        CommandMenu("Store") {
            Button("Okno 1440 × 900") { MacStoreSnapshot.resizeWindow() }
            Button("Uložit snímek okna") { MacStoreSnapshot.save() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
        }
        #endif
    }
}

#if DEBUG && targetEnvironment(macCatalyst)
/// Saves the window as a PNG, by default into the app container's
/// Documents/Store.
@MainActor
enum MacStoreSnapshot {
    private static var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
    }

    static func resizeWindow() {
        guard let scene = anyWindow?.windowScene else { return }
        let frame = scene.effectiveGeometry.systemFrame
        scene.requestGeometryUpdate(.Mac(systemFrame: CGRect(origin: frame.origin, size: CGSize(width: 1440, height: 900))))
    }

    static var isAutomatic: Bool { UserDefaults.standard.bool(forKey: "storeSnapshots") }
    private static var hasRun = false

    /// `-storeSnapshots YES` (with `-storeDemo YES`): all the store's
    /// pictures without a click, then quits. The window only has to be there.
    static func runIfAsked() {
        guard isAutomatic, !hasRun else { return }
        hasRun = true
        Task {
            func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
            await wait(3)
            resizeWindow()
            await wait(14)
            save("1-live")
            for (page, name) in [(MacPage.program, "2-program"), (.stats, "4-stats"), (.message, "5-message"), (.profile, "6-profile")] {
                AppNavigator.shared.pageRequests.send(page)
                await wait(4)
                save(name)
            }
            AppNavigator.shared.showRequests.send("beat-brunch-s-jaro-cossiga")
            await wait(5)
            save("3-tracklist")
            exit(0)
        }
    }

    private static var anyWindow: UIWindow? {
        keyWindow ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first { !$0.isHidden }
    }

    static func save(_ name: String? = nil) {
        guard let window = anyWindow else { return }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        // `-storeSnapshotDir <path>` (an unsigned, unsandboxed build) or
        // the container's Documents/Store.
        let folder = UserDefaults.standard.string(forKey: "storeSnapshotDir").map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Store", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stamp = Int(Date().timeIntervalSince1970 * 1000)
        try? image.pngData()?.write(to: folder.appendingPathComponent("\(name ?? "mac-\(stamp)").png"))
    }
}
#endif

extension View {
    /// A Mac page's content: up to 1100pt wide, centred, with the window's
    /// margins (`MacShell`).
    /// macOS 26 shades a scroll view's top under the window's buttons;
    /// the Mac pages have no toolbar there, so it reads as a stray band.
    @ViewBuilder
    func macHidesTopScrollEdge() -> some View {
        if #available(iOS 26.0, macCatalyst 26.0, *) {
            scrollEdgeEffectHidden(true, for: .top)
        } else {
            self
        }
    }

    func macPageColumn() -> some View {
        frame(maxWidth: 1100, alignment: .leading)
            .padding(.horizontal, Theme.Spacing.xxl)
            .frame(maxWidth: .infinity)
    }

    /// The Mac window: no title bar text (the sidebar runs up under the
    /// window's buttons) and a size the layout was made for. Does nothing
    /// on iPhone and iPad.
    func macWindowStyle() -> some View {
        #if targetEnvironment(macCatalyst)
        return background(MacWindowConfigurator().frame(width: 0, height: 0))
        #else
        return self
        #endif
    }

    /// A sheet with a whole page in it (Menu, a contest): on the Mac as
    /// large as the window allows, not the small form sheet the Mac gives
    /// by default. Nothing changes on iPhone and iPad.
    @ViewBuilder
    func macLargeSheet() -> some View {
        #if targetEnvironment(macCatalyst)
        if #available(iOS 18.0, *) {
            presentationSizing(.page)
        } else {
            self
        }
        #else
        self
        #endif
    }
}

private struct MacRootPageKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// A page shown straight from the Mac's sidebar (Nastavení, Novinky, …),
    /// which on the phone is pushed inside the Menu: nothing to go back to,
    /// so `BackHeaderView` leaves out its back button.
    var isMacRootPage: Bool {
        get { self[MacRootPageKey.self] }
        set { self[MacRootPageKey.self] = newValue }
    }
}

#if targetEnvironment(macCatalyst)
private struct MacWindowConfigurator: UIViewRepresentable {
    /// The sidebar (240), a page and the chat (400+) side by side.
    static let minimumSize = CGSize(width: 1280, height: 760)
    /// What a window opened at the minimum grows to: most of the screen,
    /// up to this.
    static let preferredSize = CGSize(width: 1600, height: 1000)

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        DispatchQueue.main.async { configure(view) }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    private func configure(_ view: UIView) {
        guard let scene = view.window?.windowScene else { return }
        if let titlebar = scene.titlebar {
            titlebar.titleVisibility = .hidden
            titlebar.toolbar = nil
        }
        scene.sizeRestrictions?.minimumSize = Self.minimumSize
        growIfSmall(scene)
        #if DEBUG
        MacStoreSnapshot.runIfAsked()
        #endif
    }

    /// The system opens a new window at the minimum size, which feels
    /// cramped: it opens at about 85 % of the screen instead, centred. A
    /// window the listener sized themselves keeps its size.
    private func growIfSmall(_ scene: UIWindowScene) {
        let frame = scene.effectiveGeometry.systemFrame
        guard frame.width <= Self.minimumSize.width + 8,
              frame.height <= Self.minimumSize.height + 16 else { return }
        let screen = scene.screen.bounds
        let size = CGSize(
            width: max(Self.minimumSize.width, min(Self.preferredSize.width, (screen.width * 0.85).rounded())),
            height: max(Self.minimumSize.height, min(Self.preferredSize.height, (screen.height * 0.85).rounded()))
        )
        let origin = CGPoint(x: ((screen.width - size.width) / 2).rounded(), y: ((screen.height - size.height) / 2).rounded())
        scene.requestGeometryUpdate(.Mac(systemFrame: CGRect(origin: origin, size: size)))
    }
}
#endif
