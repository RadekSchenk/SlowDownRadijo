import Combine
import Foundation
import PostHog
import UIKit

/// Anonymous product analytics: which parts of the app get used. One door
/// for the whole app (`Analytics.shared.track(_:)`); PostHog (EU cloud) is
/// behind it today, Google Analytics can join later without touching the
/// call sites. Event names and properties live in `AnalyticsEvent` and are
/// documented in `docs/analytics-events.md`.
///
/// **Consent first.** Nothing is sent until the listener says yes — the
/// gentle card on the home screen (`AnalyticsConsentCard` in `HomePromptCard.swift`) or the switch in
/// Settings. PostHog starts opted out and is opted in only then.
///
/// **What it isn't.** Listening time per listener and show already lives in
/// the listening stats (Supabase) and is not duplicated here; no autocapture
/// of taps, no session replay, no surveys, no person profiles, no
/// swizzling (it would wrap our own notification delegate), no advertising
/// identifiers. The PostHog id is its own random id, unrelated to the
/// anonymous id of the listening stats.
@MainActor
final class Analytics: ObservableObject {
    static let shared = Analytics()

    enum Consent: String {
        case unknown, granted, denied
    }

    @Published private(set) var consent: Consent

    /// Public, write-only project key — made to ship inside apps.
    private static let projectToken = "phc_wQbQcZR2RkojLQUaCsokAx6wqnkr7sK5XqH37bKoaPUb"
    private static let host = "https://eu.i.posthog.com"
    /// Bumped when an event's meaning changes (see the event list).
    private static let schemaVersion = 1

    private static let consentKey = "analytics.consent"
    private static let launchCountKey = "analytics.launchCount"
    /// The consent card appears from this launch on — a first-time listener
    /// gets to know the app before being asked anything.
    private static let askFromLaunch = 3
    /// Coming back after this long counts as opening the app again.
    private static let reopenAfter: TimeInterval = 30 * 60

    private var isConfigured = false
    private var backgroundedAt: Date?
    private var cancellables = Set<AnyCancellable>()

    private init() {
        consent = Consent(rawValue: UserDefaults.standard.string(forKey: Self.consentKey) ?? "") ?? .unknown
    }

    /// Call once at launch.
    func configure() {
        guard !isConfigured else { return }
        isConfigured = true

        let config = PostHogConfig(projectToken: Self.projectToken, host: Self.host)
        config.optOut = consent != .granted
        config.enableSwizzling = false
        config.captureApplicationLifecycleEvents = false
        config.captureScreenViews = false
        config.preloadFeatureFlags = false
        config.sendFeatureFlagEvent = false
        config.personProfiles = .never
        config.sessionReplay = false
        config.surveys = false
        config.setBeforeSend(Self.stripDeviceDetails)
        PostHogSDK.shared.setup(config)
        applyConsentToSDK()

        let launches = UserDefaults.standard.integer(forKey: Self.launchCountKey) + 1
        UserDefaults.standard.set(launches, forKey: Self.launchCountKey)

        track(.appOpened(kind: "cold"))

        NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)
            .sink { [weak self] _ in self?.backgroundedAt = Date() }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)
            .sink { [weak self] _ in
                guard let self, let since = self.backgroundedAt,
                      Date().timeIntervalSince(since) >= Self.reopenAfter else { return }
                self.track(.appOpened(kind: "warm"))
            }
            .store(in: &cancellables)
    }

    /// The SDK adds the exact hardware model ("iPhone16,1") and its name;
    /// the device type (phone / tablet) and OS version are enough for us.
    nonisolated private static func stripDeviceDetails(_ event: PostHogEvent) -> PostHogEvent? {
        event.properties.removeValue(forKey: "$device_model")
        event.properties.removeValue(forKey: "$device_name")
        return event
    }

    // MARK: - Consent

    /// Time to show the consent card: not asked yet, and not on the first
    /// couple of launches.
    var shouldAskForConsent: Bool {
        consent == .unknown && UserDefaults.standard.integer(forKey: Self.launchCountKey) >= Self.askFromLaunch
    }

    var isEnabled: Bool { consent == .granted }

    func setConsent(_ granted: Bool) {
        consent = granted ? .granted : .denied
        UserDefaults.standard.set(consent.rawValue, forKey: Self.consentKey)
        applyConsentToSDK()
        if granted {
            // So the session the listener agreed in counts too.
            track(.appOpened(kind: "consent"))
        } else {
            // Drop what was queued and forget the id.
            PostHogSDK.shared.reset()
            applyConsentToSDK()
        }
    }

    private func applyConsentToSDK() {
        let sdk = PostHogSDK.shared
        if consent == .granted, sdk.isOptOut() {
            sdk.optIn()
        } else if consent != .granted, !sdk.isOptOut() {
            sdk.optOut()
        }
    }

    // MARK: - Events

    func track(_ event: AnalyticsEvent) {
        guard isConfigured, consent == .granted else { return }
        var properties = event.properties
        properties["language"] = LocalizationManager.shared.language.rawValue
        properties["schema_version"] = Self.schemaVersion
        PostHogSDK.shared.capture(event.name, properties: properties)
    }

    func screen(_ name: AnalyticsScreen) {
        track(.screenViewed(name))
    }
}

/// Screens as they appear in the data.
enum AnalyticsScreen: String {
    case home, message, stats, support, profile, menu, settings, showReminders = "show_reminders", news
    /// Sheets and pages added in 1.3 and 1.4.
    case chat, contest, radioAlarm = "radio_alarm", feedback
    /// 1.5: Menu → Jak nás pustit, Menu → O rádiu.
    case listen, about
    /// The Mac app's Program page (docs/mac.md); phones show the programme
    /// on home.
    case program
    /// 1.8: Profil → Uložené skladby.
    case savedSongs = "saved_songs"
}

/// Every event the app sends — names and properties in one place, the same
/// for iOS and (later) Android. No free text, no song titles, nothing that
/// leads to a person; durations are rounded.
enum AnalyticsEvent {
    /// `kind`: "cold" (launch), "warm" (back after 30+ minutes), "consent".
    case appOpened(kind: String)
    case screenViewed(AnalyticsScreen)
    case languageChanged(to: String)

    /// `trigger`: see `RadioPlayerService.PlayTrigger`. `output`: the kind
    /// of output it plays on (`AudioOutput.kind`), never its name.
    /// `stream`: `mp3` / `aac`; `quality`: the setting, `auto` / `high` / `low`.
    case playbackStarted(trigger: String, showID: String?, connectMilliseconds: Int?, output: String, stream: String, quality: String)
    /// `reason`: see `RadioPlayerService.StopReason`.
    case playbackStopped(seconds: Int, reason: String, showID: String?, reconnects: Int, output: String)
    /// `stage`: "connecting" (never started) or "interrupted" (dropped while playing).
    case playbackFailed(stage: String, showID: String?)
    case sleepTimerSet(option: String)
    /// "Hraje na: …" tapped, the system output picker opening.
    case outputPickerOpened(output: String)
    /// The output changed kind (`AudioOutput.kind`) — through the picker,
    /// Control Center, or headphones and cars coming and going.
    case outputChanged(from: String, to: String, playing: Bool)

    /// `source`: "bell" (Pořady list) or "settings".
    case showReminderChanged(showID: String, isOn: Bool, source: String)
    case showNotificationOpened(showID: String?, listen: Bool)
    /// `source`: "now_playing" (the home page's header), "tracklist" or "saved".
    case spotifyOpened(showID: String?, source: String)
    /// `target`: "whatsapp", "youtube", "threads", "instagram", "facebook".
    case linkOpened(target: String)

    case statsOpened(communityUnlocked: Bool)
    case supportLinkOpened(platform: String)
    /// `email` (1.8): none, typed (written in Vzkaz), account.
    case messageSent(success: Bool, seconds: Int, email: String = "none")
    /// `email` (1.5): "none", "typed" (written in the form) or "account".
    case feedbackSent(success: Bool, email: String = "none")
    // Chat (1.3). Never the text, the names or who wrote what.
    // `account`: none, anonymous, registered (`AccountService.analyticsAccount`).
    /// `source`: home_section, home_field, invite.
    case chatOpened(source: String, account: String)
    /// `kind`: text, emoji, starter; `first`: the listener's first message ever;
    /// `is_reply`: answers another message (1.4).
    case chatMessageSent(kind: String, success: Bool, first: Bool, account: String, isReply: Bool = false)
    /// Started answering a message (1.4). `source`: swipe, menu, accessibility.
    case chatReplyStarted(source: String)
    /// The listener changed the text of their own message (1.7). Never
    /// which message or what it says.
    case chatMessageEdited(success: Bool, account: String)
    /// A reaction picked or taken back (1.5). `source`: "chip", "menu",
    /// "after_nickname". Never which message or whose.
    case chatReaction(emoji: String, added: Bool, source: String, account: String)
    /// The radio moved to this device while another one of the same
    /// account played (`ListeningDevicesService`). `from` / `to`: iphone,
    /// ipad, mac, android_phone, android_tablet; `source`: "banner"
    /// ("Pustit tady") or "play" (the play button, the lock screen…).
    case playbackHandoff(from: String, to: String, source: String)
    /// The other app offered (1.6): the Mac app on phones, the phone apps on
    /// the Mac. `target`: mac, phone; `placement`: menu, settings, live_card;
    /// `action`: shown, opened (the QR codes), shared (the link sent),
    /// dismissed (the card closed).
    case crossAppPromo(action: String, target: String, placement: String)
    /// A show's page or a host's profile opened (1.5).
    case showOpened(showID: String)
    /// A show's Tracklist (1.8). `source`: home ("Hráli …" under a show that
    /// was on), tab (on the show's page).
    case tracklistOpened(showID: String, source: String)
    /// A song of a tracklist opened in Apple Music.
    case appleMusicOpened(showID: String?, source: String)
    /// The heart beside a song (1.8). `source`: "now_playing", "tracklist",
    /// "saved" (the list). Never which song.
    case songSaved(showID: String?, source: String)
    case songUnsaved(showID: String?, source: String)
    case hostOpened(hostID: String)
    /// "Tvoje přezdívka" before the first message.
    case chatNicknamePromptShown
    /// `when`: first_message, change.
    case chatNicknameSet(when: String)
    /// `reason`: nickname_change, profile_card, profile_empty, report.
    case registrationPromptShown(reason: String)
    /// The anonymous listener became a Slowrider (the key conversion).
    case accountRegistered(method: String, source: String, hadNickname: Bool)
    /// Signed in to an account that already existed ("Už máš účet?").
    case accountSignedIn(method: String, source: String)
    case accountDeleted(registered: Bool)
    case profileDashboardViewed(weeksMember: Int)
    /// Superadmin (Profil → Správa chatu).
    case adminInviteCreated(fromProgramme: Bool)
    /// `via`: share, copy.
    case adminInviteShared(via: String)
    case adminHostUnlinked
    /// `action`: add, remove.
    case adminAdminsChanged(action: String)
    /// `action`: pin, unpin, delete, restore, mute, unmute, block.
    case chatModerated(action: String, minutes: Int?)
    case chatReported
    case chatUserHidden
    case djInviteOpened(valid: Bool?)
    /// Contests (1.3): the home card and the answer.
    case contestInfoboxShown(contestID: Int64)
    case contestInfoboxTapped(contestID: Int64)
    case contestInfoboxDismissed(contestID: Int64)
    /// `error`: closed, alreadyEntered, answerInvalid, phoneInvalid,
    /// accountRequired, offline, other.
    case contestEntrySubmitted(contestID: Int64, answerType: String, success: Bool, error: String?)
    /// Admins (Profil → Správa → Soutěže).
    case adminContestCreated(answerType: String, winners: Int)
    case adminContestEnded
    case adminContestDrawn(replacement: Bool)
    /// "Budík s rádiem" (1.4). `days`: `once`, `weekdays`, `weekend`,
    /// `daily`, `custom`; `hour`: 0–23; `edit`: the alarm was already on.
    /// Waking up is `playback_started` with `trigger` = `alarm`.
    case radioAlarmSaved(days: String, hour: Int, snoozeMinutes: Int, edit: Bool)
    case radioAlarmTurnedOff
    case radioAlarmTested
    /// `count`: the how-manieth snooze this morning.
    case radioAlarmSnoozed(count: Int)
    /// Statistiky 1.4: Týden · Měsíc · Celkem. `ranked`: on that leaderboard.
    case statsPeriodChanged(period: String, ranked: Bool)
    case djInviteClaimed(success: Bool)
    /// Síň slávy (1.7, docs/hall-of-fame.md). `source`: `stats`, `profile`,
    /// `chat`.
    case hallOfFameOpened(source: String)
    /// A badge's detail (Profil) or sheet (chat); `own`: the viewer's own.
    case hallOfFameBadgeOpened(source: String, own: Bool)
    /// `kind`: `listener_month`, …; `source`: `congrats`, `profile`, `chat`.
    case hallOfFameStorySaved(kind: String, source: String)
    case hallOfFameHiddenChanged(hidden: Bool)

    var name: String {
        switch self {
        case .appOpened: return "app_opened"
        case .screenViewed: return "screen_viewed"
        case .languageChanged: return "language_changed"
        case .playbackStarted: return "playback_started"
        case .playbackStopped: return "playback_stopped"
        case .playbackFailed: return "playback_failed"
        case .sleepTimerSet: return "sleep_timer_set"
        case .outputPickerOpened: return "output_picker_opened"
        case .outputChanged: return "output_changed"
        case .showReminderChanged: return "show_reminder_changed"
        case .showNotificationOpened: return "show_notification_opened"
        case .spotifyOpened: return "spotify_opened"
        case .linkOpened: return "link_opened"
        case .statsOpened: return "stats_opened"
        case .supportLinkOpened: return "support_link_opened"
        case .messageSent: return "message_sent"
        case .feedbackSent: return "feedback_sent"
        case .chatOpened: return "chat_opened"
        case .chatMessageSent: return "chat_message_sent"
        case .chatReplyStarted: return "chat_reply_started"
        case .chatMessageEdited: return "chat_message_edited"
        case .chatReaction: return "chat_reaction"
        case .playbackHandoff: return "playback_handoff"
        case .crossAppPromo: return "cross_app_promo"
        case .showOpened: return "show_opened"
        case .tracklistOpened: return "tracklist_opened"
        case .appleMusicOpened: return "apple_music_opened"
        case .songSaved: return "song_saved"
        case .songUnsaved: return "song_unsaved"
        case .hostOpened: return "host_opened"
        case .chatNicknamePromptShown: return "chat_nickname_prompt_shown"
        case .chatNicknameSet: return "chat_nickname_set"
        case .registrationPromptShown: return "registration_prompt_shown"
        case .accountRegistered: return "account_registered"
        case .accountSignedIn: return "account_signed_in"
        case .accountDeleted: return "account_deleted"
        case .profileDashboardViewed: return "profile_dashboard_viewed"
        case .adminInviteCreated: return "admin_invite_created"
        case .adminInviteShared: return "admin_invite_shared"
        case .adminHostUnlinked: return "admin_host_unlinked"
        case .adminAdminsChanged: return "admin_admins_changed"
        case .chatModerated: return "chat_moderated"
        case .chatReported: return "chat_reported"
        case .chatUserHidden: return "chat_user_hidden"
        case .djInviteOpened: return "dj_invite_opened"
        case .djInviteClaimed: return "dj_invite_claimed"
        case .contestInfoboxShown: return "contest_infobox_shown"
        case .contestInfoboxTapped: return "contest_infobox_tapped"
        case .contestInfoboxDismissed: return "contest_infobox_dismissed"
        case .contestEntrySubmitted: return "contest_entry_submitted"
        case .adminContestCreated: return "admin_contest_created"
        case .adminContestEnded: return "admin_contest_ended"
        case .adminContestDrawn: return "admin_contest_drawn"
        case .radioAlarmSaved: return "radio_alarm_saved"
        case .radioAlarmTurnedOff: return "radio_alarm_turned_off"
        case .radioAlarmTested: return "radio_alarm_tested"
        case .radioAlarmSnoozed: return "radio_alarm_snoozed"
        case .statsPeriodChanged: return "stats_period_changed"
        case .hallOfFameOpened: return "hall_of_fame_opened"
        case .hallOfFameBadgeOpened: return "hall_of_fame_badge_opened"
        case .hallOfFameStorySaved: return "hall_of_fame_story_saved"
        case .hallOfFameHiddenChanged: return "hall_of_fame_hidden_changed"
        }
    }

    var properties: [String: Any] {
        switch self {
        case .appOpened(let kind):
            return ["kind": kind]
        case .screenViewed(let screen):
            return ["screen": screen.rawValue]
        case .languageChanged(let to):
            return ["to": to]
        case .playbackStarted(let trigger, let showID, let connectMilliseconds, let output, let stream, let quality):
            var properties: [String: Any] = [
                "trigger": trigger, "show_id": showID ?? "_", "output": output, "stream": stream, "quality": quality,
            ]
            if let connectMilliseconds { properties["connect_ms"] = connectMilliseconds }
            return properties
        case .playbackStopped(let seconds, let reason, let showID, let reconnects, let output):
            return [
                "seconds_listened": Self.rounded(seconds),
                "end_reason": reason,
                "show_id": showID ?? "_",
                "reconnects": reconnects,
                "output": output,
            ]
        case .playbackFailed(let stage, let showID):
            return ["stage": stage, "show_id": showID ?? "_"]
        case .sleepTimerSet(let option):
            return ["option": option]
        case .outputPickerOpened(let output):
            return ["output": output]
        case .outputChanged(let from, let to, let playing):
            return ["from": from, "to": to, "playing": playing]
        case .showReminderChanged(let showID, let isOn, let source):
            return ["show_id": showID, "on": isOn, "source": source]
        case .showNotificationOpened(let showID, let listen):
            return ["show_id": showID ?? "_", "listen": listen]
        case .spotifyOpened(let showID, let source), .appleMusicOpened(let showID, let source),
             .songSaved(let showID, let source), .songUnsaved(let showID, let source):
            return ["show_id": showID ?? "_", "source": source]
        case .linkOpened(let target):
            return ["target": target]
        case .statsOpened(let communityUnlocked):
            return ["community_unlocked": communityUnlocked]
        case .supportLinkOpened(let platform):
            return ["platform": platform]
        case .messageSent(let success, let seconds, let email):
            return ["success": success, "duration_s": Self.rounded(seconds, to: 5), "email": email]
        case .feedbackSent(let success, let email):
            return ["success": success, "email": email]
        case .chatOpened(let source, let account):
            return ["source": source, "account": account]
        case .chatMessageSent(let kind, let success, let first, let account, let isReply):
            return ["kind": kind, "success": success, "first": first, "account": account, "is_reply": isReply]
        case .chatReplyStarted(let source):
            return ["source": source]
        case .chatMessageEdited(let success, let account):
            return ["success": success, "account": account]
        case .chatReaction(let emoji, let added, let source, let account):
            return ["emoji": emoji, "added": added, "source": source, "account": account]
        case .playbackHandoff(let from, let to, let source):
            return ["from": from, "to": to, "source": source]
        case .crossAppPromo(let action, let target, let placement):
            return ["action": action, "target": target, "placement": placement]
        case .showOpened(let showID):
            return ["show_id": showID]
        case .tracklistOpened(let showID, let source):
            return ["show_id": showID, "source": source]
        case .hostOpened(let hostID):
            return ["host_id": hostID]
        case .chatNicknamePromptShown, .adminHostUnlinked:
            return [:]
        case .chatNicknameSet(let when):
            return ["when": when]
        case .registrationPromptShown(let reason):
            return ["reason": reason]
        case .accountRegistered(let method, let source, let hadNickname):
            return ["method": method, "source": source, "had_nickname": hadNickname]
        case .accountSignedIn(let method, let source):
            return ["method": method, "source": source]
        case .accountDeleted(let registered):
            return ["registered": registered]
        case .profileDashboardViewed(let weeksMember):
            return ["weeks_member": weeksMember]
        case .adminInviteCreated(let fromProgramme):
            return ["from_programme": fromProgramme]
        case .adminInviteShared(let via):
            return ["via": via]
        case .adminAdminsChanged(let action):
            return ["action": action]
        case .chatModerated(let action, let minutes):
            var properties: [String: Any] = ["action": action]
            if let minutes { properties["minutes"] = minutes }
            return properties
        case .chatReported, .chatUserHidden:
            return [:]
        case .djInviteOpened(let valid):
            return ["valid": valid.map { $0 ? "yes" : "no" } ?? "unknown"]
        case .djInviteClaimed(let success):
            return ["success": success]
        case .contestInfoboxShown(let id), .contestInfoboxTapped(let id), .contestInfoboxDismissed(let id):
            return ["contest_id": id]
        case .contestEntrySubmitted(let id, let answerType, let success, let error):
            var properties: [String: Any] = ["contest_id": id, "answer_type": answerType, "success": success]
            if let error { properties["error"] = error }
            return properties
        case .adminContestCreated(let answerType, let winners):
            return ["answer_type": answerType, "winners": winners]
        case .adminContestEnded:
            return [:]
        case .adminContestDrawn(let replacement):
            return ["replacement": replacement]
        case .radioAlarmSaved(let days, let hour, let snoozeMinutes, let edit):
            return ["days": days, "hour": hour, "snooze_min": snoozeMinutes, "edit": edit]
        case .radioAlarmTurnedOff, .radioAlarmTested:
            return [:]
        case .radioAlarmSnoozed(let count):
            return ["count": count]
        case .statsPeriodChanged(let period, let ranked):
            return ["period": period, "ranked": ranked]
        case .hallOfFameOpened(let source):
            return ["source": source]
        case .hallOfFameBadgeOpened(let source, let own):
            return ["source": source, "own": own]
        case .hallOfFameStorySaved(let kind, let source):
            return ["kind": kind, "source": source]
        case .hallOfFameHiddenChanged(let hidden):
            return ["hidden": hidden]
        }
    }

    /// Rounded to the nearest `step` seconds (10 by default).
    private static func rounded(_ seconds: Int, to step: Int = 10) -> Int {
        max(0, Int((Double(seconds) / Double(step)).rounded()) * step)
    }
}
