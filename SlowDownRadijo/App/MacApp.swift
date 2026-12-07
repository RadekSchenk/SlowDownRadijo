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

/// The menu bar asks the window to show a page or the chat; `MacShell`
/// listens.
@MainActor
final class AppNavigator {
    static let shared = AppNavigator()
    let pageRequests = PassthroughSubject<MacPage, Never>()
    let chatToggles = PassthroughSubject<Void, Never>()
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
            Button(L10n.chatTitle) {
                AppNavigator.shared.chatToggles.send()
            }
            .keyboardShortcut("j", modifiers: .command)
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
    }
}

extension View {
    /// A Mac page's content: up to 1100pt wide, centred, with the window's
    /// margins (`MacShell`).
    func macPageColumn() -> some View {
        frame(maxWidth: 1100, alignment: .leading)
            .padding(.horizontal, 48)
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
    static let minimumSize = CGSize(width: 1040, height: 700)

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
    }
}
#endif
