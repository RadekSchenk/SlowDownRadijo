import AppIntents
import Combine
import Foundation
import SwiftUI
#if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
import AlarmKit
#endif

/// "Budík s rádiem" (Figma "Budík s rádiem", docs/radio-alarm.md).
///
/// When the app is still running at the alarm's time (the listener fell
/// asleep to the radio, or just didn't swipe the app away), the radio
/// starts by itself (`RadioAlarmNightWatch`). Otherwise the system alarm
/// rings (AlarmKit, iOS 26+, even in silent mode): "Pustit rádio" stops it,
/// opens the app and starts the live stream; "Odložit" is the system's
/// snooze. With the radio playing, the home screen and a notification offer
/// snoozing again: the radio pauses and plays again after the snooze time.
///
/// On iOS 17–25 the feature isn't shown.
struct RadioAlarmSettings: Codable, Equatable {
    var isOn = false
    var hour = 6
    var minute = 30
    /// `Calendar` weekdays (1 = Sunday … 7 = Saturday); empty = once.
    var weekdays: Set<Int> = [2, 3, 4, 5, 6]
    var snoozeMinutes = 10
    /// When a one-off alarm (no weekdays) rings; it switches itself off after.
    var onceAt: Date?

    static let snoozeChoices = [5, 10, 15, 20]

    /// The days for analytics: `once`, `weekdays`, `weekend`, `daily`, `custom`.
    var analyticsDays: String {
        switch weekdays {
        case []: "once"
        case [2, 3, 4, 5, 6]: "weekdays"
        case [1, 7]: "weekend"
        case Set(1...7): "daily"
        default: "custom"
        }
    }

    /// The same alarm (time, days, snooze), whether on or not.
    func sameAlarm(as other: RadioAlarmSettings) -> Bool {
        hour == other.hour && minute == other.minute && weekdays == other.weekdays && snoozeMinutes == other.snoozeMinutes
    }

    /// 1.4 betas offered 9 minutes: the nearest choice now.
    static func snapped(_ minutes: Int) -> Int {
        snoozeChoices.min { abs($0 - minutes) < abs($1 - minutes) } ?? 10
    }
}

@MainActor
final class RadioAlarmStore: ObservableObject {
    static let shared = RadioAlarmStore()

    enum Authorization { case notDetermined, authorized, denied }

    @Published private(set) var settings: RadioAlarmSettings
    @Published private(set) var authorization: Authorization = .notDetermined
    /// The radio was started by the alarm at this moment (the "Dobré ráno"
    /// card for 15 minutes).
    @Published private(set) var wokeAt: Date?
    /// Snoozed from the app: the radio plays again at this moment.
    @Published private(set) var snoozedUntil: Date?
    @Published private(set) var snoozeCount = 0
    /// "Vyzkoušet za 10 sekund": rings like the real alarm — the radio
    /// when the app is running, the system alarm otherwise.
    @Published private(set) var testAt: Date?

    /// After this many snoozes from the app, it just plays.
    static let maxSnoozes = 3
    private static let settingsKey = "radioAlarm.settings"
    private static let alarmIDKey = "radioAlarm.id"
    private static let snoozeIDKey = "radioAlarm.snoozeID"

    static var isSupported: Bool {
        #if targetEnvironment(macCatalyst)
        // No AlarmKit on the Mac: the alarm stays a phone feature.
        return false
        #else
        if #available(iOS 26.0, *) { return true }
        #endif
        return false
    }

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.settingsKey),
           let saved = try? JSONDecoder().decode(RadioAlarmSettings.self, from: data) {
            settings = saved
            settings.snoozeMinutes = RadioAlarmSettings.snapped(saved.snoozeMinutes)
        } else {
            settings = RadioAlarmSettings()
        }
    }

    // MARK: - Settings

    /// "Uložit budík" / "Uložit změny": the alarm is on with these settings
    /// (asking for permission the first time). False when it isn't allowed.
    @discardableResult
    func save(_ draft: RadioAlarmSettings) async -> Bool {
        guard await authorize() else { return false }
        let edit = settings.isOn
        var next = draft
        next.isOn = true
        await apply(next)
        Analytics.shared.track(.radioAlarmSaved(days: next.analyticsDays, hour: next.hour, snoozeMinutes: next.snoozeMinutes, edit: edit))
        return true
    }

    /// "Vypnout budík": off, the time and days stay for next time.
    func turnOff() async {
        var next = settings
        next.isOn = false
        testAt = nil
        // Also a snooze or the fallback ring, which repeats after each
        // system snooze.
        cancelSnooze()
        await apply(next)
        Analytics.shared.track(.radioAlarmTurnedOff)
    }

    /// On launch and when the app comes back: a one-off alarm that has rung
    /// switches off; a repeating one is scheduled again if iOS lost it.
    func sync() async {
        guard Self.isSupported else { return }
        refreshAuthorization()
        cancelStrays()
        if settings.isOn, settings.weekdays.isEmpty, let onceAt = settings.onceAt, onceAt < Date() {
            var next = settings
            next.isOn = false
            next.onceAt = nil
            store(next)
            return
        }
        if settings.isOn, authorization == .authorized, !isScheduled { await schedule() }
        if let wokeAt, Date().timeIntervalSince(wokeAt) > 15 * 60 { self.wokeAt = nil }
        if let snoozedUntil, snoozedUntil < Date() { self.snoozedUntil = nil }
    }

    private func apply(_ next: RadioAlarmSettings) async {
        var next = next
        next.onceAt = next.isOn && next.weekdays.isEmpty ? Self.nextFire(after: Date(), settings: next) : nil
        store(next)
        await schedule()
    }

    private func store(_ next: RadioAlarmSettings) {
        settings = next
        if let data = try? JSONEncoder().encode(next) {
            UserDefaults.standard.set(data, forKey: Self.settingsKey)
        }
    }

    // MARK: - Waking up

    /// "Pustit rádio" on the alarm (`PlayRadioAlarmIntent`), "Hrát hned",
    /// or the alarm's time with the app running (`ring()`), where the
    /// volume rises over 30 s.
    func wake(gently: Bool = false, endsOneOff: Bool = true) {
        wokeAt = Date()
        snoozedUntil = nil
        cancelStrays()
        let player = AppServices.shared.player
        if gently {
            if player.state != .playing { player.play(trigger: .alarm) }
            player.rampVolume(over: 30)
        } else {
            player.play(trigger: .alarm)
        }
        keepPlaying()
        if endsOneOff, settings.weekdays.isEmpty, settings.isOn {
            var next = settings
            next.isOn = false
            next.onceAt = nil
            store(next)
        }
    }

    /// The stream the alarm has just started can be stopped at once: the
    /// alarm's own sound ending is an audio interruption, which iOS may
    /// report only as the app comes forward, and a start from the
    /// background can be refused. With the app still running from the night
    /// (`RadioAlarmNightWatch`) there's no fresh launch, so autoplay doesn't
    /// cover it either. For a short while, start it again — unless the
    /// listener paused it themselves.
    private var keepPlayingUntil: Date?
    private var keepPlayingObservers: [AnyCancellable] = []

    private func keepPlaying(for seconds: TimeInterval = 20) {
        keepPlayingUntil = Date().addingTimeInterval(seconds)
        keepPlayingObservers.removeAll()
        let player = AppServices.shared.player
        let retry: (_ afterError: Bool) -> Void = { [weak self] afterError in
            guard let self else { return }
            guard let until = self.keepPlayingUntil, Date() < until else {
                self.keepPlayingUntil = nil
                self.keepPlayingObservers.removeAll()
                return
            }
            switch player.state {
            case .playing, .connecting:
                return
            case .paused where player.lastStopReason != .interruption:
                // Paused by the listener, the snooze or "Vypnout rádio".
                self.keepPlayingUntil = nil
                self.keepPlayingObservers.removeAll()
            case .error:
                // The player reconnects by itself; once more only when the
                // app has just come forward.
                if afterError { player.play(trigger: .alarm) }
            case .idle, .paused:
                player.play(trigger: .alarm)
            }
        }
        player.$state.dropFirst().removeDuplicates()
            .debounce(for: .milliseconds(600), scheduler: RunLoop.main)
            .sink { _ in retry(false) }
            .store(in: &keepPlayingObservers)
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .delay(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { _ in retry(true) }
            .store(in: &keepPlayingObservers)
    }

    /// The alarm's time (or the end of a snooze) with the app running
    /// (`RadioAlarmNightWatch`): the system alarm is called off and the
    /// radio plays instead. If it isn't playing 20 s later (no internet),
    /// the system alarm rings after all — unless the listener is up: they
    /// stopped the radio, snoozed or tapped "Hotovo".
    func ring(endOfSnooze: Bool) async {
        guard Self.isSupported else { return }
        testAt = nil
        cancel(idKey: endOfSnooze ? Self.snoozeIDKey : Self.alarmIDKey)
        let repeating = !settings.weekdays.isEmpty && settings.isOn
        wake(gently: true, endsOneOff: !endOfSnooze)
        RadioAlarmNotifier.postGoodMorning(canSnooze: canSnooze)
        try? await Task.sleep(for: .seconds(20))
        if AppServices.shared.player.state != .playing, wokeAt != nil, !wasStoppedByListener {
            await scheduleOnce(at: Date().addingTimeInterval(1), idKey: Self.snoozeIDKey)
        }
        // The repeating alarm again, from tomorrow (its time has passed).
        if repeating, !endOfSnooze {
            try? await Task.sleep(for: .seconds(60))
            if settings.isOn, !isScheduled { await schedule() }
        }
    }

    /// The radio is paused because someone paused it, not an interruption,
    /// headphones that ran out or the sleep timer.
    private var wasStoppedByListener: Bool {
        let player = AppServices.shared.player
        guard player.state == .paused else { return false }
        switch player.lastStopReason {
        case .user, .otherDevice, .voiceMessage, .preview: return true
        case .interruption, .headphones, .sleepTimer: return false
        }
    }

    /// "Odložit" on the home card or the notification: the radio pauses
    /// and plays again after the snooze time (a one-off alarm, in case the
    /// app isn't running then).
    func snooze() async {
        keepPlayingUntil = nil
        RadioAlarmNotifier.removeGoodMorning()
        AppServices.shared.player.pause()
        snoozeCount += 1
        Analytics.shared.track(.radioAlarmSnoozed(count: snoozeCount))
        let until = Date().addingTimeInterval(TimeInterval(settings.snoozeMinutes * 60))
        snoozedUntil = until
        wokeAt = nil
        await scheduleOnce(at: until, idKey: Self.snoozeIDKey)
    }

    func cancelSnooze() {
        snoozedUntil = nil
        snoozeCount = 0
        cancel(idKey: Self.snoozeIDKey)
    }

    /// "Hotovo": the morning card goes, the radio keeps playing.
    func done() {
        keepPlayingUntil = nil
        wokeAt = nil
        snoozeCount = 0
        RadioAlarmNotifier.removeGoodMorning()
    }

    /// "Vyzkoušet za 10 sekund": the same as the morning — with the app
    /// running the radio plays (`RadioAlarmNightWatch`), the system alarm
    /// scheduled here is only the fallback.
    func test() async {
        guard await authorize() else { return }
        let at = Date().addingTimeInterval(10)
        await scheduleOnce(at: at, idKey: Self.snoozeIDKey)
        testAt = at
        Analytics.shared.track(.radioAlarmTested)
    }

    var canSnooze: Bool { snoozeCount < Self.maxSnoozes }

    // MARK: - Times

    /// The next time the alarm rings, from `date`.
    static func nextFire(after date: Date, settings: RadioAlarmSettings, calendar: Calendar = .current) -> Date? {
        var components = DateComponents(hour: settings.hour, minute: settings.minute)
        if settings.weekdays.isEmpty {
            return calendar.nextDate(after: date, matching: components, matchingPolicy: .nextTime)
        }
        return settings.weekdays.compactMap { weekday -> Date? in
            components.weekday = weekday
            return calendar.nextDate(after: date, matching: components, matchingPolicy: .nextTime)
        }.min()
    }

    var nextFire: Date? { nextFire(after: Date()) }

    func nextFire(after date: Date) -> Date? {
        settings.isOn ? (settings.onceAt ?? Self.nextFire(after: date, settings: settings)) : nil
    }

    var isAuthorized: Bool { authorization == .authorized }

    // MARK: - AlarmKit

    private var isScheduled: Bool {
        #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
        if #available(iOS 26.0, *), let id = Self.storedID(Self.alarmIDKey) {
            return (try? AlarmManager.shared.alarms.contains { $0.id == id }) ?? false
        }
        #endif
        return false
    }

    private func refreshAuthorization() {
        #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
        if #available(iOS 26.0, *) {
            switch AlarmManager.shared.authorizationState {
            case .authorized: authorization = .authorized
            case .denied: authorization = .denied
            default: authorization = .notDetermined
            }
        }
        #endif
    }

    private func authorize() async -> Bool {
        #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
        if #available(iOS 26.0, *) {
            let state = (try? await AlarmManager.shared.requestAuthorization()) ?? AlarmManager.shared.authorizationState
            refreshAuthorization()
            return state == .authorized
        }
        #endif
        return false
    }

    private func schedule() async {
        cancel(idKey: Self.alarmIDKey)
        #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
        guard #available(iOS 26.0, *), settings.isOn, authorization == .authorized else { return }
        let when: Alarm.Schedule
        if settings.weekdays.isEmpty {
            guard let onceAt = settings.onceAt else { return }
            when = .fixed(onceAt)
        } else {
            let days = settings.weekdays.sorted().compactMap { Self.localeWeekday($0) }
            when = .relative(.init(time: .init(hour: settings.hour, minute: settings.minute), repeats: .weekly(days)))
        }
        await schedule(when, idKey: Self.alarmIDKey)
        #endif
    }

    private func scheduleOnce(at date: Date, idKey: String) async {
        cancel(idKey: idKey)
        #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
        guard #available(iOS 26.0, *) else { return }
        await schedule(.fixed(date), idKey: idKey)
        #endif
    }

    #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
    @available(iOS 26.0, *)
    private func schedule(_ schedule: Alarm.Schedule, idKey: String) async {
        let id = UUID()
        let alert = AlarmPresentation.Alert(
            title: LocalizedStringResource(stringLiteral: L10n.alarmTitle),
            stopButton: AlarmButton(text: LocalizedStringResource(stringLiteral: L10n.alarmStopButton), textColor: .white, systemImageName: "radio"),
            secondaryButton: AlarmButton(text: LocalizedStringResource(stringLiteral: L10n.alarmSnoozeButton), textColor: .white, systemImageName: "zzz"),
            secondaryButtonBehavior: .countdown
        )
        let presentation = AlarmPresentation(
            alert: alert,
            countdown: .init(title: LocalizedStringResource(stringLiteral: L10n.alarmSnoozedTitle))
        )
        let attributes = AlarmAttributes<RadioAlarmMetadata>(presentation: presentation, metadata: RadioAlarmMetadata(), tintColor: Theme.liveRed)
        let configuration = AlarmManager.AlarmConfiguration(
            countdownDuration: .init(preAlert: nil, postAlert: TimeInterval(settings.snoozeMinutes * 60)),
            schedule: schedule,
            attributes: attributes,
            stopIntent: PlayRadioAlarmIntent(),
            secondaryIntent: nil
        )
        // Stored first: while the system takes it, another call can already
        // cancel it or put its own in its place.
        UserDefaults.standard.set(id.uuidString, forKey: idKey)
        do {
            _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
            if Self.storedID(idKey) != id { Self.remove(id) }
        } catch {
            if Self.storedID(idKey) == id { UserDefaults.standard.removeObject(forKey: idKey) }
        }
    }

    @available(iOS 26.0, *)
    private static func remove(_ id: UUID) {
        do { try AlarmManager.shared.cancel(id: id) } catch { try? AlarmManager.shared.stop(id: id) }
    }

    @available(iOS 26.0, *)
    private static func localeWeekday(_ weekday: Int) -> Locale.Weekday? {
        [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday][safe: weekday - 1]
    }
    #endif

    /// Cancels the system alarms the app doesn't know about. Versions
    /// 1.4–1.6 could leave dozens of them after one morning: they rang
    /// without the radio and only deleting the app removed them.
    private func cancelStrays() {
        #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
        guard #available(iOS 26.0, *), let alarms = try? AlarmManager.shared.alarms else { return }
        let known = [Self.alarmIDKey, Self.snoozeIDKey].compactMap(Self.storedID)
        for alarm in alarms where !known.contains(alarm.id) { Self.remove(alarm.id) }
        #endif
    }

    private func cancel(idKey: String) {
        #if canImport(AlarmKit) && !targetEnvironment(macCatalyst)
        if #available(iOS 26.0, *), let id = Self.storedID(idKey) {
            Self.remove(id)
        }
        #endif
        UserDefaults.standard.removeObject(forKey: idKey)
    }

    private static func storedID(_ key: String) -> UUID? {
        UserDefaults.standard.string(forKey: key).flatMap(UUID.init(uuidString:))
    }
}

/// "Pustit rádio" on the ringing alarm: stops it, opens the app and plays
/// the live stream.
@available(iOS 26.0, *)
struct PlayRadioAlarmIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Pustit rádio"
    static var openAppWhenRun = true
    static var isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        RadioAlarmStore.shared.wake()
        return .result()
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
