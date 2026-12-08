import SwiftUI
import UIKit

/// The bell next to a show in the Pořady list: follow / unfollow its start
/// notification (`ShowReminderStore`), confirmed by a toast.
///
/// Motion from the transitions.dev library: the outline and filled bell
/// swap with P5 (icon swap); switching on also rings the bell once — P12's
/// shake (+, −, +, settle, 280ms) applied as a swing around the bell's top.
/// Reduce Motion keeps only the swap.
struct ReminderBellButton: View {
    let show: Show
    /// The glyph's point size; the tap area stays 44 × 38.
    var glyphSize: CGFloat = 19

    @ObservedObject private var reminders = ShowReminderStore.shared
    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ringCount = 0
    @State private var taps = 0

    var body: some View {
        let isOn = reminders.isFollowing(show)

        Button {
            Task { await toggle() }
        } label: {
            ZStack {
                Image(systemName: isOn ? "bell.fill" : "bell")
                    .id(isOn)
                    .transition(.iconSwap)
            }
            .font(.system(size: glyphSize, weight: .semibold))
            .foregroundStyle(isOn ? Theme.liveRed : Theme.mutedText)
            .keyframeAnimator(initialValue: 0.0, trigger: ringCount) { content, angle in
                content.rotationEffect(.degrees(angle), anchor: .top)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(16, duration: 0.08)
                    CubicKeyframe(-16, duration: 0.08)
                    CubicKeyframe(10, duration: 0.06)
                    CubicKeyframe(0, duration: 0.06)
                }
            }
            .animation(Motion.iconSwap, value: isOn)
            .frame(width: 44, height: 38)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // A firmer tick when a reminder is set, a light one when removed —
        // only for taps on this bell, not changes made elsewhere.
        .sensoryFeedback(trigger: taps) { _, _ in
            reminders.isFollowing(show) ? .success : .impact(weight: .light)
        }
        .accessibilityLabel(L10n.reminderBellLabel(show: show.displayTitle))
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }

    private func toggle() async {
        let outcome = await reminders.toggle(show)
        switch outcome {
        case .enabled:
            taps += 1
            Analytics.shared.track(.showReminderChanged(showID: show.id, isOn: true, source: "bell"))
            if !reduceMotion { ringCount += 1 }
            ToastCenter.shared.show(.init(
                systemImage: "bell.fill",
                message: L10n.reminderOnToast(show: show.displayTitle, next: reminders.nextAiringLabel(for: show))
            ))
        case .disabled:
            taps += 1
            Analytics.shared.track(.showReminderChanged(showID: show.id, isOn: false, source: "bell"))
            ToastCenter.shared.show(.init(
                systemImage: "bell.slash",
                message: L10n.reminderOffToast(show: show.displayTitle)
            ))
        case .notAllowed:
            ToastCenter.shared.show(.notificationsBlocked)
        }
    }
}

extension ToastCenter.Toast {
    /// Notifications are off for the app in iOS (or, on the Mac, in System
    /// Settings): say so, offer the way there.
    @MainActor
    static var notificationsBlocked: ToastCenter.Toast {
        .init(
            systemImage: "bell.slash",
            message: notificationsBlockedMessage,
            actionTitle: L10n.openSettingsAction,
            action: {
                openNotificationSettings()
            }
        )
    }
}

/// "Notifications are off" in the words of the platform the app runs on.
@MainActor
var notificationsBlockedMessage: String {
    Platform.isMac ? L10n.notificationsBlockedToastMac : L10n.notificationsBlockedToast
}

/// The app's notification settings: its page in iOS Settings, on the Mac its
/// entry under Notifications in System Settings (iOS's link opens nothing
/// there).
@MainActor
func openNotificationSettings() {
    let link = Platform.isMac
        ? "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(Bundle.main.bundleIdentifier ?? "")"
        : UIApplication.openNotificationSettingsURLString
    if let url = URL(string: link) {
        UIApplication.shared.open(url)
    }
}
