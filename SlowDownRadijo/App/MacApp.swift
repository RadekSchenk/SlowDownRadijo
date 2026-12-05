import Combine
import SwiftUI
import UIKit

/// The Mac app (Mac Catalyst, "Optimize for Mac") — the iPhone/iPad app's
/// code with a Mac layout on top: a sidebar instead of the bottom tab bar,
/// larger text, a wider column, the Rádio menu and keyboard shortcuts.
/// See docs/mac.md; `Platform.isMac` is in Theme.swift (shared with the
/// widget).

/// The app's pages, as the sidebar and the menu bar address them
/// (`RootTabView`'s tab tags).
enum AppPage: Int, CaseIterable {
    case radio = 0
    case stats = 5
    case message = 3
    case profile = 6

    var title: String {
        switch self {
        case .radio: return L10n.tabRadio
        case .stats: return L10n.tabStats
        case .message: return L10n.tabMessage
        case .profile: return L10n.tabProfile
        }
    }

    var icon: String {
        switch self {
        case .radio: return "TabIconRadio"
        case .stats: return "TabIconStats"
        case .message: return "TabIconMessage"
        case .profile: return "TabIconProfile"
        }
    }

    /// ⌘1–⌘4, in the sidebar's order.
    var shortcut: KeyEquivalent {
        switch self {
        case .radio: return "1"
        case .stats: return "2"
        case .message: return "3"
        case .profile: return "4"
        }
    }

    /// The sidebar's (and the iPhone tab bar's) order.
    static let ordered: [AppPage] = [.radio, .stats, .message, .profile]
}

/// The menu bar asks the window to show a page; `RootTabView` listens.
@MainActor
final class AppNavigator {
    static let shared = AppNavigator()
    let pageRequests = PassthroughSubject<AppPage, Never>()
    private init() {}
}

/// The Mac menu bar: Rádio (play/pause) and the pages under Zobrazení.
struct MacCommands: Commands {
    @ObservedObject private var loc = LocalizationManager.shared

    var body: some Commands {
        CommandMenu(L10n.tabRadio) {
            Button("\(L10n.playRadio) / \(L10n.pauseRadio)") {
                AppServices.shared.player.togglePlayPause()
            }
            .keyboardShortcut("p", modifiers: .command)
        }
        CommandGroup(before: .toolbar) {
            ForEach(AppPage.ordered, id: \.self) { page in
                Button(page.title) {
                    AppNavigator.shared.pageRequests.send(page)
                }
                .keyboardShortcut(page.shortcut, modifiers: .command)
            }
            Divider()
        }
        // Nothing to make, open or print.
        CommandGroup(replacing: .newItem) {}
        CommandGroup(replacing: .printItem) {}
    }
}

extension View {
    /// The Mac window: no title bar text (the page draws its own header,
    /// which runs up under the traffic lights) and a size the layout
    /// was made for. Does nothing on iPhone and iPad.
    func macWindowStyle() -> some View {
        #if targetEnvironment(macCatalyst)
        return background(MacWindowConfigurator().frame(width: 0, height: 0))
        #else
        return self
        #endif
    }
}

extension View {
    /// A sheet with a whole page in it (Menu, the chat, a show, a contest):
    /// on the Mac as large as the window allows, not the small form sheet
    /// the Mac gives by default. Nothing changes on iPhone and iPad.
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

#if targetEnvironment(macCatalyst)
private struct MacWindowConfigurator: UIViewRepresentable {
    static let minimumSize = CGSize(width: 860, height: 640)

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
