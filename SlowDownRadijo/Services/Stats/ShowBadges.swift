import Foundation

/// A badge on Statistiky (1.5, Figma "Statistiky 1.5" K1): what kind of
/// listener you are rather than how you rank. Earned ones in colour; at
/// most one not earned yet, "na dosah", with a hint.
struct StatsBadge: Identifiable, Equatable {
    let id: String
    let emoji: String
    let title: String
    /// What it's for, shown when it's tapped.
    let detail: String
    let earned: Bool
}

/// Which badges a listener has, from what Statistiky already knows. As
/// `ShowBadges` on Android (`StatsBadges.kt`).
@MainActor
enum ShowBadges {
    /// The rotation between the shows: no one's favourite show.
    static let rotationShowID = "the-best-of-slow-down"
    static let morningShowID = "morning-coffee-s-dj-pufaz"
    /// The station went on air on 7 Oct 2024; listening in its first month.
    static let founderUntil = "2024-11-06"
    static let hourSteps = [10, 50, 100, 250, 500, 1000]

    struct Result: Equatable {
        var badges: [StatsBadge]
        /// "Na dosah: …" under the badges, for the one not earned yet.
        var hint: String?
    }

    /// Shows on air in the evening and at night (a slot from 21:00 to
    /// 5:00), the rotation left out.
    static func nightShowIDs(_ days: [ScheduleDay]) -> Set<String> {
        var ids = Set<String>()
        for day in days {
            for show in day.shows where show.id != rotationShowID {
                let hour = Int(show.start.prefix(2)) ?? 12
                if hour >= 21 || hour < 5 { ids.insert(show.id) }
            }
        }
        return ids
    }

    static func compute(_ summary: ListeningStatsSummary, days: [ScheduleDay]) -> Result {
        var badges: [StatsBadge] = []
        let duration = { (seconds: Int) in StatsFormat.duration(seconds: seconds) }

        if let first = summary.firstDay, ListeningTracker.dayString(for: first) <= founderUntil {
            badges.append(StatsBadge(id: "founder", emoji: "📻", title: L10n.statsBadgeFounder,
                                     detail: L10n.statsBadgeFounderDetail(dateText(first)), earned: true))
        }

        let hours = summary.totalSeconds / 3600
        if let step = hourSteps.last(where: { $0 <= hours }) {
            badges.append(StatsBadge(id: "hours", emoji: "💜", title: L10n.statsBadgeHours(step),
                                     detail: L10n.statsBadgeHoursDetail(duration(summary.totalSeconds)), earned: true))
        }

        // Morning Coffee already has its own badge ("Ranní ptáče"), so then
        // "Srdcovka" goes to the next show rather than repeating it.
        let morning = summary.shows.first { $0.id == morningShowID }?.seconds ?? 0
        let morningEarned = morning >= 5 * 3600
        if let top = summary.shows.first(where: { $0.id != rotationShowID && !(morningEarned && $0.id == morningShowID) }),
           top.seconds >= 10 * 3600 {
            badges.append(StatsBadge(id: "favourite", emoji: "🎧", title: L10n.statsBadgeFavourite(top.name),
                                     detail: L10n.statsBadgeFavouriteDetail(duration(top.seconds), top.name), earned: true))
        }

        if morningEarned {
            badges.append(StatsBadge(id: "morning", emoji: "☕", title: L10n.statsBadgeMorning,
                                     detail: L10n.statsBadgeMorningDetail(duration(morning)), earned: true))
        }

        let nightIDs = nightShowIDs(days)
        let night = summary.shows.filter { nightIDs.contains($0.id) }.reduce(0) { $0 + $1.seconds }
        if night >= 3 * 3600 {
            badges.append(StatsBadge(id: "night", emoji: "🌙", title: L10n.statsBadgeNight,
                                     detail: L10n.statsBadgeNightDetail(duration(night)), earned: true))
        }

        let streak = summary.streakDays
        if streak >= 7 {
            let days = streak >= 30 ? 30 : 7
            badges.append(StatsBadge(id: "streak", emoji: "🔥", title: L10n.statsBadgeStreak(days),
                                     detail: L10n.statsBadgeStreakDetail(streak), earned: true))
        }

        // One "almost there", gently: the run of days first, then hours.
        var hint: String?
        if (4...6).contains(streak) {
            badges.append(StatsBadge(id: "streak", emoji: "🔥", title: L10n.statsBadgeStreak(7),
                                     detail: L10n.statsBadgeNotYet, earned: false))
            hint = streak == 6 ? L10n.statsBadgeHintStreakTomorrow : L10n.statsBadgeHintStreak(7 - streak)
        } else if let next = hourSteps.first(where: { $0 > hours }), summary.totalSeconds * 10 >= next * 3600 * 8 {
            badges.append(StatsBadge(id: "hours-next", emoji: "💜", title: L10n.statsBadgeHours(next),
                                     detail: L10n.statsBadgeNotYet, earned: false))
            hint = L10n.statsBadgeHintHours(next, duration(next * 3600 - summary.totalSeconds))
        }
        return Result(badges: badges, hint: hint)
    }

    /// "7. 10. 2024" / "7 Oct 2024".
    static func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        if L10n.isEnglish {
            formatter.locale = Locale(identifier: "en_GB")
            formatter.dateFormat = "d MMM yyyy"
        } else {
            formatter.dateFormat = "d. M. yyyy"
        }
        return formatter.string(from: date)
    }
}
