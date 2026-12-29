import Foundation

/// All app UI copy, in the two supported languages. Real-world content —
/// show names, track titles, artist names, the station's own brand name —
/// is never translated here, only our own interface text.
///
/// Call sites read `L10n.someKey` (or `L10n.someFunc(...)` for strings with
/// a value inside them); each one re-evaluates against
/// `LocalizationManager.shared.language` on every access, so as long as the
/// calling view holds an `@ObservedObject` reference to that manager, it
/// re-renders automatically when the language changes.
enum L10n {
    private static var lang: AppLanguage { LocalizationManager.shared.language }

    static var isEnglish: Bool { lang == .en }

    // MARK: - Shared

    static var ok: String { "OK" }

    // MARK: - Tab bar / page titles

    static var tabRadio: String {
        switch lang {
        case .cs: return "Rádio"
        case .en: return "Radio"
        }
    }

    static var tabProgram: String {
        switch lang {
        case .cs: return "Program"
        case .en: return "Schedule"
        }
    }

    static var tabMessage: String {
        switch lang {
        case .cs: return "Vzkaz"
        case .en: return "Message"
        }
    }

    static var tabSupport: String {
        switch lang {
        case .cs: return "Podpora"
        case .en: return "Support"
        }
    }

    // MARK: - Home

    static var onAir: String { "ON-AIR" }

    /// The live-stream item on the car's screen (`CarPlaySceneDelegate`).
    static var carPlayLive: String {
        switch lang {
        case .cs: return "Živé vysílání"
        case .en: return "Live"
        }
    }

    /// "Moderuje JARO COSSIGA" under the show title on the home screen (`HomeView.showRow`).
    static var hostedByKicker: String {
        switch lang {
        case .cs: return "Moderuje"
        case .en: return "Hosted by"
        }
    }

    /// Section heading above the now-playing card, mirroring "Co hrálo"'s
    /// own heading treatment.
    static var nowPlayingHeading: String {
        switch lang {
        case .cs: return "Právě hraje"
        case .en: return "Now playing"
        }
    }

    static var connecting: String {
        switch lang {
        case .cs: return "Připojování…"
        case .en: return "Connecting…"
        }
    }

    // MARK: Hraje na jiném zařízení (1.6)

    static var listeningOnIPhone: String {
        switch lang {
        case .cs: return "Hraje na tvém iPhonu"
        case .en: return "Playing on your iPhone"
        }
    }

    static var listeningOnIPad: String {
        switch lang {
        case .cs: return "Hraje na tvém iPadu"
        case .en: return "Playing on your iPad"
        }
    }

    static var listeningOnMac: String {
        switch lang {
        case .cs: return "Hraje na tvém Macu"
        case .en: return "Playing on your Mac"
        }
    }

    static var listeningOnAndroidPhone: String {
        switch lang {
        case .cs: return "Hraje na tvém telefonu"
        case .en: return "Playing on your phone"
        }
    }

    static var listeningOnAndroidTablet: String {
        switch lang {
        case .cs: return "Hraje na tvém tabletu"
        case .en: return "Playing on your tablet"
        }
    }

    static var listeningOnOtherDevice: String {
        switch lang {
        case .cs: return "Hraje na jiném zařízení"
        case .en: return "Playing on another device"
        }
    }

    static var listenHere: String {
        switch lang {
        case .cs: return "Pustit tady"
        case .en: return "Play here"
        }
    }

    static var listenHereHint: String {
        switch lang {
        case .cs: return "Rádio se přesune sem, na druhém zařízení ztichne"
        case .en: return "The radio moves here and stops on the other device"
        }
    }

    /// VoiceOver labels for the play/pause button.
    static var playRadio: String {
        switch lang {
        case .cs: return "Pustit rádio"
        case .en: return "Play radio"
        }
    }

    static var pauseRadio: String {
        switch lang {
        case .cs: return "Pozastavit rádio"
        case .en: return "Pause radio"
        }
    }

    static var coHralo: String {
        switch lang {
        case .cs: return "Co hrálo"
        case .en: return "Recently played"
        }
    }

    static var last24h: String {
        switch lang {
        case .cs: return "Posledních 24 hodin"
        case .en: return "Last 24 hours"
        }
    }

    static var historyBuildingUp: String {
        switch lang {
        case .cs: return "Appka si historii vysílání sestavuje sama, jak posloucháš — dej jí chvilku a první skladby se tu objeví."
        case .en: return "The app builds up play history on its own while you listen — give it a moment and the first tracks will show up here."
        }
    }

    /// Kicker line above a show's name at a "Co hrálo" show-boundary row
    /// (see `ShowDividerRow`) — "Starting" as in "this show started here".
    static var showStartingKicker: String {
        switch lang {
        case .cs: return "Začátek pořadu"
        case .en: return "Show start"
        }
    }

    static var historyEnd: String {
        switch lang {
        case .cs: return "To je vše za posledních 24 hodin"
        case .en: return "That's everything from the last 24 hours"
        }
    }

    static func showEndsIn(_ duration: String) -> String {
        switch lang {
        case .cs: return "Pořad končí za \(duration)"
        case .en: return "Show ends in \(duration)"
        }
    }

    static var showEndingNow: String {
        switch lang {
        case .cs: return "Pořad právě končí"
        case .en: return "The show is ending now"
        }
    }


    /// "1h 29 min" / "1h 29m"
    static func durationShort(hours: Int, minutes: Int) -> String {
        switch lang {
        case .cs:
            return minutes == 0 ? "\(hours)h" : "\(hours)h \(minutes) min"
        case .en:
            return minutes == 0 ? "\(hours)h" : "\(hours)h \(minutes)m"
        }
    }

    /// "38 min" / "38 min"
    static func minutesShort(_ minutes: Int) -> String {
        "\(minutes) min"
    }

    /// Time left to the minute: "27 min", "1 h 27 min" (EN "27m", "1h 27m").
    static func remaining(hours: Int, minutes: Int) -> String {
        switch lang {
        case .cs: return hours > 0 ? "\(hours) h \(minutes) min" : "\(minutes) min"
        case .en: return hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
        }
    }

    /// A running countdown to the second: "9 min 56 s", "1 h 27 min 36 s",
    /// "56 s" (EN "9m 56s", "1h 27m 36s", "56s").
    static func countdown(hours: Int, minutes: Int, seconds: Int) -> String {
        switch lang {
        case .cs:
            if hours > 0 { return "\(hours) h \(minutes) min \(seconds) s" }
            return minutes > 0 ? "\(minutes) min \(seconds) s" : "\(seconds) s"
        case .en:
            if hours > 0 { return "\(hours)h \(minutes)m \(seconds)s" }
            return minutes > 0 ? "\(minutes)m \(seconds)s" : "\(seconds)s"
        }
    }

    // MARK: - Sleep timer

    static var sleepTimerTitle: String {
        switch lang {
        case .cs: return "Vypnout za"
        case .en: return "Turn off in"
        }
    }

    static var cancelTimer: String {
        switch lang {
        case .cs: return "Zrušit časovač"
        case .en: return "Cancel timer"
        }
    }

    /// Inline link under the progress bar, shown when no timer is running.
    /// VoiceOver on the output picker: where the radio plays ("Hraje na:
    /// JBL Charge 3"). A colon, so device names needn't be declined.
    static func playsOn(_ device: String) -> String {
        switch lang {
        case .cs: return "Hraje na: \(device)"
        case .en: return "Playing on: \(device)"
        }
    }

    static var setSleepTimer: String {
        switch lang {
        case .cs: return "Nastavit časovač vypnutí"
        case .en: return "Set a sleep timer"
        }
    }

    /// Same link, while a timer is counting down.
    static func turnsOffIn(_ duration: String) -> String {
        switch lang {
        case .cs: return "Vypnutí za \(duration)"
        case .en: return "Turns off in \(duration)"
        }
    }

    static func minutesOption(_ minutes: Int) -> String {
        switch lang {
        case .cs: return "\(minutes) minut"
        case .en: return "\(minutes) minutes"
        }
    }

    static var oneHour: String {
        switch lang {
        case .cs: return "1 hodina"
        case .en: return "1 hour"
        }
    }

    static var endOfShow: String {
        switch lang {
        case .cs: return "Konec pořadu"
        case .en: return "End of show"
        }
    }

    /// Heading of the sleep-timer sheet.
    static var sleepTimerSheetTitle: String {
        switch lang {
        case .cs: return "Časovač vypnutí"
        case .en: return "Sleep timer"
        }
    }

    /// Line under the heading while no timer is running.
    static var sleepTimerHint: String {
        switch lang {
        case .cs: return "Rádio po uplynutí času samo ztichne."
        case .en: return "The radio goes quiet on its own when time is up."
        }
    }

    /// Unit under the big number on a sleep-timer tile.
    static var minutesUnit: String { "min" }

    static var hoursUnit: String {
        switch lang {
        case .cs: return "hod"
        case .en: return "hr"
        }
    }

    /// "Konec pořadu" tile's trailing detail, e.g. "v 12:00".
    static func atTime(_ time: String) -> String {
        switch lang {
        case .cs: return "v \(time)"
        case .en: return "at \(time)"
        }
    }

    /// VoiceOver for "< 1 m" in the stats.
    static var statsUnderAMinute: String {
        switch lang {
        case .cs: return "méně než minuta"
        case .en: return "less than a minute"
        }
    }

    /// VoiceOver for the pulsing dot by "Dnes".
    static var statsCountingNow: String {
        switch lang {
        case .cs: return "právě se počítá"
        case .en: return "counting now"
        }
    }

    // MARK: - Show reminders

    /// Notification title when a followed show starts; the body is its name.
    static var showStartingTitle: String {
        switch lang {
        case .cs: return "Právě začíná"
        case .en: return "On air now"
        }
    }

    /// The notification's action button.
    static var listenAction: String {
        switch lang {
        case .cs: return "Poslouchat"
        case .en: return "Listen"
        }
    }

    static var tomorrow: String {
        switch lang {
        case .cs: return "zítra"
        case .en: return "tomorrow"
        }
    }

    /// "dnes v 09:00" / "zítra v 09:00" / "Út v 09:00".
    static func nextAiring(day: String, time: String) -> String {
        switch lang {
        case .cs: return "\(day) v \(time)"
        case .en: return "\(day) at \(time)"
        }
    }

    /// Toast after turning a show's reminder on.
    static func reminderOnToast(show: String, next: String?) -> String {
        switch lang {
        case .cs:
            let base = "Dáme ti vědět, až začne \(show)."
            return next.map { "\(base) Nejbližší: \($0)." } ?? base
        case .en:
            let base = "We'll let you know when \(show) starts."
            return next.map { "\(base) Next: \($0)." } ?? base
        }
    }

    static func reminderOffToast(show: String) -> String {
        switch lang {
        case .cs: return "Upozornění na \(show) vypnuto."
        case .en: return "\(show) reminders off."
        }
    }

    static var notificationsBlockedToast: String {
        switch lang {
        case .cs: return "Notifikace má appka v nastavení iOS vypnuté."
        case .en: return "Notifications are turned off for the app in iOS settings."
        }
    }

    static var notificationsBlockedToastMac: String {
        switch lang {
        case .cs: return "Notifikace má appka v Nastavení systému vypnuté."
        case .en: return "Notifications are turned off for the app in System Settings."
        }
    }

    static var openSettingsAction: String {
        switch lang {
        case .cs: return "Nastavení"
        case .en: return "Settings"
        }
    }

    /// VoiceOver label of the bell next to a show.
    static func reminderBellLabel(show: String) -> String {
        switch lang {
        case .cs: return "Upozornit na začátek pořadu \(show)"
        case .en: return "Remind me when \(show) starts"
        }
    }

    static var showRemindersTitle: String {
        switch lang {
        case .cs: return "Upozornění na pořady"
        case .en: return "Show reminders"
        }
    }

    static var showRemindersIntro: String {
        switch lang {
        case .cs: return "Pošleme ti upozornění ve chvíli, kdy vybraný pořad začíná. Zapnout ho jde i zvonečkem v seznamu Pořady."
        case .en: return "We'll notify you the moment a chosen show starts. You can also use the bell in the Shows list."
        }
    }

    /// Subtitle of the Settings row.
    static func showRemindersSummary(count: Int) -> String {
        switch lang {
        case .cs:
            switch count {
            case 0: return "Vypnuto"
            case 1: return "Zapnuto u 1 pořadu"
            default: return "Zapnuto u \(count) pořadů"
            }
        case .en:
            switch count {
            case 0: return "Off"
            case 1: return "On for 1 show"
            default: return "On for \(count) shows"
            }
        }
    }

    static var turnOffAllReminders: String {
        switch lang {
        case .cs: return "Vypnout všechna upozornění"
        case .en: return "Turn off all reminders"
        }
    }

    // MARK: - Program

    static var noProgramForDay: String {
        switch lang {
        case .cs: return "Pro tento den nemáme program."
        case .en: return "We don't have a schedule for this day."
        }
    }

    /// Heading for the compact schedule embedded on the home screen —
    /// deliberately not `tabProgram` ("Program"), which named the
    /// now-hidden standalone tab this section replaces.
    static var homeProgramHeading: String {
        switch lang {
        case .cs: return "Pořady"
        case .en: return "Shows"
        }
    }

    /// Day picker's label for today's chip, in place of its weekday
    /// abbreviation.
    static var today: String {
        switch lang {
        case .cs: return "Dnes"
        case .en: return "Today"
        }
    }

    /// Two-letter weekday abbreviation, independent of `schedule.json`'s
    /// (always-Czech) `dayName` field — `weekday` is `Calendar`'s
    /// Sunday-first numbering (1...7).
    static func shortDayName(weekday: Int) -> String {
        let table: [Int: [AppLanguage: String]] = [
            1: [.cs: "Ne", .en: "Su"],
            2: [.cs: "Po", .en: "Mo"],
            3: [.cs: "Út", .en: "Tu"],
            4: [.cs: "St", .en: "We"],
            5: [.cs: "Čt", .en: "Th"],
            6: [.cs: "Pá", .en: "Fr"],
            7: [.cs: "So", .en: "Sa"]
        ]
        return table[weekday]?[lang] ?? "?"
    }

    // MARK: - Podpora

    static var supportIntro: String {
        switch lang {
        case .cs: return "Slow Down Rádijo je nezávislé rádio bez reklam. Tvá podpora nám pomáhá udržet vysílání v chodu."
        case .en: return "Slow Down Rádijo is an independent, ad-free radio station. Your support helps keep us on air."
        }
    }

    static var support: String {
        switch lang {
        case .cs: return "Podpořit"
        case .en: return "Support"
        }
    }

    /// Heading over the single shared benefits list — all three platforms
    /// offer the same perks, so they're shown once rather than repeated
    /// under every card (see `SupportOption.sharedBenefits`).
    static var supportBenefitsTitle: String {
        switch lang {
        case .cs: return "Co získáš podporou"
        case .en: return "What you get"
        }
    }

    static var supportChooseTitle: String {
        switch lang {
        case .cs: return "Vyber si platformu"
        case .en: return "Choose a platform"
        }
    }

    static var perMonth: String {
        switch lang {
        case .cs: return "měsíc"
        case .en: return "month"
        }
    }

    static var benefitRecordings: String {
        switch lang {
        case .cs: return "Záznamy vysílání"
        case .en: return "Show recordings"
        }
    }

    static var benefitBehindTheScenes: String {
        switch lang {
        case .cs: return "Videa ze zákulisí"
        case .en: return "Behind-the-scenes videos"
        }
    }

    static var benefitContests: String {
        switch lang {
        case .cs: return "Soutěže pro podporovatele"
        case .en: return "Contests for supporters"
        }
    }

    static var benefitMerchDiscount: String {
        switch lang {
        case .cs: return "Sleva na merch"
        case .en: return "Discount on merch"
        }
    }

    // MARK: - Vzkaz (message)

    static var sendMessage: String {
        switch lang {
        case .cs: return "Pošli nám vzkaz"
        case .en: return "Send us a message"
        }
    }

    static var sendMessageSubtitle: String {
        switch lang {
        case .cs: return "Máš něco na srdci? Klepni na mikrofon a nahraj nám vzkaz — třeba zazní v éteru!"
        case .en: return "Got something on your mind? Tap the mic and record us a message — it might make it on air!"
        }
    }

    static var privacyNote: String {
        switch lang {
        case .cs: return "Po nahrání si vzkaz můžeš poslechnout a teprve pak ho odešleš. Dokud nepotvrdíš odeslání, nikam se nic neodešle."
        case .en: return "After recording you can listen back before sending — nothing goes anywhere until you confirm."
        }
    }

    static var startRecording: String {
        switch lang {
        case .cs: return "Začít nahrávat"
        case .en: return "Start recording"
        }
    }

    static var maxOneMinute: String {
        switch lang {
        case .cs: return "MAX. 1 MINUTA"
        case .en: return "MAX. 1 MINUTE"
        }
    }

    static var sendToRadio: String {
        switch lang {
        case .cs: return "Odeslat vzkaz do rádia"
        case .en: return "Send message to the radio"
        }
    }

    static var recordingInProgress: String {
        switch lang {
        case .cs: return "Nahráváš vzkaz"
        case .en: return "Recording your message"
        }
    }

    static var tapToStop: String {
        switch lang {
        case .cs: return "Klepnutím zastavíš nahrávání"
        case .en: return "Tap to stop recording"
        }
    }

    static var discardMessage: String {
        switch lang {
        case .cs: return "Zahodit vzkaz"
        case .en: return "Discard message"
        }
    }

    static var discardMessageConfirm: String {
        switch lang {
        case .cs: return "Zahodit nahraný vzkaz? Nikam se neodešle."
        case .en: return "Discard the recording? It won't be sent."
        }
    }

    static var cancelRecording: String {
        switch lang {
        case .cs: return "Zrušit nahrávání"
        case .en: return "Cancel recording"
        }
    }

    static var recorded: String {
        switch lang {
        case .cs: return "NAHRÁNO"
        case .en: return "RECORDED"
        }
    }

    static var sentBadge: String {
        switch lang {
        case .cs: return "ODESLÁNO"
        case .en: return "SENT"
        }
    }

    static var messageRecorded: String {
        switch lang {
        case .cs: return "Vzkaz nahraný"
        case .en: return "Message recorded"
        }
    }

    static var listenOrRerecord: String {
        switch lang {
        case .cs: return "Poslechnout si nahrávku nebo nahrát znovu"
        case .en: return "Listen back or record again"
        }
    }

    /// VoiceOver / TalkBack labels of the recorded message's play button.
    static var playRecording: String {
        switch lang {
        case .cs: return "Přehrát nahrávku"
        case .en: return "Play recording"
        }
    }

    static var pauseRecording: String {
        switch lang {
        case .cs: return "Pozastavit nahrávku"
        case .en: return "Pause recording"
        }
    }

    static var recordAgain: String {
        switch lang {
        case .cs: return "Nahrát znovu"
        case .en: return "Record again"
        }
    }

    static var messageSent: String {
        switch lang {
        case .cs: return "Vzkaz odeslán!"
        case .en: return "Message sent!"
        }
    }

    static var thankYouForMessage: String {
        switch lang {
        case .cs: return "Děkujeme za váš vzkaz. Redakce ho posoudí a možná zazní v éteru!"
        case .en: return "Thanks for your message. Our team will take a listen — it might make it on air!"
        }
    }

    static var backToRadio: String {
        switch lang {
        case .cs: return "Zpět na rádio"
        case .en: return "Back to radio"
        }
    }

    static var recordAnotherMessage: String {
        switch lang {
        case .cs: return "Nahrát další vzkaz"
        case .en: return "Record another message"
        }
    }

    static var micUnavailableTitle: String {
        switch lang {
        case .cs: return "Mikrofon není dostupný"
        case .en: return "Microphone unavailable"
        }
    }

    static var micUnavailableMessage: String {
        switch lang {
        case .cs: return "Povol appce přístup k mikrofonu v Nastavení, abys mohl nahrát vzkaz."
        case .en: return "Allow microphone access in Settings so you can record a message."
        }
    }

    static var sendingTitle: String {
        switch lang {
        case .cs: return "Odesílám vzkaz..."
        case .en: return "Sending your message..."
        }
    }

    static var sendingSubtitle: String {
        switch lang {
        case .cs: return "Prosím počkej, nahrávka se odesílá."
        case .en: return "Please wait, your recording is uploading."
        }
    }

    static var sendingButtonLabel: String {
        switch lang {
        case .cs: return "Odesílání..."
        case .en: return "Sending..."
        }
    }

    static var uploadFailedTitle: String {
        switch lang {
        case .cs: return "Odeslání se nepovedlo"
        case .en: return "Couldn't send message"
        }
    }

    static var uploadFailedMessage: String {
        switch lang {
        case .cs: return "Zkontroluj připojení k internetu a zkus to znovu."
        case .en: return "Check your internet connection and try again."
        }
    }

    // MARK: - Player errors

    static var streamInterrupted: String {
        switch lang {
        case .cs: return "Spojení se streamem přerušeno, zkouším se znovu připojit…"
        case .en: return "Stream connection lost, reconnecting…"
        }
    }

    // MARK: - Hub

    static var hubTitle: String {
        switch lang {
        case .cs: return "Menu"
        case .en: return "Menu"
        }
    }

    static var hubWhatsAppRow: String { "WhatsApp" }

    static var hubWhatsAppRowSubtitle: String {
        switch lang {
        case .cs: return "Napiš nám přímo"
        case .en: return "Message us directly"
        }
    }

    static var hubSettingsRow: String {
        switch lang {
        case .cs: return "Nastavení"
        case .en: return "Settings"
        }
    }

    static var hubSettingsRowSubtitle: String {
        switch lang {
        case .cs: return "Přehrávání, statistiky, soukromí"
        case .en: return "Playback, stats, privacy"
        }
    }

    static var hubNewsRow: String {
        switch lang {
        case .cs: return "Novinky"
        case .en: return "News"
        }
    }

    static var hubNewsRowSubtitle: String {
        switch lang {
        case .cs: return "Co se děje v rádiu"
        case .en: return "What's happening at the station"
        }
    }

    static var hubFeedbackRow: String {
        switch lang {
        case .cs: return "Zpětná vazba"
        case .en: return "Feedback"
        }
    }

    static var hubFeedbackRowSubtitle: String {
        switch lang {
        case .cs: return "Napiš nám, co si myslíš"
        case .en: return "Tell us what you think"
        }
    }

    static var close: String {
        switch lang {
        case .cs: return "Zavřít"
        case .en: return "Close"
        }
    }

    static var hubSocialTitle: String {
        switch lang {
        case .cs: return "Sledujte nás"
        case .en: return "Follow us"
        }
    }

    static var previewPlayAction: String {
        switch lang {
        case .cs: return "Přehrát ukázku"
        case .en: return "Play preview"
        }
    }

    static var previewLoadingAction: String {
        switch lang {
        case .cs: return "Načítání…"
        case .en: return "Loading…"
        }
    }

    static var previewStopAction: String {
        switch lang {
        case .cs: return "Zastavit ukázku"
        case .en: return "Stop preview"
        }
    }

    static var spotifyFindAction: String {
        switch lang {
        case .cs: return "Najít na Spotify"
        case .en: return "Find on Spotify"
        }
    }

    /// Under an earlier song on the home screen: "před 6 min".
    static func playedAgo(minutes: Int) -> String {
        let minutes = max(minutes, 1)
        let duration = remaining(hours: minutes / 60, minutes: minutes % 60)
        switch lang {
        case .cs: return "před \(duration)"
        case .en: return "\(duration) ago"
        }
    }

    /// The arrows beside the song on the Mac, where a mouse can't swipe.
    static var songEarlier: String {
        switch lang {
        case .cs: return "Předchozí skladba"
        case .en: return "Previous song"
        }
    }

    static var songLater: String {
        switch lang {
        case .cs: return "Novější skladba"
        case .en: return "Newer song"
        }
    }

    /// After the last earlier song on the home screen.
    static var noEarlierSongs: String {
        switch lang {
        case .cs: return "Starší skladby z tohoto pořadu tu nemáme"
        case .en: return "No earlier songs from this show here"
        }
    }

    // MARK: - Settings

    static var settingsTitle: String {
        switch lang {
        case .cs: return "Nastavení"
        case .en: return "Settings"
        }
    }

    static var settingsAutoplayTitle: String {
        switch lang {
        case .cs: return "Automatické přehrávání"
        case .en: return "Autoplay"
        }
    }

    static var settingsAutoplayDescription: String {
        switch lang {
        case .cs: return "Appka spustí rádio hned po otevření, bez nutnosti klepnout na Přehrát."
        case .en: return "The app starts playing as soon as it opens, without tapping Play."
        }
    }

    // MARK: Radio alarm (RadioAlarmStore)

    static var alarmTitle: String {
        switch lang {
        case .cs: return "Budík s rádiem"
        case .en: return "Radio alarm"
        }
    }

    static var alarmSet: String {
        switch lang {
        case .cs: return "Budit se rádiem"
        case .en: return "Wake up to the radio"
        }
    }

    static var alarmIntro: String {
        switch lang {
        case .cs: return "Ráno tě vzbudí živé vysílání Slow Down Rádija."
        case .en: return "Wake up to Slow Down Rádijo live."
        }
    }

    static var alarmSave: String {
        switch lang {
        case .cs: return "Uložit budík"
        case .en: return "Save alarm"
        }
    }

    static var alarmSaveChanges: String {
        switch lang {
        case .cs: return "Uložit změny"
        case .en: return "Save changes"
        }
    }

    static var alarmTurnOff: String {
        switch lang {
        case .cs: return "Vypnout budík"
        case .en: return "Turn off alarm"
        }
    }

    static var alarmTurnOffNote: String {
        switch lang {
        case .cs: return "Vypnutím se nastavení neztratí – příště stačí budík jen znovu uložit."
        case .en: return "Turning it off keeps the settings – next time just save the alarm again."
        }
    }

    static var alarmPlayingNow: String {
        switch lang {
        case .cs: return "Budík pustil rádio."
        case .en: return "Your alarm started the radio."
        }
    }

    static func alarmStatusOn(_ when: String) -> String {
        switch lang {
        case .cs: return "Zapnutý · \(when)"
        case .en: return "On · \(when)"
        }
    }

    static var alarmRepeat: String {
        switch lang {
        case .cs: return "Opakovat"
        case .en: return "Repeat"
        }
    }

    static var alarmEveryDay: String {
        switch lang {
        case .cs: return "každý den"
        case .en: return "every day"
        }
    }

    static var alarmWorkdays: String {
        switch lang {
        case .cs: return "Po–Pá"
        case .en: return "Mon–Fri"
        }
    }

    static var alarmWeekend: String {
        switch lang {
        case .cs: return "So–Ne"
        case .en: return "Sat–Sun"
        }
    }

    static var alarmOnce: String {
        switch lang {
        case .cs: return "jednou"
        case .en: return "once"
        }
    }

    static var alarmSnooze: String {
        switch lang {
        case .cs: return "Odložení"
        case .en: return "Snooze"
        }
    }

    static var alarmSnoozeDescription: String {
        switch lang {
        case .cs: return "5, 10, 15 nebo 20 minut"
        case .en: return "5, 10, 15 or 20 minutes"
        }
    }

    static var alarmToday: String {
        switch lang {
        case .cs: return "Dnes"
        case .en: return "Today"
        }
    }

    static var alarmTomorrow: String {
        switch lang {
        case .cs: return "Zítra"
        case .en: return "Tomorrow"
        }
    }

    static var alarmTest: String {
        switch lang {
        case .cs: return "Vyzkoušet za 10 sekund"
        case .en: return "Try it in 10 seconds"
        }
    }

    static var alarmFootnoteIOS: String {
        switch lang {
        case .cs: return "Když appku přes noc nezavřeš, vzbudí tě rovnou rádio. Jinak zazvoní budík (i v tichém režimu) a rádio pustíš tlačítkem „Pustit rádio“."
        case .en: return "If you don’t close the app overnight, the radio itself wakes you. Otherwise the alarm rings (even in silent mode) and “Play radio” starts the radio."
        }
    }

    static var alarmFootnoteAndroid: String {
        switch lang {
        case .cs: return "Rádio začne hrát samo. Když ráno nepůjde internet, zazvoní budík telefonu."
        case .en: return "The radio starts on its own. If there’s no internet in the morning, the phone’s alarm sound rings."
        }
    }

    static var alarmDenied: String {
        switch lang {
        case .cs: return "Budíky jsou pro Slow Down Rádijo vypnuté. Povolíš je v Nastavení telefonu."
        case .en: return "Alarms are turned off for Slow Down Rádijo. You can allow them in the phone’s Settings."
        }
    }

    static var alarmOpenSettings: String {
        switch lang {
        case .cs: return "Otevřít nastavení"
        case .en: return "Open Settings"
        }
    }

    static var alarmStopButton: String {
        switch lang {
        case .cs: return "Pustit rádio"
        case .en: return "Play radio"
        }
    }

    static var alarmSnoozeButton: String {
        switch lang {
        case .cs: return "Odložit"
        case .en: return "Snooze"
        }
    }

    static var alarmSnoozedTitle: String {
        switch lang {
        case .cs: return "Odloženo"
        case .en: return "Snoozed"
        }
    }

    static var alarmGoodMorning: String {
        switch lang {
        case .cs: return "Dobré ráno"
        case .en: return "Good morning"
        }
    }

    static var alarmDone: String {
        switch lang {
        case .cs: return "Hotovo"
        case .en: return "Done"
        }
    }

    static var alarmCancel: String {
        switch lang {
        case .cs: return "Zrušit budík"
        case .en: return "Cancel alarm"
        }
    }

    static var alarmPlayNow: String {
        switch lang {
        case .cs: return "Hrát hned"
        case .en: return "Play now"
        }
    }

    static var alarmTurnOffRadio: String {
        switch lang {
        case .cs: return "Vypnout rádio"
        case .en: return "Turn off the radio"
        }
    }

    static var alarmPermissionTitle: String {
        switch lang {
        case .cs: return "Povol přesné buzení"
        case .en: return "Allow exact alarms"
        }
    }

    static var alarmPermissionBody: String {
        switch lang {
        case .cs: return "Aby rádio začalo hrát přesně v čas budíku, potřebuje appka povolení „Budíky a připomenutí“."
        case .en: return "To start the radio right on time, the app needs the “Alarms & reminders” permission."
        }
    }

    static func alarmRow(_ when: String) -> String {
        switch lang {
        case .cs: return "Vzbudí tě rádio · \(when)"
        case .en: return "Radio wakes you · \(when)"
        }
    }

    static func alarmMinutes(_ minutes: Int) -> String {
        switch lang {
        case .cs: return "\(minutes) min"
        case .en: return "\(minutes) min"
        }
    }

    static func alarmWakesYou(_ when: String) -> String {
        switch lang {
        case .cs: return "\(when) tě vzbudí"
        case .en: return "\(when) you’ll wake up to"
        }
    }

    static func alarmPlaying(_ time: String) -> String {
        switch lang {
        case .cs: return "Budík \(time) · rádio hraje"
        case .en: return "Alarm \(time) · the radio is playing"
        }
    }

    static func alarmSnoozeFor(_ minutes: Int) -> String {
        switch lang {
        case .cs: return "Odložit · \(minutes) min"
        case .en: return "Snooze · \(minutes) min"
        }
    }

    static func alarmSnoozedUntil(_ time: String) -> String {
        switch lang {
        case .cs: return "Rádio začne znovu hrát v \(time)"
        case .en: return "The radio plays again at \(time)"
        }
    }

    static func alarmShowAt(_ show: String) -> String {
        switch lang {
        case .cs: return "Hraje \(show)"
        case .en: return "\(show) is on"
        }
    }

    // MARK: Winter look (WinterSeason)

    static var winterLookTitle: String {
        switch lang {
        case .cs: return "Zimní vzhled"
        case .en: return "Winter look"
        }
    }

    static var winterLookDescription: String {
        switch lang {
        case .cs: return "Sněžení v záhlaví a vánoční ozdoba v logu. Od první adventní neděle do Tří králů."
        case .en: return "Snow in the header and a Christmas bauble in the logo. From the first Sunday of Advent to Epiphany."
        }
    }

    static var winterChristmasWish: String {
        switch lang {
        case .cs: return "Klidné svátky přeje Slow Down Rádijo"
        case .en: return "Happy holidays from Slow Down Rádijo"
        }
    }

    static var streamQualityTitle: String {
        switch lang {
        case .cs: return "Kvalita zvuku"
        case .en: return "Sound quality"
        }
    }

    static var streamQualityDescription: String {
        switch lang {
        case .cs: return "Automaticky hraje na Wi-Fi ve vysoké kvalitě (MP3 160 kbps), na mobilních datech úsporně (AAC 96 kbps)."
        case .en: return "Automatic plays in high quality on Wi-Fi (MP3 160 kbps) and saves data on mobile (AAC 96 kbps)."
        }
    }

    static var streamQualityAuto: String {
        switch lang {
        case .cs: return "Automaticky"
        case .en: return "Automatic"
        }
    }

    static var streamQualityHigh: String {
        switch lang {
        case .cs: return "Vždy vysoká"
        case .en: return "Always high"
        }
    }

    static var streamQualityLow: String {
        switch lang {
        case .cs: return "Úsporná"
        case .en: return "Data saver"
        }
    }

    static var settingsLanguageTitle: String {
        switch lang {
        case .cs: return "Jazyk"
        case .en: return "Language"
        }
    }

    static var settingsFeedbackTitle: String {
        switch lang {
        case .cs: return "Zpětná vazba"
        case .en: return "Feedback"
        }
    }

    static var settingsFeedbackIntro: String {
        switch lang {
        case .cs: return "Napiš nám, jak se ti appka používá — jak jsi spokojen, co ti v ní chybí nebo přebývá, nebo jestli ti něco nefunguje, jak by mělo."
        case .en: return "Tell us how the app's working for you — how satisfied you are, what's missing or unnecessary, or if something's not working right."
        }
    }

    static var settingsFeedbackPlaceholder: String {
        switch lang {
        case .cs: return "Tvoje zpráva…"
        case .en: return "Your message…"
        }
    }

    static var settingsFeedbackSend: String {
        switch lang {
        case .cs: return "Odeslat"
        case .en: return "Send"
        }
    }

    static var settingsFeedbackSending: String {
        switch lang {
        case .cs: return "Odesílám…"
        case .en: return "Sending…"
        }
    }

    static var settingsFeedbackSent: String {
        switch lang {
        case .cs: return "Díky! Zpráva byla odeslána."
        case .en: return "Thanks! Your message was sent."
        }
    }

    static var settingsFeedbackSendAnother: String {
        switch lang {
        case .cs: return "Napsat další zprávu"
        case .en: return "Write another message"
        }
    }

    static var settingsFeedbackFailed: String {
        switch lang {
        case .cs: return "Nepodařilo se odeslat. Zkontroluj připojení a zkus to znovu."
        case .en: return "Couldn't send. Check your connection and try again."
        }
    }

    static var settingsFeedbackTryAgain: String {
        switch lang {
        case .cs: return "Zkusit znovu"
        case .en: return "Try again"
        }
    }

    static func settingsAbout(version: String, build: String) -> String {
        switch lang {
        case .cs: return "Verze \(version) (\(build))"
        case .en: return "Version \(version) (\(build))"
        }
    }

    static var settingsStatsTitle: String {
        switch lang {
        case .cs: return "Statistiky poslechu"
        case .en: return "Listening stats"
        }
    }

    static var settingsStatsDescription: String {
        switch lang {
        case .cs: return "Měříme jen čas, kdy rádio hraje, pod anonymním ID – bez jména a e-mailu. Díky tomu uvidíš své statistiky a své místo mezi posluchači. I když je vypneš, appka dál bez jakéhokoli ID hlásí jen to, že rádio právě hraje, aby rádio vědělo, kolik lidí ho teď poslouchá."
        case .en: return "We only measure how long the radio plays, under an anonymous ID – no name or e-mail. That's what powers your stats and your place among listeners. Even with them off, the app still says only that the radio is playing, with no ID at all, so the station knows how many people are listening now."
        }
    }

    static var settingsAnalyticsTitle: String {
        switch lang {
        case .cs: return "Anonymní měření používání"
        case .en: return "Anonymous usage analytics"
        }
    }

    static var settingsAnalyticsDescription: String {
        switch lang {
        case .cs: return "Pomáhá nám zjistit, které části appky se používají a co zlepšit. Bez jména, e-mailu a reklamních ID."
        case .en: return "Helps us see which parts of the app get used and what to improve. No name, e-mail or advertising IDs."
        }
    }

    static var analyticsConsentTitle: String {
        switch lang {
        case .cs: return "Pomůžeš nám appku vylepšovat?"
        case .en: return "Help us make the app better?"
        }
    }

    static var analyticsConsentBody: String {
        switch lang {
        case .cs: return "Rádi bychom anonymně měřili, které funkce používáš. Žádné jméno, e-mail ani reklama. Volbu můžeš kdykoli změnit v Nastavení."
        case .en: return "We'd like to anonymously measure which features you use. No name, e-mail or ads. You can change this any time in Settings."
        }
    }

    static var analyticsConsentAllow: String {
        switch lang {
        case .cs: return "Povolit"
        case .en: return "Allow"
        }
    }

    static var analyticsConsentDecline: String {
        switch lang {
        case .cs: return "Ne, díky"
        case .en: return "No, thanks"
        }
    }

    static var settingsStatsDeleteTitle: String {
        switch lang {
        case .cs: return "Smazat moje statistiky"
        case .en: return "Delete my stats"
        }
    }

    static var settingsStatsDeleteDescription: String {
        switch lang {
        case .cs: return "Odstraní tvůj naměřený poslech z našeho serveru i z telefonu."
        case .en: return "Removes your measured listening from our server and from this phone."
        }
    }

    static var statsDeleteConfirmTitle: String {
        switch lang {
        case .cs: return "Smazat všechny tvoje statistiky?"
        case .en: return "Delete all your stats?"
        }
    }

    static var statsDeleteConfirmMessage: String {
        switch lang {
        case .cs: return "Nelze vrátit zpět. Měření případně začne znovu od nuly."
        case .en: return "This can't be undone. If measuring is on, it starts again from zero."
        }
    }

    static var statsDeleteConfirmAction: String {
        switch lang {
        case .cs: return "Smazat"
        case .en: return "Delete"
        }
    }

    static var statsDeleteCancel: String {
        switch lang {
        case .cs: return "Zrušit"
        case .en: return "Cancel"
        }
    }

    static var statsDeletedTitle: String {
        switch lang {
        case .cs: return "Statistiky smazány"
        case .en: return "Stats deleted"
        }
    }

    static var statsDeleteFailedTitle: String {
        switch lang {
        case .cs: return "Smazání se nepovedlo"
        case .en: return "Couldn't delete"
        }
    }

    static var statsDeleteFailedMessage: String {
        switch lang {
        case .cs: return "Zkus to znovu, až budeš připojený/á k internetu."
        case .en: return "Try again when you're online."
        }
    }

    // MARK: - Statistiky

    static var tabStats: String {
        switch lang {
        case .cs: return "Statistiky"
        case .en: return "Stats"
        }
    }

    static var statsTitle: String {
        switch lang {
        case .cs: return "Statistiky"
        case .en: return "Stats"
        }
    }

    static var statsSubtitle: String {
        switch lang {
        case .cs: return "Tvůj čas s rádiem. Od dnešních minut až po místo mezi ostatními posluchači."
        case .en: return "Your time with the radio. From today’s minutes to your place among the other listeners."
        }
    }

    static var statsTotal: String {
        switch lang {
        case .cs: return "Celkem"
        case .en: return "Total"
        }
    }

    static var statsTodayDescription: String {
        switch lang {
        case .cs: return "Tolik času jsi dnes strávil/a poslechem Slow Down rádia v appce."
        case .en: return "This is how long you listened to Slow Down Radio in the app today."
        }
    }

    static var statsTotalDescription: String {
        switch lang {
        case .cs: return "Součet tvého zaznamenaného poslechu v appce napříč všemi dny."
        case .en: return "The sum of your recorded listening in the app across all days."
        }
    }

    static var statsCommunityTitle: String {
        switch lang {
        case .cs: return "Celkem všichni Slowriders"
        case .en: return "All Slowriders combined"
        }
    }

    static var statsCommunityDescription: String {
        switch lang {
        case .cs: return "Součet veškerého poslechu v appce napříč všemi dny od všech."
        case .en: return "All listening in the app, across all days, from everyone."
        }
    }

    static var statsLeaderboardTitle: String {
        switch lang {
        case .cs: return "Žebříček posluchačů"
        case .en: return "Listener leaderboard"
        }
    }

    static var statsLeaderboardScope: String {
        switch lang {
        case .cs: return "Žebříček posluchačů v appce"
        case .en: return "Leaderboard of app listeners"
        }
    }

    static var statsRankOf: String {
        switch lang {
        case .cs: return "z"
        case .en: return "of"
        }
    }

    static func statsLeaderboardDescription(count: String) -> String {
        switch lang {
        case .cs: return "Tvoje místo mezi \(count) posluchači podle zaznamenaného času poslechu v appce."
        case .en: return "Your place among \(count) listeners, based on recorded listening time in the app."
        }
    }

    static var statsEncouragement: String {
        switch lang {
        case .cs: return "Díky, že ladíš s námi. Tady nejde o závod, ale o společný čas s hudbou."
        case .en: return "Thanks for tuning in with us. This isn’t a race — it’s time spent together with music."
        }
    }

    static var statsTimelineTitle: String {
        switch lang {
        case .cs: return "Tvůj poslech v čase"
        case .en: return "Your listening over time"
        }
    }

    static var statsWeekCaption: String {
        switch lang {
        case .cs: return "za 7 dní"
        case .en: return "last 7 days"
        }
    }

    static var statsShowsTitle: String {
        switch lang {
        case .cs: return "Čas s jednotlivými pořady"
        case .en: return "Time with each show"
        }
    }

    static func statsShowsContext(total: String) -> String {
        switch lang {
        case .cs: return "Za celou dobu · \(total)"
        case .en: return "All time · \(total)"
        }
    }

    static var statsTopShowKicker: String {
        switch lang {
        case .cs: return "NEJVÍC POSLECHU"
        case .en: return "MOST LISTENED"
        }
    }

    static var statsExplainTitle: String {
        switch lang {
        case .cs: return "Co čísla znamenají?"
        case .en: return "What do the numbers mean?"
        }
    }

    static var statsExplainBody: String {
        switch lang {
        case .cs: return "Dnes je čas poslechu během dnešního dne. Celkem zahrnuje veškerý zaznamenaný poslech v appce; dnešní čas je jeho součástí."
        case .en: return "Today is your listening time during today. Total includes all recorded listening in the app; today’s time is part of it."
        }
    }

    static var statsPrivacyNote: String {
        switch lang {
        case .cs: return "Měříme jen čas poslechu pod anonymním ID. Vypnout to jde v nastavení."
        case .en: return "We only measure listening time under an anonymous ID. You can turn it off in Settings."
        }
    }

    static var statsUnknownShow: String {
        switch lang {
        case .cs: return "Mimo program"
        case .en: return "Outside the schedule"
        }
    }

    static var statsEmptyChart: String {
        switch lang {
        case .cs: return "Zatím tu nic není."
        case .en: return "Nothing here yet."
        }
    }

    static var statsEmptyShows: String {
        switch lang {
        case .cs: return "Až si něco poslechneš, uvidíš tu své oblíbené pořady."
        case .en: return "Once you’ve listened to something, your favourite shows will show up here."
        }
    }

    static var statsRankNoListening: String {
        switch lang {
        case .cs: return "Pusť si rádio a zjistíš, kde ses mezi posluchači ocitl/a."
        case .en: return "Play the radio and you’ll see where you stand among the listeners."
        }
    }

    static var statsRankNeedsMinute: String {
        switch lang {
        case .cs: return "Pořadí se ti ukáže po první minutě poslechu."
        case .en: return "Your rank appears after your first minute of listening."
        }
    }

    static var statsRankCalculating: String {
        switch lang {
        case .cs: return "Pořadí se právě počítá…"
        case .en: return "Working out your rank…"
        }
    }

    static var statsRankFailed: String {
        switch lang {
        case .cs: return "Pořadí se teď nepodařilo načíst."
        case .en: return "Couldn’t load your rank right now."
        }
    }

    static var statsLeaderboardLocked: String {
        switch lang {
        case .cs: return "Žebříček se objeví, jakmile se v appce sejde dost posluchačů. Do té doby tu máš svůj vlastní čas s rádiem."
        case .en: return "The leaderboard appears once enough listeners have joined the app. Until then, here’s your own time with the radio."
        }
    }

    static var statsRetry: String {
        switch lang {
        case .cs: return "Zkusit znovu"
        case .en: return "Try again"
        }
    }

    static var statsOfflineNote: String {
        switch lang {
        case .cs: return "Offline – pořadí se aktualizuje po připojení."
        case .en: return "Offline – your rank updates once you’re back online."
        }
    }

    static var statsDisabledMessage: String {
        switch lang {
        case .cs: return "Statistiky jsou vypnuté. Tvůj čas poslechu se neměří ani neukládá."
        case .en: return "Stats are turned off. Your listening time isn't measured or stored."
        }
    }

    static var statsEnableAction: String {
        switch lang {
        case .cs: return "Zapnout"
        case .en: return "Turn on"
        }
    }

    static var statsHomeTitle: String {
        switch lang {
        case .cs: return "Tvoje statistiky poslechu"
        case .en: return "Your listening stats"
        }
    }

    static var settingsPrivacyPolicy: String {
        switch lang {
        case .cs: return "Zásady ochrany osobních údajů"
        case .en: return "Privacy Policy"
        }
    }

    // MARK: - News

    static var newsTitle: String {
        switch lang {
        case .cs: return "Novinky"
        case .en: return "News"
        }
    }

    static var newsLoadFailed: String {
        switch lang {
        case .cs: return "Nepodařilo se načíst novinky."
        case .en: return "Couldn't load news."
        }
    }

    static var newsEmpty: String {
        switch lang {
        case .cs: return "Zatím žádné novinky."
        case .en: return "No news yet."
        }
    }

    static var newsWatchVideo: String {
        switch lang {
        case .cs: return "Sledovat video"
        case .en: return "Watch video"
        }
    }

    /// Formats a date using the app's own CZ/EN language setting rather
    /// than the device's system locale — everything else in the app
    /// already follows `LocalizationManager`, independent of Settings ▸
    /// Language, and dates shouldn't be the one exception.
    static func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: lang == .cs ? "cs_CZ" : "en_US")
        formatter.dateStyle = .long
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    /// The local notification's title when a new "Novinka" is detected —
    /// see `NewsNotificationManager`. Reads from whatever `lang` was set
    /// to at the moment the check ran, same as everything else here.
    static var newsNotificationTitle: String {
        switch lang {
        case .cs: return "Nová novinka na Slow Down Rádiu"
        case .en: return "New post on Slow Down Rádijo"
        }
    }

    // MARK: - Notifications

    static var notificationsNewPostTitle: String {
        switch lang {
        case .cs: return "Nová novinka"
        case .en: return "New post"
        }
    }

    static var notificationsNewPostDescription: String {
        switch lang {
        case .cs: return "Upozornit, když na rádiu vyjde nová novinka."
        case .en: return "Get notified when a new post is published."
        }
    }
}

// Lives here rather than in `Show.swift`, which the widget also compiles
// without `L10n`.
// MARK: - Profil and accounts (app 1.3)

extension L10n {
    static var tabProfile: String {
        switch lang {
        case .cs: return "Profil"
        case .en: return "Profile"
        }
    }

    static var profileTitle: String {
        switch lang {
        case .cs: return "Profil"
        case .en: return "Profile"
        }
    }

    static var cancel: String {
        switch lang {
        case .cs: return "Zrušit"
        case .en: return "Cancel"
        }
    }

    static var profileSignInTitle: String {
        switch lang {
        case .cs: return "Přihlas se a piš do chatu"
        case .en: return "Sign in to write in the chat"
        }
    }

    static var profileSignInBody: String {
        switch lang {
        case .cs: return "Poslouchat a číst chat můžeš i bez účtu. Přihlášení potřebuješ jen k psaní."
        case .en: return "You can listen and read the chat without an account. You only need to sign in to write."
        }
    }

    static var signInApple: String {
        switch lang {
        case .cs: return "Pokračovat s Apple"
        case .en: return "Continue with Apple"
        }
    }

    static var signInGoogle: String {
        switch lang {
        case .cs: return "Pokračovat s Google"
        case .en: return "Continue with Google"
        }
    }

    static var signInEmail: String {
        switch lang {
        case .cs: return "Pokračovat e‑mailem"
        case .en: return "Continue with e‑mail"
        }
    }

    static var profileOtherSection: String {
        switch lang {
        case .cs: return "Ostatní"
        case .en: return "More"
        }
    }

    static var chatRulesTitle: String {
        switch lang {
        case .cs: return "Pravidla chatu"
        case .en: return "Chat rules"
        }
    }

    static var emailSignInTitle: String {
        switch lang {
        case .cs: return "Přihlášení e‑mailem"
        case .en: return "Sign in with e‑mail"
        }
    }

    static var emailSignInBody: String {
        switch lang {
        case .cs: return "Pošleme ti 6místný kód. Heslo si pamatovat nemusíš."
        case .en: return "We’ll send you a 6‑digit code. No password to remember."
        }
    }

    static var emailFieldLabel: String { "E‑mail" }

    static var emailFieldPlaceholder: String {
        switch lang {
        case .cs: return "tvuj@email.cz"
        case .en: return "you@example.com"
        }
    }

    static var emailSendCode: String {
        switch lang {
        case .cs: return "Poslat kód"
        case .en: return "Send code"
        }
    }

    static var emailNewAccountNote: String {
        switch lang {
        case .cs: return "Pokud účet ještě nemáš, tímhle ho rovnou založíš."
        case .en: return "If you don’t have an account yet, this creates one."
        }
    }

    static var emailInvalidAddress: String {
        switch lang {
        case .cs: return "Tohle nevypadá jako e‑mailová adresa."
        case .en: return "That doesn’t look like an e‑mail address."
        }
    }

    static var emailCodeTitle: String {
        switch lang {
        case .cs: return "Zadej kód z e‑mailu"
        case .en: return "Enter the code from the e‑mail"
        }
    }

    static func emailCodeBody(_ email: String) -> String {
        switch lang {
        case .cs: return "Poslali jsme ho na \(email). Platí 10 minut. Funguje i odkaz přímo v e‑mailu."
        case .en: return "We sent it to \(email). It’s valid for 10 minutes. The link in the e‑mail works too."
        }
    }

    static func emailResendIn(_ time: String) -> String {
        switch lang {
        case .cs: return "Poslat znovu za \(time)"
        case .en: return "Resend in \(time)"
        }
    }

    static var emailResend: String {
        switch lang {
        case .cs: return "Poslat nový kód"
        case .en: return "Send a new code"
        }
    }

    static var emailChange: String {
        switch lang {
        case .cs: return "Změnit e‑mail"
        case .en: return "Change e‑mail"
        }
    }

    static var emailCodeInvalid: String {
        switch lang {
        case .cs: return "Kód nesedí nebo už vypršel."
        case .en: return "The code is wrong or has expired."
        }
    }

    static func signInFailed(_ provider: String) -> String {
        switch lang {
        case .cs: return "Přihlášení přes \(provider) se nepovedlo. Zkus to znovu."
        case .en: return "Signing in with \(provider) didn’t work. Please try again."
        }
    }

    static var signInUnavailable: String {
        switch lang {
        case .cs: return "Tohle přihlášení zatím není k dispozici."
        case .en: return "This sign‑in isn’t available yet."
        }
    }

    static var errorOffline: String {
        switch lang {
        case .cs: return "Nejsi připojený k internetu. Zkus to znovu."
        case .en: return "You’re offline. Please try again."
        }
    }

    static var errorTooManyRequests: String {
        switch lang {
        case .cs: return "Moc pokusů za sebou. Zkus to za chvíli."
        case .en: return "Too many attempts. Please try again in a moment."
        }
    }

    static var errorGeneric: String {
        switch lang {
        case .cs: return "Něco se nepovedlo. Zkus to znovu."
        case .en: return "Something went wrong. Please try again."
        }
    }

    static var signInMethodEmail: String { "e‑mail" }

    static func signedInWith(_ method: String) -> String {
        switch lang {
        case .cs: return "Přihlášený přes \(method)"
        case .en: return "Signed in with \(method)"
        }
    }

    static var profileChatSection: String { "Chat" }

    static var profileAccountSection: String {
        switch lang {
        case .cs: return "Účet"
        case .en: return "Account"
        }
    }

    static var profileNickname: String {
        switch lang {
        case .cs: return "Přezdívka"
        case .en: return "Nickname"
        }
    }

    static var profileHiddenUsers: String {
        switch lang {
        case .cs: return "Skrytí uživatelé"
        case .en: return "Hidden listeners"
        }
    }

    static var profileSignInMethod: String {
        switch lang {
        case .cs: return "Přihlášení"
        case .en: return "Signed in with"
        }
    }

    static var profileSignOut: String {
        switch lang {
        case .cs: return "Odhlásit se"
        case .en: return "Sign out"
        }
    }

    static var profileDeleteAccount: String {
        switch lang {
        case .cs: return "Smazat účet"
        case .en: return "Delete account"
        }
    }

    static var profileHostRole: String {
        switch lang {
        case .cs: return "Moderátor rádia"
        case .en: return "Radio host"
        }
    }

    static var profileHostName: String {
        switch lang {
        case .cs: return "Jméno v chatu"
        case .en: return "Name in the chat"
        }
    }

    static var profileHostNameValue: String {
        switch lang {
        case .cs: return "z programu rádia"
        case .en: return "from the programme"
        }
    }

    static var dayToday: String {
        switch lang {
        case .cs: return "dnes"
        case .en: return "today"
        }
    }

    static var dayTomorrow: String {
        switch lang {
        case .cs: return "zítra"
        case .en: return "tomorrow"
        }
    }

    static func mutedBanner(day: String, time: String) -> String {
        switch lang {
        case .cs: return "Psaní do chatu máš pozastavené do \(day) \(time)"
        case .en: return "Your chat writing is paused until \(day) \(time)"
        }
    }

    static var blockedBanner: String {
        switch lang {
        case .cs: return "Psaní do chatu máš zablokované"
        case .en: return "You’re blocked from writing in the chat"
        }
    }

    static var mutedBannerBody: String {
        switch lang {
        case .cs: return "Číst a poslouchat můžeš dál."
        case .en: return "You can still read and listen."
        }
    }

    static var nicknameSetupTitle: String {
        switch lang {
        case .cs: return "Ještě přezdívka"
        case .en: return "One more thing: a nickname"
        }
    }

    static var nicknameSetupBody: String {
        switch lang {
        case .cs: return "Pod tímhle jménem tě uvidí ostatní v chatu."
        case .en: return "Others in the chat will see you under this name."
        }
    }

    static var nicknamePlaceholder: String {
        switch lang {
        case .cs: return "např. vinylovy_tom"
        case .en: return "e.g. vinyl_tom"
        }
    }

    static var nicknameRules: String {
        switch lang {
        case .cs: return "3–20 znaků: písmena bez diakritiky, číslice, tečka a podtržítko. Změnit ji půjde jednou za 24 hodin."
        case .en: return "3–20 characters: letters without accents, digits, dot and underscore. You can change it once every 24 hours."
        }
    }

    static var nicknameDone: String {
        switch lang {
        case .cs: return "Hotovo"
        case .en: return "Done"
        }
    }

    static var nicknameAvailable: String {
        switch lang {
        case .cs: return "Přezdívka je volná"
        case .en: return "This nickname is free"
        }
    }

    static var nicknameTaken: String {
        switch lang {
        case .cs: return "Tahle přezdívka je obsazená"
        case .en: return "This nickname is taken"
        }
    }

    static var nicknameReserved: String {
        switch lang {
        case .cs: return "Tahle přezdívka je vyhrazená"
        case .en: return "This nickname is reserved"
        }
    }

    static var nicknameInvalid: String {
        switch lang {
        case .cs: return "3–20 znaků bez mezer a diakritiky"
        case .en: return "3–20 characters, no spaces or accents"
        }
    }

    static var nicknameEditInfo: String {
        switch lang {
        case .cs: return "Přezdívku můžeš měnit jednou za 24 hodin."
        case .en: return "You can change your nickname once every 24 hours."
        }
    }

    static var nicknameSave: String {
        switch lang {
        case .cs: return "Uložit"
        case .en: return "Save"
        }
    }

    static func nicknameConfirmTitle(_ name: String) -> String {
        switch lang {
        case .cs: return "Změnit na \(name)?"
        case .en: return "Change to \(name)?"
        }
    }

    static var nicknameConfirmBody: String {
        switch lang {
        case .cs: return "Další změna bude možná až za 24 hodin. Tvoje starší zprávy se přejmenují taky."
        case .en: return "The next change will be possible in 24 hours. Your earlier messages will be renamed too."
        }
    }

    static var nicknameConfirmAction: String {
        switch lang {
        case .cs: return "Změnit přezdívku"
        case .en: return "Change nickname"
        }
    }

    static func nicknameCooldown(day: String, time: String) -> String {
        switch lang {
        case .cs: return "Další změna bude možná \(day) v \(time)."
        case .en: return "The next change will be possible \(day) at \(time)."
        }
    }

    static var signOutConfirmTitle: String {
        switch lang {
        case .cs: return "Odhlásit se?"
        case .en: return "Sign out?"
        }
    }

    static var signOutConfirmBody: String {
        switch lang {
        case .cs: return "Chat budeš dál vidět, psát půjde po novém přihlášení. Uložené skladby zmizí z tohohle zařízení, v účtu ti zůstanou."
        case .en: return "You’ll still see the chat; to write, sign in again. Saved songs leave this device but stay in your account."
        }
    }

    static var deleteAccountConfirmTitle: String {
        switch lang {
        case .cs: return "Smazat účet natrvalo?"
        case .en: return "Delete your account for good?"
        }
    }

    static var deleteAccountConfirmBody: String {
        switch lang {
        case .cs: return "Smažeme přezdívku, přihlášení, statistiky poslechu i uložené skladby. Tvoje zprávy v chatu zůstanou jako „Smazaný účet“. Vrátit to nepůjde."
        case .en: return "We’ll delete your nickname, sign‑in, listening stats and saved songs. Your chat messages stay as “Deleted account”. This can’t be undone."
        }
    }

    static var deletedAccount: String {
        switch lang {
        case .cs: return "Smazaný účet"
        case .en: return "Deleted account"
        }
    }

    static var hiddenUsersBody: String {
        switch lang {
        case .cs: return "Jejich zprávy v chatu nevidíš. Oni o tom nevědí."
        case .en: return "You don’t see their messages in the chat. They don’t know."
        }
    }

    static var hiddenUsersEmpty: String {
        switch lang {
        case .cs: return "Nikoho jsi zatím neskryl."
        case .en: return "You haven’t hidden anyone."
        }
    }

    static var hiddenUsersShow: String {
        switch lang {
        case .cs: return "Zobrazit"
        case .en: return "Show"
        }
    }

    static var chatRulesIntro: String {
        switch lang {
        case .cs: return "Chat je společný prostor posluchačů a moderátorů Slow Down Rádija."
        case .en: return "The chat is a shared space for Slow Down Rádijo’s listeners and hosts."
        }
    }

    static var chatRule1: String {
        switch lang {
        case .cs: return "Buď na ostatní slušný. Žádné urážky, nenávist ani obtěžování."
        case .en: return "Be kind. No insults, hate or harassment."
        }
    }

    static var chatRule2: String {
        switch lang {
        case .cs: return "Nespamuj a nepiš reklamu. Odkazy jen k hudbě a vysílání."
        case .en: return "No spam or ads. Links only about music and the broadcast."
        }
    }

    static var chatRule3: String {
        switch lang {
        case .cs: return "Nesdílej cizí osobní údaje."
        case .en: return "Don’t share other people’s personal data."
        }
    }

    static var chatRule4: String {
        switch lang {
        case .cs: return "Moderátoři můžou zprávu smazat, autora ztlumit nebo zablokovat."
        case .en: return "Hosts can delete a message, mute its author or block them."
        }
    }

    static var chatRule5: String {
        switch lang {
        case .cs: return "Nevhodnou zprávu nahlas podržením prstu na ní."
        case .en: return "Report an inappropriate message by pressing and holding it."
        }
    }
}

// MARK: - Chat (app 1.3)

extension L10n {
    static var chatTitle: String {
        switch lang {
        case .cs: return "Chat"
        case .en: return "Chat"
        }
    }

    static var chatOpen: String {
        switch lang {
        case .cs: return "Otevřít chat"
        case .en: return "Open the chat"
        }
    }

    static var chatToday: String {
        switch lang {
        case .cs: return "Dnes"
        case .en: return "Today"
        }
    }

    static var chatYesterday: String {
        switch lang {
        case .cs: return "Včera"
        case .en: return "Yesterday"
        }
    }

    static var chatNoShow: String {
        switch lang {
        case .cs: return "Hudba bez moderace"
        case .en: return "Music, no host"
        }
    }

    static var chatPlaceholder: String {
        switch lang {
        case .cs: return "Napiš zprávu…"
        case .en: return "Write a message…"
        }
    }

    static var chatWritingAs: String {
        switch lang {
        case .cs: return "Píšeš jako"
        case .en: return "Writing as"
        }
    }

    static var chatSignInToSend: String {
        switch lang {
        case .cs: return "Pro odeslání se přihlas"
        case .en: return "Sign in to send"
        }
    }

    static var chatPinned: String {
        switch lang {
        case .cs: return "Připnuto"
        case .en: return "Pinned"
        }
    }

    static var chatDeletedByModerator: String {
        switch lang {
        case .cs: return "Zprávu odstranil moderátor"
        case .en: return "Removed by a moderator"
        }
    }

    static var chatQuietTitle: String {
        switch lang {
        case .cs: return "Dnes zatím nikdo nepsal"
        case .en: return "No one’s written today yet"
        }
    }

    static var chatQuietBody: String {
        switch lang {
        case .cs: return "Napiš první – třeba jak se ti líbí, co zrovna hraje."
        case .en: return "Be the first – maybe say what you think of what's on."
        }
    }

    static var chatHomeQuiet: String {
        switch lang {
        case .cs: return "Dnes zatím nikdo nepsal. Napiš první 👋"
        case .en: return "No one’s written today yet. Be the first 👋"
        }
    }

    static var chatStarterHello: String {
        switch lang {
        case .cs: return "Ahoj 👋"
        case .en: return "Hi 👋"
        }
    }

    static var chatStarterWhatPlayed: String {
        switch lang {
        case .cs: return "Co to teď hrálo?"
        case .en: return "What was that track?"
        }
    }

    static var chatSending: String {
        switch lang {
        case .cs: return "Odesílám…"
        case .en: return "Sending…"
        }
    }

    static var chatNotSent: String {
        switch lang {
        case .cs: return "Neodesláno"
        case .en: return "Not sent"
        }
    }

    static var chatRetry: String {
        switch lang {
        case .cs: return "Zkusit znovu"
        case .en: return "Try again"
        }
    }

    static var chatJoinTitle: String {
        switch lang {
        case .cs: return "Připoj se do chatu"
        case .en: return "Join the chat"
        }
    }

    static var chatJoinBody: String {
        switch lang {
        case .cs: return "Číst může každý. Psát můžeš po přihlášení — zabere to pár vteřin a rozepsaná zpráva se pak odešle sama."
        case .en: return "Anyone can read. To write, sign in — it takes a few seconds and your message is sent right after."
        }
    }

    static var chatRateLimited: String {
        switch lang {
        case .cs: return "Zpomal trochu 🙂 Další zprávu pošleš za pár vteřin."
        case .en: return "Slow down a little 🙂 You can send another message in a few seconds."
        }
    }

    static var chatDuplicate: String {
        switch lang {
        case .cs: return "Tuhle zprávu jsi právě poslal(a)."
        case .en: return "You've just sent this message."
        }
    }

    static var chatLinksNeedAccount: String {
        switch lang {
        case .cs: return "Odkazy můžou posílat jen registrovaní Slowriders. Zaregistrovat se můžeš v Profilu."
        case .en: return "Only registered Slowriders can post links. You can register in Profil."
        }
    }

    static var chatNotNow: String {
        switch lang {
        case .cs: return "Teď ne"
        case .en: return "Not now"
        }
    }

    static var chatJoinLegal: String {
        switch lang {
        case .cs: return "Pokračováním souhlasíš s Pravidly chatu a Zásadami ochrany soukromí."
        case .en: return "By continuing you agree to the Chat rules and the Privacy policy."
        }
    }

    static var chatCopy: String {
        switch lang {
        case .cs: return "Kopírovat"
        case .en: return "Copy"
        }
    }

    static var chatEmoji: String {
        switch lang {
        case .cs: return "Emoji"
        case .en: return "Emoji"
        }
    }

    static var chatSend: String {
        switch lang {
        case .cs: return "Odeslat"
        case .en: return "Send"
        }
    }

    static var chatClose: String {
        switch lang {
        case .cs: return "Zavřít"
        case .en: return "Close"
        }
    }

    static var chatLoadFailed: String {
        switch lang {
        case .cs: return "Chat se teď nepodařilo načíst."
        case .en: return "The chat couldn't load right now."
        }
    }

    static var chatShowRules: String {
        switch lang {
        case .cs: return "Pravidla chatu"
        case .en: return "Chat rules"
        }
    }

    static func chatSentAs(_ name: String) -> String {
        switch lang {
        case .cs: return "Odesláno jako \(name)"
        case .en: return "Sent as \(name)"
        }
    }

    static func chatNamesAndMore(_ names: String, _ count: Int) -> String {
        switch lang {
        case .cs: return "\(names) a \(count) další"
        case .en: return "\(names) and \(count) more"
        }
    }

    /// "↓ 3 nové zprávy" (plural; Android: `L10nLogic.chatNewMessages`).
    static func chatNewMessages(_ count: Int) -> String {
        switch lang {
        case .cs:
            if count == 1 { return "1 nová zpráva" }
            if (2...4).contains(count) { return "\(count) nové zprávy" }
            return "\(count) nových zpráv"
        case .en:
            return count == 1 ? "1 new message" : "\(count) new messages"
        }
    }
}

// MARK: - Chat moderation and DJ invites (app 1.3)

extension L10n {
    static var errorInviteOtherHost: String {
        switch lang {
        case .cs: return "Tvůj účet už je propojený s jiným moderátorem."
        case .en: return "Your account is already linked to another host."
        }
    }

    static var errorRestoreExpired: String {
        switch lang {
        case .cs: return "Zprávu už nejde vrátit."
        case .en: return "The message can't be restored any more."
        }
    }

    static var errorNotModerator: String {
        switch lang {
        case .cs: return "Na tohle nemáš oprávnění."
        case .en: return "You aren't allowed to do that."
        }
    }

    static var errorUserInvalid: String {
        switch lang {
        case .cs: return "Tohohle posluchače nejde ztlumit ani zablokovat."
        case .en: return "This listener can't be muted or blocked."
        }
    }

    static var errorMessageNotFound: String {
        switch lang {
        case .cs: return "Zpráva už v chatu není."
        case .en: return "The message is no longer in the chat."
        }
    }

    static var errorMuted: String {
        switch lang {
        case .cs: return "Psaní do chatu máš teď pozastavené."
        case .en: return "Your chat writing is paused right now."
        }
    }

    static var chatMenuPin: String {
        switch lang {
        case .cs: return "Připnout zprávu"
        case .en: return "Pin message"
        }
    }

    static var chatMenuUnpin: String {
        switch lang {
        case .cs: return "Odepnout zprávu"
        case .en: return "Unpin message"
        }
    }

    static var chatMenuCopy: String {
        switch lang {
        case .cs: return "Kopírovat text"
        case .en: return "Copy text"
        }
    }

    // Replies (1.4, Figma Chat ▸ "Chat 1.4 — Odpovědi na zprávy")

    static var chatMenuReply: String {
        switch lang {
        case .cs: return "Odpovědět"
        case .en: return "Reply"
        }
    }

    static var chatMenuEdit: String {
        switch lang {
        case .cs: return "Upravit"
        case .en: return "Edit"
        }
    }

    /// Above the field while the listener changes their message (1.7).
    static var chatEditing: String {
        switch lang {
        case .cs: return "Upravuješ zprávu"
        case .en: return "Editing message"
        }
    }

    static var chatEditCancel: String {
        switch lang {
        case .cs: return "Zrušit úpravu"
        case .en: return "Cancel editing"
        }
    }

    static var chatEditSave: String {
        switch lang {
        case .cs: return "Uložit úpravu"
        case .en: return "Save edit"
        }
    }

    /// Next to the time of a changed message.
    static var chatEdited: String {
        switch lang {
        case .cs: return "upraveno"
        case .en: return "edited"
        }
    }

    static var chatEditExpired: String {
        switch lang {
        case .cs: return "Zprávu jde upravit jen 15 minut po odeslání."
        case .en: return "A message can only be edited for 15 minutes after sending."
        }
    }

    static var chatEditUnavailable: String {
        switch lang {
        case .cs: return "Tahle zpráva už upravit nejde."
        case .en: return "This message can no longer be edited."
        }
    }

    static func chatReplyingTo(_ name: String) -> String {
        switch lang {
        case .cs: return "Odpovídáš: \(name)"
        case .en: return "Replying to \(name)"
        }
    }

    static var chatReplyCancel: String {
        switch lang {
        case .cs: return "Zrušit odpověď"
        case .en: return "Cancel reply"
        }
    }

    static var chatQuoteYou: String {
        switch lang {
        case .cs: return "Ty"
        case .en: return "You"
        }
    }

    static var chatQuoteUnavailable: String {
        switch lang {
        case .cs: return "Původní zpráva už tu není"
        case .en: return "The original message is no longer here"
        }
    }

    static var chatHomeToYou: String {
        switch lang {
        case .cs: return "tobě"
        case .en: return "you"
        }
    }

    static var chatBackToLatest: String {
        switch lang {
        case .cs: return "Zpět na nejnovější"
        case .en: return "Back to latest"
        }
    }

    static var chatReplyUnavailable: String {
        switch lang {
        case .cs: return "Zpráva, na kterou odpovídáš, už tu není."
        case .en: return "The message you're replying to is no longer here."
        }
    }

    static func chatReplyTo(_ name: String) -> String {
        switch lang {
        case .cs: return "Odpověď pro \(name)"
        case .en: return "Reply to \(name)"
        }
    }

    static var chatReplyToYou: String {
        switch lang {
        case .cs: return "Odpověď na tvou zprávu"
        case .en: return "Reply to your message"
        }
    }

    static var chatMenuDelete: String {
        switch lang {
        case .cs: return "Smazat zprávu"
        case .en: return "Delete message"
        }
    }

    static var chatMenuMute: String {
        switch lang {
        case .cs: return "Ztlumit…"
        case .en: return "Mute…"
        }
    }

    static var chatMenuUnmute: String {
        switch lang {
        case .cs: return "Zrušit ztlumení"
        case .en: return "Unmute"
        }
    }

    static var chatMenuBlock: String {
        switch lang {
        case .cs: return "Zablokovat…"
        case .en: return "Block…"
        }
    }

    static var chatMenuReport: String {
        switch lang {
        case .cs: return "Nahlásit zprávu"
        case .en: return "Report message"
        }
    }

    static var chatMuteBody: String {
        switch lang {
        case .cs: return "Dál bude poslouchat a číst chat, jen do něj nic nenapíše. Ostatní posluchači ztlumení neuvidí."
        case .en: return "They can still listen and read the chat, just not write. Other listeners won't see the mute."
        }
    }

    static var chatMuteHour: String {
        switch lang {
        case .cs: return "1 hodina"
        case .en: return "1 hour"
        }
    }

    static var chatMuteDay: String {
        switch lang {
        case .cs: return "24 hodin"
        case .en: return "24 hours"
        }
    }

    static var chatMuteWeek: String {
        switch lang {
        case .cs: return "7 dní"
        case .en: return "7 days"
        }
    }

    static var chatMuteActionHour: String {
        switch lang {
        case .cs: return "Ztlumit na 1 hodinu"
        case .en: return "Mute for 1 hour"
        }
    }

    static var chatMuteActionDay: String {
        switch lang {
        case .cs: return "Ztlumit na 24 hodin"
        case .en: return "Mute for 24 hours"
        }
    }

    static var chatMuteActionWeek: String {
        switch lang {
        case .cs: return "Ztlumit na 7 dní"
        case .en: return "Mute for 7 days"
        }
    }

    static var chatUndo: String {
        switch lang {
        case .cs: return "Vrátit"
        case .en: return "Undo"
        }
    }

    static var chatBlockBody: String {
        switch lang {
        case .cs: return "Do chatu už nenapíše, dokud blokaci nezruší správce rádia. Jeho dosavadní zprávy zůstanou — smazat je můžeš zvlášť."
        case .en: return "They won't be able to write until the radio's admin lifts the block. Their messages so far stay — you can delete them one by one."
        }
    }

    static var chatBlockAction: String {
        switch lang {
        case .cs: return "Zablokovat"
        case .en: return "Block"
        }
    }

    static var chatDeletedToast: String {
        switch lang {
        case .cs: return "Zpráva smazána"
        case .en: return "Message deleted"
        }
    }

    static var chatReportedToast: String {
        switch lang {
        case .cs: return "Díky. Zprávu uvidí moderátoři."
        case .en: return "Thanks. The moderators will see it."
        }
    }

    static var chatPinnedToast: String {
        switch lang {
        case .cs: return "Zpráva připnuta"
        case .en: return "Message pinned"
        }
    }

    static var chatUnpinnedToast: String {
        switch lang {
        case .cs: return "Zpráva odepnuta"
        case .en: return "Message unpinned"
        }
    }

    static var inviteKicker: String {
        switch lang {
        case .cs: return "Pozvánka pro moderátora"
        case .en: return "Host invite"
        }
    }

    static var inviteTitleGeneric: String {
        switch lang {
        case .cs: return "Propoj účet jako moderátor"
        case .en: return "Link your account as a host"
        }
    }

    static var inviteBody: String {
        switch lang {
        case .cs: return "V chatu pak budeš psát pod jménem z programu se štítkem DJ a můžeš připínat, mazat a ztlumovat zprávy."
        case .en: return "In the chat you'll then write under your name from the programme with a DJ tag, and you can pin, delete and mute."
        }
    }

    static var inviteSample: String {
        switch lang {
        case .cs: return "Dobré ráno! Co dnes posloucháte u kafe? ☕"
        case .en: return "Good morning! What are you listening to with your coffee? ☕"
        }
    }

    static var inviteOneUse: String {
        switch lang {
        case .cs: return "Pozvánka jde použít jen jednou."
        case .en: return "The invite works only once."
        }
    }

    static var inviteDoneBody: String {
        switch lang {
        case .cs: return "Tvůj účet je propojený. Takhle tě uvidí posluchači:"
        case .en: return "Your account is linked. This is how listeners will see you:"
        }
    }

    static var inviteDoneHint: String {
        switch lang {
        case .cs: return "Podržením prstu na zprávě ji připneš, smažeš nebo ztlumíš autora."
        case .en: return "Press and hold a message to pin it, delete it or mute its author."
        }
    }

    static var inviteOpenChat: String {
        switch lang {
        case .cs: return "Otevřít chat"
        case .en: return "Open the chat"
        }
    }

    static var inviteInvalidTitle: String {
        switch lang {
        case .cs: return "Pozvánka už neplatí"
        case .en: return "This invite has expired"
        }
    }

    static var inviteInvalidBody: String {
        switch lang {
        case .cs: return "Odkaz vypršel nebo už byl použitý. Napiš rádiu a pošleme ti nový."
        case .en: return "The link has expired or was already used. Write to the radio and we'll send a new one."
        }
    }

    static var inviteLinking: String {
        switch lang {
        case .cs: return "Propojuju účet…"
        case .en: return "Linking your account…"
        }
    }

    static var inviteClose: String {
        switch lang {
        case .cs: return "Zavřít"
        case .en: return "Close"
        }
    }

    static func chatMenuHide(_ name: String) -> String {
        switch lang {
        case .cs: return "Skrýt zprávy od \(name)"
        case .en: return "Hide messages from \(name)"
        }
    }

    static func chatMutedStatus(_ day: String, _ time: String, _ by: String) -> String {
        switch lang {
        case .cs: return "Ztlumený do \(day) \(time) · ztlumil \(by)"
        case .en: return "Muted until \(day) \(time) · by \(by)"
        }
    }

    static func chatBlockedStatus(_ by: String) -> String {
        switch lang {
        case .cs: return "Zablokovaný · zablokoval \(by)"
        case .en: return "Blocked · by \(by)"
        }
    }

    static func chatRemainingHours(_ hours: Int) -> String {
        switch lang {
        case .cs: return "zbývá \(hours) h"
        case .en: return "\(hours)h left"
        }
    }

    static func chatRemainingMinutes(_ minutes: Int) -> String {
        switch lang {
        case .cs: return "zbývá \(minutes) min"
        case .en: return "\(minutes)m left"
        }
    }

    static func chatMuteTitle(_ name: String) -> String {
        switch lang {
        case .cs: return "Ztlumit \(name)"
        case .en: return "Mute \(name)"
        }
    }

    static func chatMutedToast(_ name: String, _ day: String, _ time: String) -> String {
        switch lang {
        case .cs: return "\(name) je ztlumený do \(day) \(time)"
        case .en: return "\(name) is muted until \(day) \(time)"
        }
    }

    static func chatUnmutedToast(_ name: String) -> String {
        switch lang {
        case .cs: return "\(name) už není ztlumený"
        case .en: return "\(name) is no longer muted"
        }
    }

    static func chatBlockTitle(_ name: String) -> String {
        switch lang {
        case .cs: return "Zablokovat \(name)?"
        case .en: return "Block \(name)?"
        }
    }

    static func chatBlockedToast(_ name: String) -> String {
        switch lang {
        case .cs: return "\(name) je zablokovaný"
        case .en: return "\(name) is blocked"
        }
    }

    static func chatHiddenToast(_ name: String) -> String {
        switch lang {
        case .cs: return "Zprávy od \(name) už neuvidíš"
        case .en: return "You won't see messages from \(name)"
        }
    }

    static func inviteTitle(_ name: String) -> String {
        switch lang {
        case .cs: return "Propoj účet jako \(name)"
        case .en: return "Link your account as \(name)"
        }
    }

    static func inviteValidUntil(_ date: String) -> String {
        switch lang {
        case .cs: return "Pozvánka platí do \(date) a jde použít jen jednou."
        case .en: return "The invite is valid until \(date) and works only once."
        }
    }

    static func inviteDoneTitle(_ name: String) -> String {
        switch lang {
        case .cs: return "Hotovo, jsi \(name)"
        case .en: return "Done, you're \(name)"
        }
    }

}

// MARK: - Chat v3: Slowriders, dashboard, admin (app 1.3)

extension L10n {
    static var chatNicknameTitle: String {
        switch lang {
        case .cs: return "Tvoje přezdívka"
        case .en: return "Your nickname"
        }
    }

    static var chatNicknameBody: String {
        switch lang {
        case .cs: return "Pod tímhle jménem tě uvidí ostatní v chatu. Účet k tomu nepotřebuješ."
        case .en: return "Others in the chat will see you under this name. No account needed."
        }
    }

    static var chatNicknameRules: String {
        switch lang {
        case .cs: return "3–20 znaků: písmena bez diakritiky, číslice, tečka a podtržítko. Změnit ji půjde po registraci v Profilu."
        case .en: return "3–20 characters: letters without accents, digits, dot and underscore. You can change it after registering, in Profile."
        }
    }

    static var chatNicknameSend: String {
        switch lang {
        case .cs: return "Uložit a odeslat zprávu"
        case .en: return "Save and send"
        }
    }

    static var chatHaveAccount: String {
        switch lang {
        case .cs: return "Už máš účet?"
        case .en: return "Already have an account?"
        }
    }

    static var chatSignInLink: String {
        switch lang {
        case .cs: return "Přihlas se"
        case .en: return "Sign in"
        }
    }

    static var chatSignInTitle: String {
        switch lang {
        case .cs: return "Přihlas se"
        case .en: return "Sign in"
        }
    }

    static var chatSignInBody: String {
        switch lang {
        case .cs: return "Máš účet z jiného telefonu? Přihlas se a vrátí se ti přezdívka i statistiky poslechu."
        case .en: return "Have an account from another phone? Sign in to get your nickname and listening stats back."
        }
    }

    static var chatBackToNickname: String {
        switch lang {
        case .cs: return "Zpět k přezdívce"
        case .en: return "Back to the nickname"
        }
    }

    static var chatFirstMessageHint: String {
        switch lang {
        case .cs: return "Při první zprávě si zvolíš přezdívku"
        case .en: return "You'll pick a nickname with your first message"
        }
    }

    static var chatHostBadge: String {
        switch lang {
        case .cs: return "Moderátor"
        case .en: return "Host"
        }
    }

    static var welcomeSlowrider: String {
        switch lang {
        case .cs: return "Vítej mezi Slowriders!"
        case .en: return "Welcome to the Slowriders!"
        }
    }

    static var welcomeSlowriderNickname: String {
        switch lang {
        case .cs: return "Vítej mezi Slowriders! Přezdívku teď můžeš změnit."
        case .en: return "Welcome to the Slowriders! You can change your nickname now."
        }
    }

    static var benefitProfileTitle: String {
        switch lang {
        case .cs: return "Správu profilu"
        case .en: return "Your own profile"
        }
    }

    static var benefitProfileBody: String {
        switch lang {
        case .cs: return "Přezdívku v chatu si změníš, kdy budeš chtít."
        case .en: return "Change your chat nickname whenever you like."
        }
    }

    static var benefitStatsTitle: String {
        switch lang {
        case .cs: return "Statistiky u tebe, ne u telefonu"
        case .en: return "Stats that stay with you"
        }
    }

    static var benefitStatsBody: String {
        switch lang {
        case .cs: return "Poslech i uložené skladby máš u účtu, takže ti zůstanou i na novém telefonu."
        case .en: return "Your listening and saved songs are kept in your account, so they move with you to a new phone."
        }
    }

    static var benefitMoreTitle: String {
        switch lang {
        case .cs: return "Víc funkcí"
        case .en: return "More to come"
        }
    }

    static var benefitMoreBody: String {
        switch lang {
        case .cs: return "Další výhody pro Slowridery budou přibývat."
        case .en: return "More perks for Slowriders are on the way."
        }
    }

    static var slowriderTitle: String {
        switch lang {
        case .cs: return "Staň se Slowriderem"
        case .en: return "Become a Slowrider"
        }
    }

    static var slowriderBenefitsIntro: String {
        switch lang {
        case .cs: return "Poslouchat, psát do chatu i ukládat skladby můžeš bez účtu. Registrace ti k tomu přidá:"
        case .en: return "You can listen, write in the chat and save songs without an account. Registering adds:"
        }
    }

    static var slowriderRegister: String {
        switch lang {
        case .cs: return "Zaregistrovat se"
        case .en: return "Register"
        }
    }

    static var slowrideTitle: String {
        switch lang {
        case .cs: return "Tvůj Slowride"
        case .en: return "Your Slowride"
        }
    }

    static var slowrideMember: String {
        switch lang {
        case .cs: return "Slowriderem"
        case .en: return "Slowrider for"
        }
    }

    static var slowrideListened: String {
        switch lang {
        case .cs: return "Odposloucháno"
        case .en: return "Listened"
        }
    }

    static var slowrideChatMessages: String {
        switch lang {
        case .cs: return "Zprávy v chatu"
        case .en: return "Chat messages"
        }
    }

    static var slowrideVoiceMessages: String {
        switch lang {
        case .cs: return "Hlasové vzkazy"
        case .en: return "Voice messages"
        }
    }

    static var slowrideTopShows: String {
        switch lang {
        case .cs: return "Nejoblíbenější pořady"
        case .en: return "Favourite shows"
        }
    }

    static var registerNicknameTitle: String {
        switch lang {
        case .cs: return "Přezdívku změníš s účtem"
        case .en: return "Register to change your nickname"
        }
    }

    static var profileWritingWithoutAccount: String {
        switch lang {
        case .cs: return "Píšeš do chatu bez účtu"
        case .en: return "Writing in the chat without an account"
        }
    }

    static var profileDeleteData: String {
        switch lang {
        case .cs: return "Smazat moje údaje"
        case .en: return "Delete my data"
        }
    }

    static var deleteDataConfirmTitle: String {
        switch lang {
        case .cs: return "Smazat moje údaje?"
        case .en: return "Delete my data?"
        }
    }

    static var deleteDataConfirmBody: String {
        switch lang {
        case .cs: return "Smaže se přezdívka a statistiky poslechu z tohohle telefonu. Zprávy v chatu zůstanou jako „Smazaný účet“."
        case .en: return "Your nickname and the listening stats from this phone will be deleted. Chat messages stay as “Deleted account”."
        }
    }

    static var adminSection: String {
        switch lang {
        case .cs: return "Správa"
        case .en: return "Admin"
        }
    }

    static var adminModerators: String {
        switch lang {
        case .cs: return "Moderátoři"
        case .en: return "Hosts"
        }
    }

    static var adminModeratorsBody: String {
        switch lang {
        case .cs: return "Moderátor s propojeným účtem píše v chatu pod jménem z programu se štítkem a může moderovat všechny své pořady."
        case .en: return "A host with a linked account writes under their name from the programme, with a tag, and can moderate all their shows."
        }
    }

    static var adminInviteModerator: String {
        switch lang {
        case .cs: return "Pozvat moderátora"
        case .en: return "Invite a host"
        }
    }

    static var adminLinked: String {
        switch lang {
        case .cs: return "Propojený"
        case .en: return "Linked"
        }
    }

    static var adminNoAccount: String {
        switch lang {
        case .cs: return "Bez účtu"
        case .en: return "No account"
        }
    }

    static var adminInviteBody: String {
        switch lang {
        case .cs: return "Vyber moderátora z programu; propojí se všechny jeho pořady. Odkaz platí 7 dní a jde použít jen jednou."
        case .en: return "Pick a host from the programme; all their shows are linked. The link works for 7 days, once."
        }
    }

    static var adminAlreadyLinked: String {
        switch lang {
        case .cs: return "Už propojený"
        case .en: return "Already linked"
        }
    }

    static var adminGuestHost: String {
        switch lang {
        case .cs: return "Host mimo program"
        case .en: return "Guest host"
        }
    }

    static var adminGuestHostBody: String {
        switch lang {
        case .cs: return "Zadáš jméno, pod kterým bude psát"
        case .en: return "You'll enter the name they write under"
        }
    }

    static var adminGuestNamePlaceholder: String {
        switch lang {
        case .cs: return "Jméno hosta"
        case .en: return "Guest's name"
        }
    }

    static var adminCreateInvite: String {
        switch lang {
        case .cs: return "Vytvořit pozvánku"
        case .en: return "Create an invite"
        }
    }

    static var adminInviteReady: String {
        switch lang {
        case .cs: return "Pozvánka je připravená"
        case .en: return "The invite is ready"
        }
    }

    static var adminShareLink: String {
        switch lang {
        case .cs: return "Sdílet odkaz"
        case .en: return "Share the link"
        }
    }

    static var adminCopyLink: String {
        switch lang {
        case .cs: return "Kopírovat odkaz"
        case .en: return "Copy the link"
        }
    }

    static var adminCopied: String {
        switch lang {
        case .cs: return "Zkopírováno"
        case .en: return "Copied"
        }
    }

    static var adminShows: String {
        switch lang {
        case .cs: return "Pořady"
        case .en: return "Shows"
        }
    }

    static var adminAccount: String {
        switch lang {
        case .cs: return "Účet"
        case .en: return "Account"
        }
    }

    static var adminWritesAs: String {
        switch lang {
        case .cs: return "V chatu píše jako"
        case .en: return "Writes in the chat as"
        }
    }

    static var adminSendNewInvite: String {
        switch lang {
        case .cs: return "Poslat novou pozvánku"
        case .en: return "Send a new invite"
        }
    }

    static var adminUnlink: String {
        switch lang {
        case .cs: return "Odpojit účet"
        case .en: return "Unlink the account"
        }
    }

    static var adminUnlinkNote: String {
        switch lang {
        case .cs: return "Po odpojení bude psát pod svou přezdívkou, bez štítku Moderátor a bez moderování."
        case .en: return "Once unlinked they write under their nickname, without the Host tag or moderation."
        }
    }

    static var adminAdmins: String {
        switch lang {
        case .cs: return "Správci"
        case .en: return "Admins"
        }
    }

    static var adminAdminsBody: String {
        switch lang {
        case .cs: return "Správce moderuje chat pod svou přezdívkou a může zrušit blokaci. Superadmin navíc zve moderátory a spravuje správce."
        case .en: return "An admin moderates under their nickname and can lift blocks. The superadmin also invites hosts and manages admins."
        }
    }

    static var adminYou: String {
        switch lang {
        case .cs: return "ty"
        case .en: return "you"
        }
    }

    static var adminSuperadmin: String {
        switch lang {
        case .cs: return "Superadmin"
        case .en: return "Superadmin"
        }
    }

    static var adminAddAdmin: String {
        switch lang {
        case .cs: return "Přidat správce"
        case .en: return "Add an admin"
        }
    }

    static var adminRemove: String {
        switch lang {
        case .cs: return "Odebrat"
        case .en: return "Remove"
        }
    }

    static var adminAddAdminBody: String {
        switch lang {
        case .cs: return "Správcem může být jen registrovaný Slowrider. Najdi ho podle přezdívky."
        case .en: return "Only a registered Slowrider can be an admin. Find them by nickname."
        }
    }

    static var adminSearchPlaceholder: String {
        switch lang {
        case .cs: return "Přezdívka"
        case .en: return "Nickname"
        }
    }

    static var adminAlreadyAdmin: String {
        switch lang {
        case .cs: return "Už je správce"
        case .en: return "Already an admin"
        }
    }

    static var adminNotRegistered: String {
        switch lang {
        case .cs: return "Píše bez účtu, nejde vybrat"
        case .en: return "Writes without an account, can't be chosen"
        }
    }

    static var adminMakeAdmin: String {
        switch lang {
        case .cs: return "Udělat správcem"
        case .en: return "Make admin"
        }
    }

    static var errorNotSuperadmin: String {
        switch lang {
        case .cs: return "Na tohle potřebuješ roli superadmina."
        case .en: return "This needs the superadmin role."
        }
    }

    static var errorHostInvalid: String {
        switch lang {
        case .cs: return "Tohle jméno moderátora nejde použít."
        case .en: return "This host name can't be used."
        }
    }

    static func slowriderCardBody(_ nickname: String) -> String {
        switch lang {
        case .cs: return "Přezdívka \(nickname) ti zůstane a změníš ji, kdy budeš chtít. Statistiky poslechu se uloží k účtu, takže je nepřijdeš ani s novým telefonem."
        case .en: return "You keep \(nickname) and can change it whenever you like. Your listening stats are saved to the account, so a new phone won't lose them."
        }
    }

    static func registerBody(_ nickname: String) -> String {
        switch lang {
        case .cs: return "Zaregistruj se a \(nickname) ti zůstane i se všemi zprávami. Hned potom ji můžeš změnit, bez čekání."
        case .en: return "Register and keep \(nickname) with all your messages. You can change it right after, no waiting."
        }
    }

    static func slowriderSinceLong(_ date: String) -> String {
        switch lang {
        case .cs: return "Jsi součástí Slowriders od \(date)"
        case .en: return "A Slowrider since \(date)"
        }
    }

    static func slowriderSince(_ date: String) -> String {
        switch lang {
        case .cs: return "Slowrider od \(date)"
        case .en: return "Slowrider since \(date)"
        }
    }

    static func adminInvitePending(_ date: String) -> String {
        switch lang {
        case .cs: return "Pozvánka čeká, platí do \(date)"
        case .en: return "Invite pending, valid until \(date)"
        }
    }

    static func adminInviteReadyBody(_ name: String) -> String {
        switch lang {
        case .cs: return "Pošli odkaz pro \(name), třeba přes WhatsApp. Po otevření se v appce přihlásí a účet se propojí."
        case .en: return "Send the link to \(name), e.g. on WhatsApp. Opening it, they sign in in the app and the account is linked."
        }
    }

    static func adminInviteValidity(_ date: String) -> String {
        switch lang {
        case .cs: return "Platí do \(date) · jen jednou"
        case .en: return "Valid until \(date) · once"
        }
    }

    static func adminInviteShareMessage(_ name: String) -> String {
        switch lang {
        case .cs: return "Pozvánka do chatu Slow Down Rádija pro \(name)"
        case .en: return "Slow Down Rádijo chat invite for \(name)"
        }
    }

    static func adminLinkedOn(_ date: String) -> String {
        switch lang {
        case .cs: return "propojený \(date)"
        case .en: return "linked \(date)"
        }
    }

    static func adminUnlinkConfirm(_ name: String) -> String {
        switch lang {
        case .cs: return "Odpojit účet \(name)?"
        case .en: return "Unlink \(name)?"
        }
    }

    static func adminAdminSince(_ date: String) -> String {
        switch lang {
        case .cs: return "Správce od \(date)"
        case .en: return "Admin since \(date)"
        }
    }

    static func adminRemoveAdmin(_ name: String) -> String {
        switch lang {
        case .cs: return "Odebrat \(name) ze správců?"
        case .en: return "Remove \(name) from admins?"
        }
    }

    /// "den" / "dny" / "dní" after a number (Android: `L10nLogic.slowrideDays`).
    static func slowrideDays(_ count: Int) -> String {
        switch lang {
        case .cs:
            if count == 1 { return "den" }
            if (2...4).contains(count) { return "dny" }
            return "dní"
        case .en:
            return count == 1 ? "day" : "days"
        }
    }
}

extension Show {
    /// The description in the app's language (English falls back to Czech).
    var localizedSummary: String? {
        L10n.isEnglish ? (summaryEn ?? summary) : summary
    }

    /// `name` with its Czech " s <host>" ("with") in English, e.g. "Beat
    /// Brunch with Jaro Cossiga". Shows with a `title` are exactly the ones
    /// whose `name` carries that suffix; the titles themselves stay as the
    /// station names them.
    var localizedName: String {
        guard L10n.isEnglish, title != nil, let range = name.range(of: " s ") else { return name }
        return name.replacingCharacters(in: range, with: " with ")
    }
}

// Profil M15 and Statistiky S1 (Figma "Explorace 1.3 — Profil a Statistiky").
extension L10n {
    static var memberKicker: String {
        switch lang {
        case .cs: return "SLOWRIDER"
        case .en: return "SLOWRIDER"
        }
    }

    static func statsWeekTotal(_ duration: String) -> String {
        switch lang {
        case .cs: return "Posledních 7 dní \(duration)"
        case .en: return "Last 7 days \(duration)"
        }
    }

    static var statsLiveBadge: String {
        switch lang {
        case .cs: return "POSLOUCHÁŠ"
        case .en: return "LISTENING"
        }
    }

    static var statsStripTotal: String {
        switch lang {
        case .cs: return "celkem"
        case .en: return "in total"
        }
    }

    static var statsStripRank: String {
        switch lang {
        case .cs: return "v žebříčku"
        case .en: return "on the leaderboard"
        }
    }

    static var statsStripDays: String {
        switch lang {
        case .cs: return "s rádiem"
        case .en: return "with the radio"
        }
    }

    static func statsTierTop(_ share: String) -> String {
        switch lang {
        case .cs: return "TOP \(share)"
        case .en: return "TOP \(share)"
        }
    }

    static var statsTierLoyal: String {
        switch lang {
        case .cs: return "Patříš mezi nejvěrnější posluchače appky."
        case .en: return "You're among the app's most loyal listeners."
        }
    }

    static var statsFirstPlace: String {
        switch lang {
        case .cs: return "Jsi na prvním místě. Díky, že jsi s námi tolik."
        case .en: return "You're number one. Thanks for spending so much time with us."
        }
    }

    // MARK: Leaderboard by period (Statistiky 1.4)

    static var statsLeaderboardWeekScope: String {
        switch lang {
        case .cs: return "Tvoje místo v žebříčku tento týden"
        case .en: return "Your place on this week's leaderboard"
        }
    }

    static var statsPeriodWeek: String {
        switch lang {
        case .cs: return "Týden"
        case .en: return "Week"
        }
    }

    static var statsPeriodMonth: String {
        switch lang {
        case .cs: return "Měsíc"
        case .en: return "Month"
        }
    }

    static var statsPeriodAll: String {
        switch lang {
        case .cs: return "Celkem"
        case .en: return "All time"
        }
    }

    static var statsPeriodWeekLabel: String {
        switch lang {
        case .cs: return "tento týden"
        case .en: return "this week"
        }
    }

    static var statsPeriodMonthLabel: String {
        switch lang {
        case .cs: return "tento měsíc"
        case .en: return "this month"
        }
    }

    static var statsPeriodAllLabel: String {
        switch lang {
        case .cs: return "od začátku"
        case .en: return "since the start"
        }
    }

    static var statsStripStreak: String {
        switch lang {
        case .cs: return "v řadě"
        case .en: return "in a row"
        }
    }

    static var statsTierLoyalWeek: String {
        switch lang {
        case .cs: return "Tento týden patříš mezi nejvěrnější posluchače."
        case .en: return "This week you're among the most loyal listeners."
        }
    }

    static var statsTierLoyalMonth: String {
        switch lang {
        case .cs: return "Tento měsíc patříš mezi nejvěrnější posluchače."
        case .en: return "This month you're among the most loyal listeners."
        }
    }

    static var statsPeriodFooterWeek: String {
        switch lang {
        case .cs: return "Každé pondělí začíná nový týden a všichni od nuly."
        case .en: return "Every Monday a new week starts and everyone begins from zero."
        }
    }

    static var statsPeriodFooterMonth: String {
        switch lang {
        case .cs: return "Měsíční žebříček se počítá od prvního dne v měsíci."
        case .en: return "The monthly leaderboard counts from the first day of the month."
        }
    }

    static var statsPeriodFooterAll: String {
        switch lang {
        case .cs: return "Tady rozhoduje vytrvalost. Pro čerstvý start máš Týden a Měsíc."
        case .en: return "Here it's all about staying power. For a fresh start, there's Week and Month."
        }
    }

    static var statsNeighboursWeek: String {
        switch lang {
        case .cs: return "Tvoji sousedé tento týden"
        case .en: return "Your neighbours this week"
        }
    }

    static var statsNeighboursMonth: String {
        switch lang {
        case .cs: return "Tvoji sousedé tento měsíc"
        case .en: return "Your neighbours this month"
        }
    }

    static var statsPersonalWeek: String {
        switch lang {
        case .cs: return "s rádiem tento týden"
        case .en: return "with the radio this week"
        }
    }

    static var statsPersonalMonth: String {
        switch lang {
        case .cs: return "s rádiem tento měsíc"
        case .en: return "with the radio this month"
        }
    }

    static var statsPersonalAll: String {
        switch lang {
        case .cs: return "s rádiem od začátku"
        case .en: return "with the radio since the start"
        }
    }

    static var statsPersonalTitle: String {
        switch lang {
        case .cs: return "Tvůj čas s rádiem"
        case .en: return "Your time with the radio"
        }
    }

    static var statsSameAsLastWeek: String {
        switch lang {
        case .cs: return "Stejně jako minulý týden"
        case .en: return "Same as last week"
        }
    }

    static var statsSameAsLastMonth: String {
        switch lang {
        case .cs: return "Stejně jako minulý měsíc"
        case .en: return "Same as last month"
        }
    }

    static var statsLastWeekTitle: String {
        switch lang {
        case .cs: return "Minulý týden"
        case .en: return "Last week"
        }
    }

    static var statsLastWeekGreat: String {
        switch lang {
        case .cs: return "Skvělý týden! Nový právě začal — všichni zase od nuly."
        case .en: return "Great week! A new one has just started — everyone from zero again."
        }
    }

    static var statsLastWeekNew: String {
        switch lang {
        case .cs: return "Nový týden právě začal."
        case .en: return "A new week has just started."
        }
    }

    static func statsMoreThanLastWeek(_ duration: String) -> String {
        switch lang {
        case .cs: return "↑ o \(duration) víc než minulý týden"
        case .en: return "↑ \(duration) more than last week"
        }
    }

    static func statsLessThanLastWeek(_ duration: String) -> String {
        switch lang {
        case .cs: return "o \(duration) méně než minulý týden"
        case .en: return "\(duration) less than last week"
        }
    }

    static func statsMoreThanLastMonth(_ duration: String) -> String {
        switch lang {
        case .cs: return "↑ o \(duration) víc než minulý měsíc"
        case .en: return "↑ \(duration) more than last month"
        }
    }

    static func statsLessThanLastMonth(_ duration: String) -> String {
        switch lang {
        case .cs: return "o \(duration) méně než minulý měsíc"
        case .en: return "\(duration) less than last month"
        }
    }

    static func statsToRankWeek(_ minutes: Int) -> String {
        switch lang {
        case .cs: return "Ještě \(minutes) min a jsi v týdenním žebříčku"
        case .en: return "\(minutes) more min and you're on this week's leaderboard"
        }
    }

    static func statsToRankMonth(_ minutes: Int) -> String {
        switch lang {
        case .cs: return "Ještě \(minutes) min a jsi v měsíčním žebříčku"
        case .en: return "\(minutes) more min and you're on this month's leaderboard"
        }
    }

    static func statsToRankProgress(_ minutes: Int) -> String {
        switch lang {
        case .cs: return "\(minutes) z 10 minut"
        case .en: return "\(minutes) of 10 minutes"
        }
    }

    static func statsLastWeekPlace(_ rank: Int) -> String {
        switch lang {
        case .cs: return "#\(rank) v týdenním žebříčku"
        case .en: return "#\(rank) on the weekly leaderboard"
        }
    }

    static func statsWithRadio(_ duration: String) -> String {
        switch lang {
        case .cs: return "\(duration) s rádiem"
        case .en: return "\(duration) with the radio"
        }
    }

    static var statsNeighbours: String {
        switch lang {
        case .cs: return "Tvoji sousedé v žebříčku"
        case .en: return "Your neighbours on the leaderboard"
        }
    }

    static var statsYou: String {
        switch lang {
        case .cs: return "Ty"
        case .en: return "You"
        }
    }

    static var statsLeaderboardAnonymous: String {
        switch lang {
        case .cs: return "Žebříček je anonymní: nikdo nevidí, kdo jsi, jen čísla."
        case .en: return "The leaderboard is anonymous: nobody sees who you are, only numbers."
        }
    }

}

// Profil P1 (Figma "Explorace — Profil v2").
extension L10n {
    static var memberListenedShort: String {
        switch lang {
        case .cs: return "poslechu"
        case .en: return "listened"
        }
    }

    static func memberMessages(_ count: Int) -> String {
        switch lang {
        case .cs:
            if count == 1 { return "zpráva" }
            if (2...4).contains(count) { return "zprávy" }
            return "zpráv"
        case .en: return count == 1 ? "message" : "messages"
        }
    }

    static func memberVoiceMessages(_ count: Int) -> String {
        switch lang {
        case .cs:
            if count == 1 { return "vzkaz" }
            if (2...4).contains(count) { return "vzkazy" }
            return "vzkazů"
        case .en: return count == 1 ? "voice message" : "voice messages"
        }
    }

    static var profileEditNickname: String {
        switch lang {
        case .cs: return "Upravit přezdívku"
        case .en: return "Edit nickname"
        }
    }

    static var profileMyStats: String {
        switch lang {
        case .cs: return "Moje statistiky"
        case .en: return "My stats"
        }
    }

    static var profileFavouriteShows: String {
        switch lang {
        case .cs: return "Tvoje oblíbené pořady"
        case .en: return "Your favourite shows"
        }
    }
}

// MARK: - Soutěže (1.3, Figma page "Soutěže")

extension L10n {
    static var contestBadge: String {
        switch lang {
        case .cs: return "SOUTĚŽ"
        case .en: return "CONTEST"
        }
    }

    static var contestJoin: String {
        switch lang {
        case .cs: return "Zapojit se"
        case .en: return "Enter"
        }
    }

    static func contestUntil(_ date: String) -> String {
        switch lang {
        case .cs: return "Do \(date)"
        case .en: return "Until \(date)"
        }
    }

    static var contestCloseLabel: String {
        switch lang {
        case .cs: return "Zavřít soutěž"
        case .en: return "Close the contest"
        }
    }

    static var contestDismissTitle: String {
        switch lang {
        case .cs: return "Zavřít soutěž?"
        case .en: return "Close the contest?"
        }
    }

    static func contestDismissBody(_ title: String) -> String {
        switch lang {
        case .cs: return "Nabídka zmizí a do soutěže „\(title)“ se už nebudeš moct zapojit. Vrátit to nepůjde."
        case .en: return "The card goes away and you won't be able to enter “\(title)”. This can't be undone."
        }
    }

    static var contestDismissConfirm: String {
        switch lang {
        case .cs: return "Zavřít a nesoutěžit"
        case .en: return "Close and skip it"
        }
    }

    static var contestKeep: String {
        switch lang {
        case .cs: return "Nechat soutěž"
        case .en: return "Keep the contest"
        }
    }

    static var contestFactUntil: String {
        switch lang {
        case .cs: return "Do"
        case .en: return "Until"
        }
    }

    static var contestFactPrize: String {
        switch lang {
        case .cs: return "Výhra"
        case .en: return "Prize"
        }
    }

    static var contestRules: String {
        switch lang {
        case .cs: return "Pravidla soutěže"
        case .en: return "Contest rules"
        }
    }

    static var contestQuestion: String {
        switch lang {
        case .cs: return "OTÁZKA"
        case .en: return "QUESTION"
        }
    }

    static var contestGateTitle: String {
        switch lang {
        case .cs: return "Soutěžit můžou jen Slowriders"
        case .en: return "Only Slowriders can enter"
        }
    }

    static var contestGateBody: String {
        switch lang {
        case .cs: return "Přihlas se nebo si založ účet, zabere to pár vteřin. Účet ti pohlídá i statistiky poslechu a přezdívku v chatu."
        case .en: return "Sign in or create an account, it takes a few seconds. Your account also keeps your listening stats and your chat nickname."
        }
    }

    static var contestGateButton: String {
        switch lang {
        case .cs: return "Přihlásit se a soutěžit"
        case .en: return "Sign in and enter"
        }
    }

    static var contestAnswerLabel: String {
        switch lang {
        case .cs: return "Tvoje odpověď"
        case .en: return "Your answer"
        }
    }

    static var contestAnswerPlaceholder: String {
        switch lang {
        case .cs: return "Napiš odpověď"
        case .en: return "Type your answer"
        }
    }

    static var contestPhoneLabel: String {
        switch lang {
        case .cs: return "Telefon"
        case .en: return "Phone"
        }
    }

    static var contestPhoneHint: String {
        switch lang {
        case .cs: return "Zavoláme jen výherci. Po losování číslo smažeme."
        case .en: return "We only call the winner and delete the number after the draw."
        }
    }

    static var contestConsent: String {
        switch lang {
        case .cs: return "Odesláním souhlasíš s pravidly soutěže. Telefon použijeme jen pro kontaktování výherce. Soutěž pořádá Slow Down Radio s.r.o., Apple ani Google ji nesponzorují."
        case .en: return "By sending you agree to the contest rules. We only use your phone number to contact the winner. The contest is run by Slow Down Radio s.r.o. and is not sponsored by Apple or Google."
        }
    }

    static var contestSubmit: String {
        switch lang {
        case .cs: return "Odeslat odpověď"
        case .en: return "Send answer"
        }
    }

    static var contestSending: String {
        switch lang {
        case .cs: return "Odesílám…"
        case .en: return "Sending…"
        }
    }

    static var contestErrorPickOption: String {
        switch lang {
        case .cs: return "Vyber jednu z odpovědí."
        case .en: return "Pick one of the answers."
        }
    }

    static var contestErrorAnswer: String {
        switch lang {
        case .cs: return "Napiš odpověď."
        case .en: return "Write an answer."
        }
    }

    static var contestErrorPhone: String {
        switch lang {
        case .cs: return "Zadej celé číslo, třeba +420 777 123 456."
        case .en: return "Enter the full number, e.g. +420 777 123 456."
        }
    }

    static var contestSendFailedTitle: String {
        switch lang {
        case .cs: return "Odpověď se nepodařilo odeslat"
        case .en: return "Your answer wasn't sent"
        }
    }

    static var contestSendFailedBody: String {
        switch lang {
        case .cs: return "Zkontroluj připojení a zkus to znovu. Vyplněné údaje ti necháme."
        case .en: return "Check your connection and try again. We'll keep what you filled in."
        }
    }

    static var contestRetry: String {
        switch lang {
        case .cs: return "Zkusit znovu"
        case .en: return "Try again"
        }
    }

    static var contestSentTitle: String {
        switch lang {
        case .cs: return "Jsi ve hře!"
        case .en: return "You're in!"
        }
    }

    static func contestSentBody(_ date: String) -> String {
        switch lang {
        case .cs: return "Odpověď dorazila. Losujeme po skončení soutěže (\(date)). Když vyhraješ, ozveme se ti."
        case .en: return "Your answer is in. We draw after the contest ends (\(date)). If you win, we'll get in touch."
        }
    }

    static var contestEnteredTitle: String {
        switch lang {
        case .cs: return "Už jsi v soutěži"
        case .en: return "You've already entered"
        }
    }

    static var contestEnteredBody: String {
        switch lang {
        case .cs: return "Do téhle soutěže máš odpověď odeslanou. Změnit ji už nejde, držíme palce."
        case .en: return "You've sent your answer to this contest. It can't be changed now. Fingers crossed."
        }
    }

    static var contestSummaryAnswer: String {
        switch lang {
        case .cs: return "Tvoje odpověď"
        case .en: return "Your answer"
        }
    }

    static var contestSummaryPhone: String {
        switch lang {
        case .cs: return "Telefon"
        case .en: return "Phone"
        }
    }

    static var contestSummarySent: String {
        switch lang {
        case .cs: return "Odesláno"
        case .en: return "Sent"
        }
    }

    static var contestSummaryDraw: String {
        switch lang {
        case .cs: return "Losování"
        case .en: return "Draw"
        }
    }

    static func contestDrawAfter(_ date: String) -> String {
        switch lang {
        case .cs: return "po \(date)"
        case .en: return "after \(date)"
        }
    }

    static var contestBackToRadio: String {
        switch lang {
        case .cs: return "Zpět do rádia"
        case .en: return "Back to the radio"
        }
    }

    static var contestEndedTitle: String {
        switch lang {
        case .cs: return "Soutěž už skončila"
        case .en: return "This contest has ended"
        }
    }

    static var contestEndedBody: String {
        switch lang {
        case .cs: return "Výherce oznámíme ve vysílání. Další soutěž se objeví na úvodní obrazovce."
        case .en: return "We'll announce the winners on air. The next contest will show up on the home screen."
        }
    }

    static var adminContests: String {
        switch lang {
        case .cs: return "Soutěže"
        case .en: return "Contests"
        }
    }

    static var adminContestsRunning: String {
        switch lang {
        case .cs: return "Běží"
        case .en: return "Running"
        }
    }

    static var adminContestsBody: String {
        switch lang {
        case .cs: return "Naráz běží jen jedna soutěž. Vidí ji všichni na úvodní obrazovce, soutěžit můžou jen přihlášení."
        case .en: return "Only one contest runs at a time. Everyone sees it on the home screen; only signed-in listeners can enter."
        }
    }

    static var adminContestRunningBadge: String {
        switch lang {
        case .cs: return "BĚŽÍ"
        case .en: return "RUNNING"
        }
    }

    static func adminContestRunningInfo(_ start: String, _ end: String) -> String {
        switch lang {
        case .cs: return "Spuštěno \(start) · končí \(end)"
        case .en: return "Started \(start) · ends \(end)"
        }
    }

    static var adminContestEntries: String {
        switch lang {
        case .cs: return "odpovědí"
        case .en: return "answers"
        }
    }

    static var adminContestCorrect: String {
        switch lang {
        case .cs: return "správně"
        case .en: return "correct"
        }
    }

    static var adminContestDismissed: String {
        switch lang {
        case .cs: return "zavřelo"
        case .en: return "closed it"
        }
    }

    static var adminContestWinnersCount: String {
        switch lang {
        case .cs: return "výherci"
        case .en: return "winners"
        }
    }

    static var adminContestAnswersRow: String {
        switch lang {
        case .cs: return "Odpovědi a losování"
        case .en: return "Answers and draw"
        }
    }

    static var adminContestEnd: String {
        switch lang {
        case .cs: return "Ukončit soutěž"
        case .en: return "End the contest"
        }
    }

    static var adminContestEndTitle: String {
        switch lang {
        case .cs: return "Ukončit soutěž předčasně?"
        case .en: return "End the contest early?"
        }
    }

    static var adminContestEndBody: String {
        switch lang {
        case .cs: return "Nabídka z úvodní obrazovky hned zmizí a další odpovědi už nepřijmeme. Odeslané odpovědi zůstanou a půjde z nich losovat."
        case .en: return "The card leaves the home screen at once and no more answers are taken. The answers sent so far stay and can be drawn."
        }
    }

    static var adminContestKeepRunning: String {
        switch lang {
        case .cs: return "Nechat běžet"
        case .en: return "Keep it running"
        }
    }

    static var adminContestNoneTitle: String {
        switch lang {
        case .cs: return "Teď neběží žádná soutěž"
        case .en: return "No contest is running"
        }
    }

    static var adminContestNoneBody: String {
        switch lang {
        case .cs: return "Nabídka na úvodní obrazovce je schovaná."
        case .en: return "The home screen card is hidden."
        }
    }

    static var adminContestNew: String {
        switch lang {
        case .cs: return "Nová soutěž"
        case .en: return "New contest"
        }
    }

    static var adminContestPrevious: String {
        switch lang {
        case .cs: return "Předchozí"
        case .en: return "Earlier"
        }
    }

    static func adminContestEndedRow(_ date: String, count: Int) -> String {
        switch lang {
        case .cs: return "Skončila \(date) · odpovědi: \(count)"
        case .en: return "Ended \(date) · answers: \(count)"
        }
    }

    static func adminContestEndedEarlyRow(_ date: String, count: Int) -> String {
        switch lang {
        case .cs: return "Ukončena předčasně \(date) · odpovědi: \(count)"
        case .en: return "Ended early \(date) · answers: \(count)"
        }
    }

    static var adminContestAwaitingDraw: String {
        switch lang {
        case .cs: return "Čeká na losování"
        case .en: return "Waiting for the draw"
        }
    }

    static var adminContestDrawn: String {
        switch lang {
        case .cs: return "Vylosováno"
        case .en: return "Drawn"
        }
    }

    static var adminContestFieldTitle: String {
        switch lang {
        case .cs: return "Název (ukáže se v nabídce)"
        case .en: return "Title (shown on the card)"
        }
    }

    static var adminContestFieldTitleHint: String {
        switch lang {
        case .cs: return "Nejvýš 60 znaků."
        case .en: return "60 characters at most."
        }
    }

    static var adminContestFieldBody: String {
        switch lang {
        case .cs: return "Text soutěže"
        case .en: return "Contest text"
        }
    }

    static var adminContestFieldBodyHint: String {
        switch lang {
        case .cs: return "Celý text v detailu soutěže."
        case .en: return "The full text in the contest's detail."
        }
    }

    static var adminContestFieldQuestion: String {
        switch lang {
        case .cs: return "Otázka"
        case .en: return "Question"
        }
    }

    static var adminContestAnswerType: String {
        switch lang {
        case .cs: return "Typ odpovědi"
        case .en: return "Answer type"
        }
    }

    static var adminContestTypeChoice: String {
        switch lang {
        case .cs: return "Výběr A/B/C"
        case .en: return "Choice A/B/C"
        }
    }

    static var adminContestTypeText: String {
        switch lang {
        case .cs: return "Volná odpověď"
        case .en: return "Free answer"
        }
    }

    static var adminContestOptions: String {
        switch lang {
        case .cs: return "Možnosti a správná odpověď"
        case .en: return "Options and the right answer"
        }
    }

    static func adminContestOptionPlaceholder(_ letter: String) -> String {
        switch lang {
        case .cs: return "Možnost \(letter)"
        case .en: return "Option \(letter)"
        }
    }

    static var adminContestOptionsHint: String {
        switch lang {
        case .cs: return "Kolečkem označ správnou odpověď. Losuje se jen ze správných."
        case .en: return "Mark the right answer with the circle. Winners are drawn from right answers only."
        }
    }

    static var adminContestTextHint: String {
        switch lang {
        case .cs: return "U volné odpovědi se losuje ze všech odpovědí."
        case .en: return "With a free answer, winners are drawn from all answers."
        }
    }

    static var adminContestFieldPrize: String {
        switch lang {
        case .cs: return "Výhra"
        case .en: return "Prize"
        }
    }

    static var adminContestFieldPrizeHint: String {
        switch lang {
        case .cs: return "Krátce, ukáže se jako štítek."
        case .en: return "Short, it shows as a tag."
        }
    }

    static var adminContestFieldWinners: String {
        switch lang {
        case .cs: return "Počet výherců"
        case .en: return "Winners"
        }
    }

    static var adminContestFieldEnd: String {
        switch lang {
        case .cs: return "Konec soutěže"
        case .en: return "Contest ends"
        }
    }

    static var adminContestFieldEndHint: String {
        switch lang {
        case .cs: return "V tu chvíli nabídka sama zmizí a odpovědi se uzavřou."
        case .en: return "At that moment the card goes away and answers close."
        }
    }

    static var adminContestFieldRules: String {
        switch lang {
        case .cs: return "Odkaz na pravidla soutěže"
        case .en: return "Link to the contest rules"
        }
    }

    static var adminContestFieldRulesHint: String {
        switch lang {
        case .cs: return "Povinné. Otevře se z detailu soutěže."
        case .en: return "Required. It opens from the contest's detail."
        }
    }

    static var adminContestReview: String {
        switch lang {
        case .cs: return "Zkontrolovat a spustit"
        case .en: return "Review and start"
        }
    }

    static var adminContestErrorRequired: String {
        switch lang {
        case .cs: return "Vyplň tohle pole."
        case .en: return "Fill in this field."
        }
    }

    static var adminContestErrorEnd: String {
        switch lang {
        case .cs: return "Konec musí být aspoň za 10 minut."
        case .en: return "The end must be at least 10 minutes away."
        }
    }

    static var adminContestErrorOptions: String {
        switch lang {
        case .cs: return "Vyplň všechny tři možnosti a označ správnou."
        case .en: return "Fill in all three options and mark the right one."
        }
    }

    static var adminContestErrorRules: String {
        switch lang {
        case .cs: return "Zadej odkaz, třeba slowdownradijo.cz/pravidla-soutezi."
        case .en: return "Enter a link, e.g. slowdownradijo.cz/pravidla-soutezi."
        }
    }

    static var adminContestLaunchTitle: String {
        switch lang {
        case .cs: return "Spustit soutěž?"
        case .en: return "Start the contest?"
        }
    }

    static var adminContestLaunchPreview: String {
        switch lang {
        case .cs: return "Takhle ji uvidí posluchači na úvodní obrazovce:"
        case .en: return "This is how listeners will see it on the home screen:"
        }
    }

    static var adminContestLaunchBody: String {
        switch lang {
        case .cs: return "Nabídka se ukáže hned všem. Po spuštění soutěž upravit nejde, jen ukončit."
        case .en: return "The card shows to everyone at once. After the start the contest can't be edited, only ended."
        }
    }

    static var adminContestLaunch: String {
        switch lang {
        case .cs: return "Spustit soutěž"
        case .en: return "Start the contest"
        }
    }

    static var adminContestEdit: String {
        switch lang {
        case .cs: return "Ještě upravit"
        case .en: return "Keep editing"
        }
    }

    static var adminContestRunningError: String {
        switch lang {
        case .cs: return "Mezitím už běží jiná soutěž."
        case .en: return "Another contest started in the meantime."
        }
    }

    static func adminContestEndedOn(_ date: String) -> String {
        switch lang {
        case .cs: return "SKONČILA \(date)"
        case .en: return "ENDED \(date)"
        }
    }

    static var adminContestDistribution: String {
        switch lang {
        case .cs: return "Rozložení odpovědí"
        case .en: return "How the answers split"
        }
    }

    static var adminContestCorrectMark: String {
        switch lang {
        case .cs: return "správná"
        case .en: return "right"
        }
    }

    static var adminContestAnswers: String {
        switch lang {
        case .cs: return "Odpovědi"
        case .en: return "Answers"
        }
    }

    static var adminContestNoAnswers: String {
        switch lang {
        case .cs: return "Zatím žádné odpovědi."
        case .en: return "No answers yet."
        }
    }

    static var adminContestDrawButton: String {
        switch lang {
        case .cs: return "Vylosovat výherce"
        case .en: return "Draw the winners"
        }
    }

    static var adminContestDrawAgain: String {
        switch lang {
        case .cs: return "Vylosovat náhradníka"
        case .en: return "Draw a replacement"
        }
    }

    static var adminContestExport: String {
        switch lang {
        case .cs: return "Exportovat CSV"
        case .en: return "Export CSV"
        }
    }

    static var adminContestWinners: String {
        switch lang {
        case .cs: return "Výherci"
        case .en: return "Winners"
        }
    }

    static var adminContestWinnersBody: String {
        switch lang {
        case .cs: return "Ozvi se jim telefonem nebo zprávou a domluv předání výhry. Telefony se smažou 30 dní po losování."
        case .en: return "Get in touch by phone or message and arrange the prize. Phone numbers are deleted 30 days after the draw."
        }
    }

    static var adminContestPhoneDeleted: String {
        switch lang {
        case .cs: return "Telefon už je smazaný"
        case .en: return "Phone number deleted"
        }
    }

    static var adminContestCopyPhone: String {
        switch lang {
        case .cs: return "Kopírovat číslo"
        case .en: return "Copy number"
        }
    }

    static var adminContestCall: String {
        switch lang {
        case .cs: return "Zavolat"
        case .en: return "Call"
        }
    }

    static var adminContestSMS: String {
        switch lang {
        case .cs: return "Napsat SMS"
        case .en: return "Send a text"
        }
    }

    static var adminContestPhoneCopied: String {
        switch lang {
        case .cs: return "Číslo je zkopírované"
        case .en: return "Number copied"
        }
    }

    static var adminContestNoEligible: String {
        switch lang {
        case .cs: return "Není z koho losovat."
        case .en: return "There's no one left to draw."
        }
    }

    static var adminContestStillRunning: String {
        switch lang {
        case .cs: return "Losovat jde až po skončení soutěže."
        case .en: return "You can draw once the contest has ended."
        }
    }

    static var adminContestStarted: String {
        switch lang {
        case .cs: return "Soutěž běží"
        case .en: return "The contest is running"
        }
    }

    static var adminContestEndedToast: String {
        switch lang {
        case .cs: return "Soutěž je ukončená"
        case .en: return "The contest has ended"
        }
    }
    // MARK: - Chat reactions (1.5)

    /// VoiceOver action on a message.
    static var chatReact: String {
        switch lang {
        case .cs: return "Reagovat"
        case .en: return "React"
        }
    }

    static var chatReactionsTitle: String {
        switch lang {
        case .cs: return "Reakce"
        case .en: return "Reactions"
        }
    }

    /// "+" after the reactions in a message's menu (1.8).
    static var chatReactionsMore: String {
        switch lang {
        case .cs: return "Další reakce"
        case .en: return "More reactions"
        }
    }

    static var chatReactionsMoreOpen: String {
        switch lang {
        case .cs: return "rozbaleno"
        case .en: return "expanded"
        }
    }

    static var chatReactionsFailed: String {
        switch lang {
        case .cs: return "Reakce se nepodařilo načíst"
        case .en: return "Couldn't load the reactions"
        }
    }

    /// A chip under a message, read out.
    static func chatReactionCount(_ emoji: String, _ count: Int) -> String {
        switch lang {
        case .cs: return "\(emoji) \(count)"
        case .en: return "\(emoji) \(count)"
        }
    }

    static var chatReactionMine: String {
        switch lang {
        case .cs: return "tvoje reakce"
        case .en: return "your reaction"
        }
    }

    // MARK: - Vzkaz e-mail (1.8)

    static var messageEmailHint: String {
        switch lang {
        case .cs: return "Když nám necháš e-mail, můžeme ti na vzkaz odpovědět. Na nic jiného ho nepoužijeme."
        case .en: return "Leave your email and we can reply to your message. We won't use it for anything else."
        }
    }

    static func messageEmailAccount(_ email: String) -> String {
        switch lang {
        case .cs: return "Kdybychom ti chtěli na vzkaz odpovědět, ozveme se na \(email), e-mail tvého účtu."
        case .en: return "If we want to reply to your message, we'll write to \(email), your account's email."
        }
    }

    // MARK: - Feedback e-mail (1.5)

    static var settingsFeedbackEmailLabel: String {
        switch lang {
        case .cs: return "E-mail (nepovinné)"
        case .en: return "Email (optional)"
        }
    }

    static var settingsFeedbackEmailPlaceholder: String {
        switch lang {
        case .cs: return "tvuj@email.cz"
        case .en: return "you@example.com"
        }
    }

    static var settingsFeedbackEmailHint: String {
        switch lang {
        case .cs: return "Když nám necháš e-mail, můžeme se ti ozvat a doptat se na podrobnosti. Na nic jiného ho nepoužijeme."
        case .en: return "Leave your email and we can get back to you with questions about the details. We won't use it for anything else."
        }
    }

    static func settingsFeedbackEmailAccount(_ email: String) -> String {
        switch lang {
        case .cs: return "Kdybychom se chtěli na něco doptat, ozveme se ti na \(email), e-mail tvého účtu."
        case .en: return "If we have questions, we'll get back to you at \(email), your account's email."
        }
    }

    static var settingsFeedbackEmailInvalid: String {
        switch lang {
        case .cs: return "Tohle nevypadá jako e-mail"
        case .en: return "That doesn't look like an email address"
        }
    }

    // MARK: - How to listen (1.5)

    static var hubListenRow: String {
        switch lang {
        case .cs: return "Jak nás pustit"
        case .en: return "How to listen"
        }
    }

    static var hubListenRowSubtitle: String {
        switch lang {
        case .cs: return "DAB+, v autě, doma i v dalších aplikacích"
        case .en: return "DAB+, in the car, at home and in other apps"
        }
    }

    static var listenTitle: String {
        switch lang {
        case .cs: return "Jak nás pustit"
        case .en: return "How to listen"
        }
    }

    static var listenIntro: String {
        switch lang {
        case .cs: return "Slow Down Rádijo hraje tady v appce, ale zdaleka nejen tady. Tohle jsou všechna místa, kde nás najdeš."
        case .en: return "Slow Down Rádijo plays right here in the app, but not only here. These are all the places you can find us."
        }
    }

    static var listenDabTitle: String {
        switch lang {
        case .cs: return "Rádio s DAB+"
        case .en: return "DAB+ radio"
        }
    }

    static var listenDabText: String {
        switch lang {
        case .cs: return "Vysíláme digitálně v DAB+ ze čtrnácti vysílačů, což je zhruba 70 % obyvatel Česka. Naladíš nás na každém rádiu s označením DAB+ i v autorádiu, které DAB+ umí. Některé značky aut ho mají ve výbavě zhruba od roku 2015, skoro všechna auta prodaná od roku 2021 ho mají automaticky."
        case .en: return "We broadcast digitally on DAB+ from fourteen transmitters, reaching about 70 % of people in Czechia. Tune in on any radio marked DAB+ and on any car radio that supports it. Some car makers have fitted DAB+ since around 2015, and nearly every car sold since 2021 has it."
        }
    }

    static var listenMapCaption: String {
        switch lang {
        case .cs: return "Pokrytí DAB+. Klepni na vysílač."
        case .en: return "DAB+ coverage. Tap a transmitter."
        }
    }

    static var listenMapGood: String {
        switch lang {
        case .cs: return "Dobrý příjem"
        case .en: return "Good reception"
        }
    }

    static var listenMapWeak: String {
        switch lang {
        case .cs: return "Slabší příjem"
        case .en: return "Weaker reception"
        }
    }

    static var listenMapA11y: String {
        switch lang {
        case .cs: return "Mapa pokrytí DAB+ v Česku"
        case .en: return "Map of DAB+ coverage in Czechia"
        }
    }

    /// The second transmitter at České Budějovice, next to Kleť.
    static var listenSiteTown: String {
        switch lang {
        case .cs: return "město"
        case .en: return "town"
        }
    }

    /// The second transmitter at Trutnov: the cable car station on Černá hora.
    static var listenSiteCableCar: String {
        switch lang {
        case .cs: return "lanovka"
        case .en: return "cable car"
        }
    }

    static func listenTransmitterA11y(_ name: String) -> String {
        switch lang {
        case .cs: return "Vysílač \(name)"
        case .en: return "Transmitter \(name)"
        }
    }

    static var listenCarTitle: String {
        switch lang {
        case .cs: return "V autě"
        case .en: return "In the car"
        }
    }

    static var listenCarText: String {
        switch lang {
        case .cs: return "Když auto DAB+ nemá, propoj telefon přes Bluetooth nebo kabel a pusť nás tady v appce. V CarPlay nás najdeš rovnou mezi aplikacemi."
        case .en: return "If your car doesn't have DAB+, connect your phone over Bluetooth or a cable and play us here in the app. In CarPlay you'll find us right among your apps."
        }
    }

    static var listenHomeTitle: String {
        switch lang {
        case .cs: return "Doma a na dalších zařízeních"
        case .en: return "At home and on other devices"
        }
    }

    static var listenHomeText: String {
        switch lang {
        case .cs: return "Na chytré televizi, reproduktoru nebo v počítači nás najdeš v TuneIn, Apple Music (stačí vyhledat Slow Down Radio, funguje to i bez předplatného) a na Play.cz. Na Sonosu přes TuneIn. Přehrávač na webu slowdownradijo.cz hraje na telefonu i se zamčenou obrazovkou."
        case .en: return "On a smart TV, a speaker or a computer you'll find us on TuneIn, Apple Music (just search for Slow Down Radio, no subscription needed) and Play.cz. On Sonos through TuneIn. The player on slowdownradijo.cz keeps playing on a phone with the screen locked."
        }
    }

    static var listenLinksTitle: String {
        switch lang {
        case .cs: return "Kde dál nás poslouchat"
        case .en: return "Where else to listen"
        }
    }

    static var listenLinkWeb: String {
        switch lang {
        case .cs: return "Web"
        case .en: return "Web"
        }
    }

    static var listenLinkApp: String {
        switch lang {
        case .cs: return "Aplikace"
        case .en: return "App"
        }
    }

    static var listenLinkStation: String {
        switch lang {
        case .cs: return "Stanice"
        case .en: return "Station"
        }
    }

    static var listenTransmittersTitle: String {
        switch lang {
        case .cs: return "Vysílače"
        case .en: return "Transmitters"
        }
    }
    // MARK: - Show detail and host profile (1.5)

    static var showWhenTitle: String {
        switch lang {
        case .cs: return "Kdy hraje"
        case .en: return "When it's on"
        }
    }

    static var showHostsTitle: String {
        switch lang {
        case .cs: return "Kdo ho dělá"
        case .en: return "Who's behind it"
        }
    }

    static var showOnAirNow: String {
        switch lang {
        case .cs: return "Právě hraje"
        case .en: return "On air now"
        }
    }

    /// "Příště dnes 20:00", "Příště St 7:00".
    static func showNextAiring(_ when: String) -> String {
        switch lang {
        case .cs: return "Příště \(when)"
        case .en: return "Next \(when)"
        }
    }

    static var showToday: String {
        switch lang {
        case .cs: return "dnes"
        case .en: return "today"
        }
    }

    static var showTomorrow: String {
        switch lang {
        case .cs: return "zítra"
        case .en: return "tomorrow"
        }
    }

    static var showEveryDay: String {
        switch lang {
        case .cs: return "Každý den, mezi ostatními pořady"
        case .en: return "Every day, between the other shows"
        }
    }

    static var showOpenHint: String {
        switch lang {
        case .cs: return "Otevře detail pořadu"
        case .en: return "Opens the show's details"
        }
    }

    static var hostShowsTitle: String {
        switch lang {
        case .cs: return "Pořady"
        case .en: return "Shows"
        }
    }

    static var hostLinksTitle: String {
        switch lang {
        case .cs: return "Na sítích"
        case .en: return "Online"
        }
    }

    static var hostOpenHint: String {
        switch lang {
        case .cs: return "Otevře profil moderátora"
        case .en: return "Opens the host's profile"
        }
    }

    // MARK: - Právě poslouchá (1.8, admins only)

    static var liveListenersTitle: String {
        switch lang {
        case .cs: return "Právě poslouchá"
        case .en: return "Listening now"
        }
    }

    static var liveListenersAdminsOnly: String {
        switch lang {
        case .cs: return "Vidí jen admini"
        case .en: return "Admins only"
        }
    }

    /// After the number: "9 lidí v appkách".
    static func liveListenersPeople(_ count: Int) -> String {
        switch lang {
        case .cs: return "\(czechPlural(count, "člověk", "lidé", "lidí")) v appkách"
        case .en: return count == 1 ? "person in the apps" : "people in the apps"
        }
    }

    static var liveListenersApple: String {
        switch lang {
        case .cs: return "iPhone a iPad"
        case .en: return "iPhone and iPad"
        }
    }

    /// The whole station from play.cz, and when it was counted.
    static func liveListenersStation(_ count: String, _ time: String) -> String {
        switch lang {
        case .cs: return "Celé rádio i s webem: \(count) · stav \(time)"
        case .en: return "The whole station with the web: \(count) · as of \(time)"
        }
    }

    static var liveListenersNote: String {
        switch lang {
        case .cs: return "Každá appka, ve které teď hraje rádio, i se statistikami vypnutými. Ze starších verzí než 1.8 jen lidé se zapnutými statistikami; z počtu zmizí až pár minut po vypnutí."
        case .en: return "Every app playing the radio now, stats on or off. From versions before 1.8 only people with stats on; they leave the count a few minutes after stopping."
        }
    }

    static var liveListenersOpenHint: String {
        switch lang {
        case .cs: return "Otevře Statistiky"
        case .en: return "Opens Statistics"
        }
    }

    // MARK: - Saved songs (1.8)

    static var savedSongsTitle: String {
        switch lang {
        case .cs: return "Uložené skladby"
        case .en: return "Saved songs"
        }
    }

    /// Profil, before the first saved song.
    static var savedSongsHint: String {
        switch lang {
        case .cs: return "Klepni na srdíčko u skladby a najdeš ji tady."
        case .en: return "Tap the heart next to a song and you’ll find it here."
        }
    }

    static var savedSongsEmptyTitle: String {
        switch lang {
        case .cs: return "Zatím tu nic není"
        case .en: return "Nothing here yet"
        }
    }

    static var savedSongsEmptyBody: String {
        switch lang {
        case .cs: return "Klepni na srdíčko u skladby, která právě hraje, nebo v tracklistu pořadu."
        case .en: return "Tap the heart next to the song playing now or in a show’s tracklist."
        }
    }

    /// The list without an account; `savedSongsSignIn` follows on its own line.
    static var savedSongsOnDevice: String {
        switch lang {
        case .cs: return "Skladby máš jen v tomhle zařízení. S účtem je budeš mít i na dalších."
        case .en: return "Your songs are only on this device. With an account you’ll have them on your others too."
        }
    }

    static var savedSongsSignIn: String {
        switch lang {
        case .cs: return "Přihlásit se"
        case .en: return "Sign in"
        }
    }

    static var songSave: String {
        switch lang {
        case .cs: return "Uložit skladbu"
        case .en: return "Save song"
        }
    }

    static var songUnsave: String {
        switch lang {
        case .cs: return "Odebrat z uložených"
        case .en: return "Remove from saved"
        }
    }

    static var songSavedToast: String {
        switch lang {
        case .cs: return "Uloženo"
        case .en: return "Saved"
        }
    }

    static var songSavedShow: String {
        switch lang {
        case .cs: return "Zobrazit"
        case .en: return "Show"
        }
    }

    static var songUnsavedToast: String {
        switch lang {
        case .cs: return "Odebráno z uložených"
        case .en: return "Removed from saved"
        }
    }

    static var songUnsavedUndo: String {
        switch lang {
        case .cs: return "Vrátit"
        case .en: return "Undo"
        }
    }

    /// Apple asks for the link with songs from ShazamKit; in the song's menu (long press).
    static var appleMusicOpenAction: String {
        switch lang {
        case .cs: return "Otevřít v Apple Music"
        case .en: return "Open in Apple Music"
        }
    }

    /// Where a saved song was heard: "Beat Brunch · 25. 12."
    static func savedSongHeard(show: String?, _ date: Date?) -> String {
        [show, date.map { stationDate($0, cs: "d. M.", en: "MMM d") }].compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: - Tracklist (1.8)

    /// Home page: the row that opens today's earlier shows.
    static var tracklistTodayTitle: String {
        switch lang {
        case .cs: return "Co dnes hrálo"
        case .en: return "Played today"
        }
    }

    static var tracklistStillToday: String {
        switch lang {
        case .cs: return "Dnes ještě uslyšíte"
        case .en: return "Still to come today"
        }
    }

    /// "Hráli Donald Byrd, Prodigy, Redman a další" under a show that was on; the names between are bold.
    static var tracklistArtistsLead: String {
        switch lang {
        case .cs: return "Hráli"
        case .en: return "We played"
        }
    }

    static var tracklistArtistsMore: String {
        switch lang {
        case .cs: return "a další"
        case .en: return "and more"
        }
    }

    static var tracklistOpenHint: String {
        switch lang {
        case .cs: return "Otevře tracklist"
        case .en: return "Opens the tracklist"
        }
    }

    static var showTabAbout: String {
        switch lang {
        case .cs: return "O pořadu"
        case .en: return "About"
        }
    }

    static var showTabTracklist: String {
        switch lang {
        case .cs: return "Tracklist"
        case .en: return "Tracklist"
        }
    }

    static var tracklistNow: String {
        switch lang {
        case .cs: return "Právě teď"
        case .en: return "Right now"
        }
    }

    static var tracklistPlaying: String {
        switch lang {
        case .cs: return "Právě hraje"
        case .en: return "Now playing"
        }
    }

    /// The calendar button beside the days.
    static var tracklistOtherDay: String {
        switch lang {
        case .cs: return "Vybrat jiný den"
        case .en: return "Choose another day"
        }
    }

    static var tracklistCalendarTitle: String {
        switch lang {
        case .cs: return "Vyber den"
        case .en: return "Choose a day"
        }
    }

    static var tracklistCalendarNote: String {
        switch lang {
        case .cs: return "Zvýrazněné dny mají tracklist."
        case .en: return "Highlighted days have a tracklist."
        }
    }

    /// The label of a show’s first airing in the week, and of a repeat.
    static var airingPremiere: String {
        switch lang {
        case .cs: return "Premiéra"
        case .en: return "Premiere"
        }
    }

    static var airingRerun: String {
        switch lang {
        case .cs: return "Repríza"
        case .en: return "Rerun"
        }
    }

    /// VoiceOver: whether a broadcast's songs are listed under it.
    static var tracklistBlockOpen: String {
        switch lang {
        case .cs: return "Rozbaleno"
        case .en: return "Expanded"
        }
    }

    static var tracklistBlockClosed: String {
        switch lang {
        case .cs: return "Sbaleno"
        case .en: return "Collapsed"
        }
    }

    /// Under an episode: "Reprízy: Pá 6:00, Ne 10:00".
    static func tracklistReruns(_ times: String) -> String {
        switch lang {
        case .cs: return "Reprízy: \(times)"
        case .en: return "Reruns: \(times)"
        }
    }

    /// After "Repríza": when the episode was first on. "ze čtvrtka 24. 12.",
    /// on the same day "z dnešních 13:00".
    static func airingRerunFrom(_ premiere: Date, now: Date = AppClock.now) -> String {
        let calendar = ScheduleStore.stationCalendar
        if calendar.isDate(premiere, inSameDayAs: now) {
            let time = TracklistTime.text(premiere)
            return lang == .cs ? "z dnešních \(time)" : "from \(time) today"
        }
        let days = ["z neděle", "z pondělí", "z úterý", "ze středy", "ze čtvrtka", "z pátku", "ze soboty"]
        let date = stationDate(premiere, cs: "d. M.", en: "EEEE, MMM d")
        return lang == .cs ? "\(days[calendar.component(.weekday, from: premiere) - 1]) \(date)" : "from \(date)"
    }

    /// "Pá 6:00", or only the time on the day of `day`.
    static func airingTime(_ date: Date, from day: Date) -> String {
        let calendar = ScheduleStore.stationCalendar
        let time = TracklistTime.text(date)
        return calendar.isDate(date, inSameDayAs: day) ? time : "\(shortDayName(weekday: calendar.component(.weekday, from: date))) \(time)"
    }

    static var tracklistNote: String {
        switch lang {
        case .cs: return "Skladby poznáváme automaticky ze zvuku. Některé mohou chybět."
        case .en: return "Songs are recognised automatically from the audio. Some may be missing."
        }
    }

    static var tracklistEmpty: String {
        switch lang {
        case .cs: return "Z tohohle vysílání zatím žádné skladby nemáme."
        case .en: return "No songs from this broadcast yet."
        }
    }

    static var tracklistFailed: String {
        switch lang {
        case .cs: return "Tracklist se nepodařilo načíst."
        case .en: return "The tracklist couldn't be loaded."
        }
    }

    /// "3 pořady", "5 pořadů".
    static func showsCount(_ count: Int) -> String {
        switch lang {
        case .cs: return "\(count) \(czechPlural(count, "pořad", "pořady", "pořadů"))"
        case .en: return count == 1 ? "1 show" : "\(count) shows"
        }
    }

    /// "34 skladeb".
    static func songsCount(_ count: Int) -> String {
        switch lang {
        case .cs: return "\(count) \(czechPlural(count, "skladba", "skladby", "skladeb"))"
        case .en: return count == 1 ? "1 song" : "\(count) songs"
        }
    }

    /// Under "Právě teď": "od 9:00 · zatím 8 skladeb".
    static func tracklistLiveSummary(since time: String, songs: Int) -> String {
        switch lang {
        case .cs: return "od \(time) · zatím \(songsCount(songs))"
        case .en: return "since \(time) · \(songsCount(songs)) so far"
        }
    }

    /// Nothing recognised for a while (at least ten minutes).
    static func tracklistGap(minutes: Int) -> String {
        switch lang {
        case .cs: return "\(minutes) minut bez rozpoznané skladby"
        case .en: return "\(minutes) minutes without a recognised song"
        }
    }

    /// "Dnes, pondělí 21. prosince", "Včera, …", "Pondělí 14. prosince".
    static func tracklistDay(_ date: Date, now: Date = AppClock.now) -> String {
        let calendar = ScheduleStore.stationCalendar
        let day = stationDate(date, cs: "EEEE d. MMMM", en: "EEEE, MMMM d")
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day
        switch (days, lang) {
        case (0, .cs): return "Dnes, \(day)"
        case (0, .en): return "Today, \(day)"
        case (1, .cs): return "Včera, \(day)"
        case (1, .en): return "Yesterday, \(day)"
        default: return day.prefix(1).uppercased() + day.dropFirst()
        }
    }

    /// "21. 12." under the day's name.
    static func tracklistDate(_ date: Date) -> String { stationDate(date, cs: "d. M.", en: "MMM d") }

    /// "Pondělí 21. 12."
    static func tracklistShortDay(_ date: Date) -> String {
        let day = stationDate(date, cs: "EEEE d. M.", en: "EEEE, MMM d")
        return day.prefix(1).uppercased() + day.dropFirst()
    }

    /// "Prosinec 2026"
    static func tracklistMonth(_ date: Date) -> String {
        let month = stationDate(date, cs: "LLLL yyyy", en: "LLLL yyyy")
        return month.prefix(1).uppercased() + month.dropFirst()
    }

    private static func stationDate(_ date: Date, cs: String, en: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: lang == .cs ? "cs_CZ" : "en_US")
        formatter.timeZone = ScheduleStore.stationCalendar.timeZone
        formatter.dateFormat = lang == .cs ? cs : en
        return formatter.string(from: date)
    }

    private static func czechPlural(_ count: Int, _ one: String, _ few: String, _ many: String) -> String {
        count == 1 ? one : (2...4).contains(count) ? few : many
    }

    // MARK: - About the station (1.5)

    static var hubAboutRow: String {
        switch lang {
        case .cs: return "O rádiu"
        case .en: return "About us"
        }
    }

    static var hubAboutRowSubtitle: String {
        switch lang {
        case .cs: return "Kdo jsme, kontakt a partneři"
        case .en: return "Who we are, contact and partners"
        }
    }

    static var aboutTitle: String {
        switch lang {
        case .cs: return "O rádiu"
        case .en: return "About us"
        }
    }

    static var aboutTagline: String {
        switch lang {
        case .cs: return "Tohle algoritmus neumí."
        case .en: return "No algorithm can do this."
        }
    }

    static var aboutText: String {
        switch lang {
        case .cs: return "Slow Down Rádijo je rádio pro ty, kdo chtějí víc než jen mainstream: pro hudební nadšence, kteří žijí objevováním nových zvuků. Naše DNA je black music, od hip hopu přes soul, funk a jazz po disco a elektroniku. Objevujeme, ale vždycky s respektem ke kořenům."
        case .en: return "Slow Down Rádijo is radio for people who want more than the mainstream: music lovers who live for discovering new sounds. Our DNA is black music, from hip hop through soul, funk and jazz to disco and electronica. We explore, but always with respect for the roots."
        }
    }

    static var aboutHistory: String {
        switch lang {
        case .cs: return "Vysíláme od 7. října 2024. Rádio založili DJ Pufaz a Jaro Cossiga a program dělá parta moderátorů a DJů, které najdeš u jednotlivých pořadů."
        case .en: return "We've been on air since 7 October 2024. The station was founded by DJ Pufaz and Jaro Cossiga, and the programme is made by a crew of hosts and DJs you'll find with each show."
        }
    }

    static var aboutContactTitle: String {
        switch lang {
        case .cs: return "Kontakt"
        case .en: return "Contact"
        }
    }

    static var aboutEmail: String {
        switch lang {
        case .cs: return "E-mail"
        case .en: return "Email"
        }
    }

    static var aboutPhone: String {
        switch lang {
        case .cs: return "Telefon"
        case .en: return "Phone"
        }
    }

    static var aboutOperatorTitle: String {
        switch lang {
        case .cs: return "Provozovatel"
        case .en: return "Operator"
        }
    }

    static var aboutPartnersTitle: String {
        switch lang {
        case .cs: return "Partneři"
        case .en: return "Partners"
        }
    }

    // MARK: - Mac app (docs/mac.md)

    /// The Mac's home page: what's on air.
    static var macLive: String {
        switch lang {
        case .cs: return "Živě"
        case .en: return "Live"
        }
    }

    /// The label over the show on air on the Mac's Živě page.
    static var macOnAirNow: String {
        switch lang {
        case .cs: return "Právě vysíláme"
        case .en: return "On air now"
        }
    }

    /// The row of the day's next shows under the show on air.
    static var macUpNext: String {
        switch lang {
        case .cs: return "Dál dnes"
        case .en: return "Later today"
        }
    }

    static var macNothingMoreToday: String {
        switch lang {
        case .cs: return "Dnešní program je u konce. Zítřek najdeš v Programu."
        case .en: return "That's all for today. Tomorrow is in the Schedule."
        }
    }

    /// The link from "Dál dnes" to the Program page.
    static var macFullSchedule: String {
        switch lang {
        case .cs: return "Celý program"
        case .en: return "Full schedule"
        }
    }

    /// The listening block on the Mac's Živě page.
    static var macYourWeek: String {
        switch lang {
        case .cs: return "Tvůj týden"
        case .en: return "Your week"
        }
    }

    static var macLastSevenDays: String {
        switch lang {
        case .cs: return "za posledních 7 dní"
        case .en: return "in the last 7 days"
        }
    }

    static var macAmongListeners: String {
        switch lang {
        case .cs: return "mezi posluchači tento týden"
        case .en: return "among listeners this week"
        }
    }

    /// Over the week's total on the Mac's Živě page.
    static var macLastSevenDaysTitle: String {
        switch lang {
        case .cs: return "Posledních 7 dní"
        case .en: return "Last 7 days"
        }
    }

    /// Under the week's total: "o 2 h 10 m víc než týden předtím".
    static func macWeekMore(_ duration: String) -> String {
        switch lang {
        case .cs: return "o \(duration) víc než týden předtím"
        case .en: return "\(duration) more than the week before"
        }
    }

    static func macWeekLess(_ duration: String) -> String {
        switch lang {
        case .cs: return "o \(duration) míň než týden předtím"
        case .en: return "\(duration) less than the week before"
        }
    }

    static var macWeekSame: String {
        switch lang {
        case .cs: return "stejně jako týden předtím"
        case .en: return "the same as the week before"
        }
    }

    /// The small figures under the week: "#21" over "tento týden".
    static var macThisWeekRank: String {
        switch lang {
        case .cs: return "pořadí v týdnu"
        case .en: return "rank this week"
        }
    }

    // MARK: The other app (1.6): the Mac app on phones, the phone app on the Mac

    /// The phone's Menu: the Mac app, sent to oneself.
    static var promoMacRowTitle: String {
        switch lang {
        case .cs: return "Slow Down na Macu"
        case .en: return "Slow Down on your Mac"
        }
    }

    static var promoMacRowSubtitle: String {
        switch lang {
        case .cs: return "Pošli si odkaz na appku pro počítač"
        case .en: return "Send yourself the link to the desktop app"
        }
    }

    /// The message that goes with the link (AirDrop, Messages, e-mail).
    static var promoMacShareText: String {
        switch lang {
        case .cs: return "Slow Down Rádijo pro Mac"
        case .en: return "Slow Down Rádijo for Mac"
        }
    }

    /// The Mac's Nastavení: the phone apps as QR codes.
    static var promoPhoneRowTitle: String {
        switch lang {
        case .cs: return "Appka do mobilu"
        case .en: return "The app for your phone"
        }
    }

    static var promoPhoneRowSubtitle: String {
        switch lang {
        case .cs: return "Naskenuj QR kód telefonem"
        case .en: return "Scan the QR code with your phone"
        }
    }

    static var promoPhoneSheetTitle: String {
        switch lang {
        case .cs: return "Slow Down v mobilu"
        case .en: return "Slow Down on your phone"
        }
    }

    static var promoPhoneSheetBody: String {
        switch lang {
        case .cs: return "Namiř foťák telefonu na kód. Přihlas se stejným účtem: poslech se ti sečte a rádio přepneš mezi Macem a mobilem jedním klepnutím."
        case .en: return "Point your phone's camera at the code. Sign in with the same account: your listening adds up, and one tap moves the radio between your Mac and your phone."
        }
    }

    /// The one-time card on the Mac's Živě page.
    static var promoPhoneCardTitle: String {
        switch lang {
        case .cs: return "Poslouchej i v mobilu"
        case .en: return "Listen on your phone too"
        }
    }

    static var promoPhoneCardBody: String {
        switch lang {
        case .cs: return "Appka pro iPhone i Android. Se stejným účtem se ti poslech sčítá."
        case .en: return "The app for iPhone and Android. With the same account, your listening adds up."
        }
    }

    static var promoPhoneCardButton: String {
        switch lang {
        case .cs: return "Ukázat QR kód"
        case .en: return "Show the QR code"
        }
    }

    /// "průměr 1 h 43 min" — the dashed line in the week's chart.
    static func macAverage(_ duration: String) -> String {
        switch lang {
        case .cs: return "průměr \(duration)"
        case .en: return "average \(duration)"
        }
    }

    /// Under the number of different shows heard, on the Mac's Statistiky.
    static var macShowsHeard: String {
        switch lang {
        case .cs: return "pořady, které jsi slyšel"
        case .en: return "shows you've heard"
        }
    }

    /// The sidebar's list of shows with the bell on.
    static var macRemindersTitle: String {
        switch lang {
        case .cs: return "Připomenu ti"
        case .en: return "Reminders"
        }
    }

    static var macRemindersHint: String {
        switch lang {
        case .cs: return "Zvonečkem u pořadu si nastavíš upozornění na jeho začátek."
        case .en: return "Ring the bell by a show to be told when it starts."
        }
    }

    /// Under the listener's name at the bottom of the sidebar.
    static var macMyProfile: String {
        switch lang {
        case .cs: return "Můj profil"
        case .en: return "My profile"
        }
    }

    static var macSettingsPlayback: String {
        switch lang {
        case .cs: return "Přehrávání"
        case .en: return "Playback"
        }
    }

    static var macSettingsNotifications: String {
        switch lang {
        case .cs: return "Upozornění"
        case .en: return "Notifications"
        }
    }

    static var macSettingsLook: String {
        switch lang {
        case .cs: return "Vzhled a jazyk"
        case .en: return "Look and language"
        }
    }

    static var macSettingsPrivacy: String {
        switch lang {
        case .cs: return "Soukromí"
        case .en: return "Privacy"
        }
    }

    /// The player bar's volume slider (VoiceOver).
    static var macVolume: String {
        switch lang {
        case .cs: return "Hlasitost"
        case .en: return "Volume"
        }
    }
}

// Síň slávy (1.7): docs/hall-of-fame.md, the canvas "Síň slávy a odznaky (1.7)".
extension L10n {
    // MARK: Statistiky: the year

    static var statsPeriodYear: String {
        switch lang {
        case .cs: return "Rok"
        case .en: return "Year"
        }
    }

    static var statsPeriodYearLabel: String {
        switch lang {
        case .cs: return "tento rok"
        case .en: return "this year"
        }
    }

    static var statsPeriodFooterYear: String {
        switch lang {
        case .cs: return "Roční žebříček se počítá od 1. ledna. Na jeho konci vyhlásíme Posluchače roku."
        case .en: return "The yearly leaderboard counts from 1 January. At its end we announce the Listener of the Year."
        }
    }

    static var statsNeighboursYear: String {
        switch lang {
        case .cs: return "Tvoji sousedé tento rok"
        case .en: return "Your neighbours this year"
        }
    }

    static var statsPersonalYear: String {
        switch lang {
        case .cs: return "s rádiem tento rok"
        case .en: return "with the radio this year"
        }
    }

    static var statsTierLoyalYear: String {
        switch lang {
        case .cs: return "Letos patříš mezi nejvěrnější posluchače."
        case .en: return "This year you're among the most loyal listeners."
        }
    }

    static func statsToRankYear(_ minutes: Int) -> String {
        switch lang {
        case .cs: return "Ještě \(minutes) min a jsi v ročním žebříčku"
        case .en: return "\(minutes) more min and you're on this year's leaderboard"
        }
    }

    /// Within 10 % of the leader: the gap to 1st place; otherwise to the
    /// next place up.
    static func statsGapToPlace(_ place: Int, _ gap: String) -> String {
        switch lang {
        case .cs: return "Na \(place). místo ti chybí \(gap)."
        case .en: return "\(gap) to go to #\(place)."
        }
    }

    // MARK: Names

    static var hofTitle: String {
        switch lang {
        case .cs: return "Síň slávy"
        case .en: return "Hall of Fame"
        }
    }

    static var hofSeeAll: String {
        switch lang {
        case .cs: return "Všichni vítězové"
        case .en: return "All winners"
        }
    }

    static var hofTabListeners: String {
        switch lang {
        case .cs: return "Posluchači"
        case .en: return "Listeners"
        }
    }

    static var hofTabChat: String {
        switch lang {
        case .cs: return "Diskutující"
        case .en: return "Chatters"
        }
    }

    static var hofListenerOfMonth: String {
        switch lang {
        case .cs: return "Posluchač měsíce"
        case .en: return "Listener of the Month"
        }
    }

    static var hofChatterOfMonth: String {
        switch lang {
        case .cs: return "Diskutující měsíce"
        case .en: return "Chatter of the Month"
        }
    }

    static var hofListenerOfYear: String {
        switch lang {
        case .cs: return "Posluchač roku"
        case .en: return "Listener of the Year"
        }
    }

    static var hofChatterOfYear: String {
        switch lang {
        case .cs: return "Diskutující roku"
        case .en: return "Chatter of the Year"
        }
    }

    static var hofListenersOfYear: String {
        switch lang {
        case .cs: return "Posluchači roku"
        case .en: return "Listeners of the Year"
        }
    }

    static var hofChattersOfYear: String {
        switch lang {
        case .cs: return "Diskutující roku"
        case .en: return "Chatters of the Year"
        }
    }

    /// A month by number (1–12): Czech in the genitive ("listopadu") for
    /// "Vítězové listopadu", else the nominative ("listopad"). Lower case.
    static func hofMonth(_ month: Int, genitive: Bool) -> String {
        let cs = genitive
            ? ["ledna", "února", "března", "dubna", "května", "června", "července", "srpna", "září", "října", "listopadu", "prosince"]
            : ["leden", "únor", "březen", "duben", "květen", "červen", "červenec", "srpen", "září", "říjen", "listopad", "prosinec"]
        let en = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        let index = max(1, min(12, month)) - 1
        switch lang {
        case .cs: return cs[index]
        case .en: return en[index]
        }
    }

    /// "Vítězové listopadu" (pass the genitive).
    static func hofWinnersOf(_ month: String) -> String {
        switch lang {
        case .cs: return "Vítězové \(month)"
        case .en: return "\(month) winners"
        }
    }

    static func hofWinnersOfYear(_ year: Int) -> String {
        switch lang {
        case .cs: return "Vítězové roku \(year)"
        case .en: return "\(year) winners"
        }
    }

    /// "Posluchač listopadu" (pass the genitive).
    static func hofListenerOf(_ month: String) -> String {
        switch lang {
        case .cs: return "Posluchač \(month)"
        case .en: return "Listener of \(month)"
        }
    }

    static func hofChatterOf(_ month: String) -> String {
        switch lang {
        case .cs: return "Diskutující \(month)"
        case .en: return "Chatter of \(month)"
        }
    }

    static func hofListenerOfYearNumber(_ year: Int) -> String {
        switch lang {
        case .cs: return "Posluchač roku \(year)"
        case .en: return "Listener of the Year \(year)"
        }
    }

    static func hofChatterOfYearNumber(_ year: Int) -> String {
        switch lang {
        case .cs: return "Diskutující roku \(year)"
        case .en: return "Chatter of the Year \(year)"
        }
    }

    /// The year as a period in a sentence: "rok 2026".
    static func hofYearPeriod(_ year: Int) -> String {
        switch lang {
        case .cs: return "rok \(year)"
        case .en: return "\(year)"
        }
    }

    static var hofHiddenName: String {
        switch lang {
        case .cs: return "Skrytý Slowrider"
        case .en: return "Hidden Slowrider"
        }
    }

    /// Inside the hexagon badge.
    static var hofMedalMonth: String {
        switch lang {
        case .cs: return "MĚSÍC"
        case .en: return "MONTH"
        }
    }

    static var hofMedalChat: String { "CHAT" }

    static var hofMedalYear: String {
        switch lang {
        case .cs: return "ROK"
        case .en: return "YEAR"
        }
    }

    /// Chat value: "214 zpráv v chatu" (the count with its word).
    static func hofMessagesInChat(_ messages: String) -> String {
        switch lang {
        case .cs: return "\(messages) v chatu"
        case .en: return "\(messages) in the chat"
        }
    }

    static var hofNew: String {
        switch lang {
        case .cs: return "NOVĚ"
        case .en: return "NEW"
        }
    }

    // MARK: Síň slávy screen

    static func hofYouAndYear(_ year: Int) -> String {
        switch lang {
        case .cs: return "Ty a rok \(year)"
        case .en: return "You and \(year)"
        }
    }

    static func hofMonthsOf(_ year: Int) -> String {
        switch lang {
        case .cs: return "Měsíce \(year)"
        case .en: return "Months of \(year)"
        }
    }

    static var hofOlderYears: String {
        switch lang {
        case .cs: return "Starší roky"
        case .en: return "Earlier years"
        }
    }

    static var hofAnnouncedJanuary: String {
        switch lang {
        case .cs: return "Vyhlášeno 1. ledna"
        case .en: return "Announced on 1 January"
        }
    }

    static var hofSoFar: String {
        switch lang {
        case .cs: return "průběžně"
        case .en: return "so far"
        }
    }

    /// "#2 · 38 h" in the race rows.
    static func hofPlaceValue(_ place: Int, _ value: String) -> String {
        switch lang {
        case .cs: return "\(place). místo · \(value)"
        case .en: return "#\(place) · \(value)"
        }
    }

    static func hofYouAre(_ place: Int) -> String {
        switch lang {
        case .cs: return "Jsi \(place)."
        case .en: return "You're #\(place)."
        }
    }

    static var hofMonthAnnounced: String {
        switch lang {
        case .cs: return "Vítěze vyhlásíme 1. dne dalšího měsíce v 7:00 v chatu."
        case .en: return "We announce the winners on the 1st of next month at 7:00 in the chat."
        }
    }

    static var hofYearAnnounced: String {
        switch lang {
        case .cs: return "Vítěze roku vyhlásíme 1. ledna v 7:00 v chatu."
        case .en: return "We announce the winners of the year on 1 January at 7:00 in the chat."
        }
    }

    static var hofEmpty: String {
        switch lang {
        case .cs: return "První vítěze vyhlásíme prvního v měsíci v 7:00 v chatu."
        case .en: return "We announce the first winners on the 1st of the month at 7:00 in the chat."
        }
    }

    static var hofNeedsNickname: String {
        switch lang {
        case .cs: return "Do Síně slávy se dostaneš s účtem a přezdívkou. Nastav si ji v Profilu."
        case .en: return "You can make the Hall of Fame with an account and a nickname. Set one in Profil."
        }
    }

    static var hofHiddenNote: String {
        switch lang {
        case .cs: return "V Síni slávy se neukazuješ. Změníš to v Profilu."
        case .en: return "You're not shown in the Hall of Fame. You can change that in Profil."
        }
    }

    static var hofLoadFailed: String {
        switch lang {
        case .cs: return "Síň slávy se nepodařilo načíst."
        case .en: return "Couldn't load the Hall of Fame."
        }
    }

    // MARK: Profil

    static var hofAwards: String {
        switch lang {
        case .cs: return "Ocenění"
        case .en: return "Awards"
        }
    }

    static func hofEarnedTimes(_ count: Int) -> String {
        switch lang {
        case .cs: return "Získáno \(count)×"
        case .en: return "Earned \(count)×"
        }
    }

    static var hofNotYet: String {
        switch lang {
        case .cs: return "Zatím nezískáno"
        case .en: return "Not earned yet"
        }
    }

    static var hofAboutListenerMonth: String {
        switch lang {
        case .cs: return "Získá ho Slowrider, který má za měsíc s rádiem nejvíc hodin."
        case .en: return "For the Slowrider with the most hours with the radio in a month."
        }
    }

    static var hofAboutChatMonth: String {
        switch lang {
        case .cs: return "Získá ho Slowrider, který za měsíc napíše do chatu nejvíc zpráv."
        case .en: return "For the Slowrider who writes the most chat messages in a month."
        }
    }

    static var hofAboutListenerYear: String {
        switch lang {
        case .cs: return "Získá ho Slowrider, který má za celý rok s rádiem nejvíc hodin."
        case .en: return "For the Slowrider with the most hours with the radio in a whole year."
        }
    }

    static var hofAboutChatYear: String {
        switch lang {
        case .cs: return "Získá ho Slowrider, který za celý rok napíše do chatu nejvíc zpráv."
        case .en: return "For the Slowrider who writes the most chat messages in a whole year."
        }
    }

    static var hofYourPlaceInStats: String {
        switch lang {
        case .cs: return "Jak jsi na tom ty, uvidíš ve Statistikách."
        case .en: return "See how you're doing in Statistiky."
        }
    }

    static var hofShowMe: String {
        switch lang {
        case .cs: return "Ukázat mě v Síni slávy"
        case .en: return "Show me in the Hall of Fame"
        }
    }

    static var hofShowMeHint: String {
        switch lang {
        case .cs: return "Když to vypneš, nebudeš mezi vítězi a nikdo neuvidí tvoje odznaky."
        case .en: return "Switch it off and you won't be among the winners, and nobody will see your badges."
        }
    }

    // MARK: Chat

    static var hofCongratsSlowriders: String {
        switch lang {
        case .cs: return "Gratulujeme, Slowriders!"
        case .en: return "Congratulations, Slowriders!"
        }
    }

    static func hofThanksForYear(_ year: Int) -> String {
        switch lang {
        case .cs: return "Díky za rok \(year), Slowriders!"
        case .en: return "Thanks for \(year), Slowriders!"
        }
    }

    /// "A za prosinec 2026" (pass the nominative and the year).
    static func hofAndForMonth(_ month: String, _ year: Int) -> String {
        switch lang {
        case .cs: return "A za \(month) \(year)"
        case .en: return "And for \(month) \(year)"
        }
    }

    static var hofItsYouSaveStory: String {
        switch lang {
        case .cs: return "Jsi to ty! Ulož si story"
        case .en: return "That's you! Save your story"
        }
    }

    static var hofThatsYou: String {
        switch lang {
        case .cs: return "To jsi ty!"
        case .en: return "That's you!"
        }
    }

    /// The home screen's chat preview: "ty" for the winner themself.
    static var hofYouLower: String {
        switch lang {
        case .cs: return "ty"
        case .en: return "you"
        }
    }

    static func hofTwoNames(_ first: String, _ second: String) -> String {
        switch lang {
        case .cs: return "\(first) a \(second)"
        case .en: return "\(first) and \(second)"
        }
    }

    static var hofOpensAnnouncement: String {
        switch lang {
        case .cs: return "Otevře chat na oznámení."
        case .en: return "Opens the chat at the announcement."
        }
    }

    // MARK: Congratulations and the story

    static func hofCongratulations(_ name: String) -> String {
        switch lang {
        case .cs: return "Gratulujeme, \(name)"
        case .en: return "Congratulations, \(name)"
        }
    }

    /// "Za listopad máš 96 h s rádiem, …" (period: nominative month or
    /// hofYearPeriod; value: "96 h s rádiem" or hofMessagesInChat).
    static func hofCongratsBody(_ period: String, _ value: String) -> String {
        switch lang {
        case .cs: return "Za \(period) máš \(value), nejvíc ze všech Slowriders. Odznak najdeš v Profilu."
        case .en: return "In \(period) you had \(value), more than any other Slowrider. Your badge is in Profil."
        }
    }

    /// The same for others, in the chat's badge sheet.
    static func hofBadgeSheetBody(_ period: String, _ value: String) -> String {
        switch lang {
        case .cs: return "Za \(period): \(value), nejvíc ze všech Slowriders."
        case .en: return "\(period): \(value), more than any other Slowrider."
        }
    }

    static var hofSaveStory: String {
        switch lang {
        case .cs: return "Uložit story do Fotek"
        case .en: return "Save story to Photos"
        }
    }

    /// Profil → badge: "Uložit story za listopad" (nominative or "rok 2026").
    static func hofSaveStoryFor(_ period: String) -> String {
        switch lang {
        case .cs: return "Uložit story za \(period)"
        case .en: return "Save story for \(period)"
        }
    }

    static var hofSaveStoryHint: String {
        switch lang {
        case .cs: return "Uloží se jako krátké video na výšku. V Instagramu ho pak přidáš do story."
        case .en: return "It's saved as a short vertical video. Add it to your story in Instagram."
        }
    }

    static var hofStorySaving: String {
        switch lang {
        case .cs: return "Ukládám story…"
        case .en: return "Saving the story…"
        }
    }

    static var hofStorySaved: String {
        switch lang {
        case .cs: return "Story je ve Fotkách."
        case .en: return "The story is in Photos."
        }
    }

    static var hofStorySaveFailed: String {
        switch lang {
        case .cs: return "Story se nepodařilo uložit."
        case .en: return "Couldn't save the story."
        }
    }

    static var hofStoryNoAccess: String {
        switch lang {
        case .cs: return "Appka nemá přístup k Fotkám. Povol ho v Nastavení."
        case .en: return "The app can't add to Photos. Allow it in Settings."
        }
    }

    static var hofLater: String {
        switch lang {
        case .cs: return "Později"
        case .en: return "Later"
        }
    }

    static var hofStoryDomain: String { "SLOWDOWNRADIJO.CZ" }
}
