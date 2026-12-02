import Foundation

/// A badge on Statistiky (1.5): what kind of listener you are rather than
/// how you rank. All of them are shown, earned ones in colour; each says
/// what it's for, and a badge once earned stays.
struct StatsBadge: Identifiable, Equatable {
    let id: String
    let emoji: String
    let title: String
    /// What it's for and how far along you are, shown when it's tapped.
    let detail: String
    let earned: Bool
}

/// Which badges a listener has, from what Statistiky already knows. As
/// `StatsBadges` on Android (`StatsBadges.kt`).
///
/// - Hours with the radio, in levels: 1, 10, 25, 50, 100, 250, 500.
/// - Days in a row, the longest run ever, in levels: 3, 7, 14, 30.
/// - Srdcovka, Ranní ptáče, Noční sova: 5 hours with one show, with Morning
///   Coffee, with the evening and night shows.
/// - U toho od začátku: listening since the app's first month; shown only
///   to those who have it.
@MainActor
enum ShowBadges {
    /// The rotation between the shows: no one's favourite show.
    static let rotationShowID = "the-best-of-slow-down"
    static let morningShowID = "morning-coffee-s-dj-pufaz"
    /// Listening stats began on 6 Oct 2026; their first month.
    static let founderUntil = "2026-11-05"
    static let hourLevels = [1, 10, 25, 50, 100, 250, 500]
    static let streakLevels = [3, 7, 14, 30]
    /// Srdcovka, Ranní ptáče and Noční sova.
    static let showGoalSeconds = 5 * 3600

    struct Result: Equatable {
        var badges: [StatsBadge]
        /// "Na dosah: …" under the badges, for the one closest to come.
        var hint: String?
        var earnedCount: Int { badges.filter(\.earned).count }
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
        let duration = { (seconds: Int) in StatsFormat.duration(seconds: max(seconds, 0)) }
        let total = summary.totalSeconds

        if let first = summary.firstDay, ListeningTracker.dayString(for: first) <= founderUntil {
            badges.append(StatsBadge(id: "founder", emoji: "📻", title: L10n.statsBadgeFounder,
                                     detail: L10n.statsBadgeFounderDetail(dateText(first)), earned: true))
        }

        // Hours, in levels.
        let nextHours = hourLevels.first { $0 * 3600 > total }
        if let level = hourLevels.last(where: { $0 * 3600 <= total }) {
            let next = nextHours.map { L10n.statsBadgeNext(L10n.statsBadgeHours($0), duration($0 * 3600 - total)) } ?? L10n.statsBadgeTopLevel
            badges.append(StatsBadge(id: "hours", emoji: "💜", title: L10n.statsBadgeHours(level),
                                     detail: L10n.statsBadgeHoursDetail(duration(total)) + " " + next, earned: true))
        } else {
            badges.append(StatsBadge(id: "hours", emoji: "💜", title: L10n.statsBadgeHours(hourLevels[0]),
                                     detail: L10n.statsBadgeHoursHow("\(hourLevels[0]) h", duration(total)), earned: false))
        }

        // Days in a row: the best run ever, so it stays.
        let current = summary.streakDays
        let best = max(summary.bestStreak, current)
        let nextStreak = streakLevels.first { $0 > best }
        if let level = streakLevels.last(where: { $0 <= best }) {
            let next = nextStreak.map { L10n.statsBadgeNextStreak(L10n.statsBadgeStreak($0)) } ?? L10n.statsBadgeTopLevel
            badges.append(StatsBadge(id: "streak", emoji: "🔥", title: L10n.statsBadgeStreak(level),
                                     detail: L10n.statsBadgeStreakDetail(best, current) + " " + next, earned: true))
        } else {
            badges.append(StatsBadge(id: "streak", emoji: "🔥", title: L10n.statsBadgeStreak(streakLevels[0]),
                                     detail: L10n.statsBadgeStreakHow(streakLevels[0], best), earned: false))
        }

        // Morning Coffee has its own badge, so then "Srdcovka" goes to the
        // next show rather than repeating it.
        let morning = summary.shows.first { $0.id == morningShowID }?.seconds ?? 0
        let morningEarned = morning >= showGoalSeconds
        let top = summary.shows.first { $0.id != rotationShowID && !(morningEarned && $0.id == morningShowID) }
        if let top, top.seconds >= showGoalSeconds {
            badges.append(StatsBadge(id: "favourite", emoji: "🎧", title: L10n.statsBadgeFavourite(top.name),
                                     detail: L10n.statsBadgeFavouriteDetail(duration(top.seconds), top.name), earned: true))
        } else {
            let how = top.map { L10n.statsBadgeFavouriteHow(duration($0.seconds), $0.name) } ?? L10n.statsBadgeFavouriteHowEmpty
            badges.append(StatsBadge(id: "favourite", emoji: "🎧", title: L10n.statsBadgeFavouriteLocked, detail: how, earned: false))
        }

        badges.append(StatsBadge(id: "morning", emoji: "☕", title: L10n.statsBadgeMorning,
                                 detail: morningEarned ? L10n.statsBadgeMorningDetail(duration(morning)) : L10n.statsBadgeMorningHow(duration(morning)),
                                 earned: morningEarned))

        let nightIDs = nightShowIDs(days)
        let night = summary.shows.filter { nightIDs.contains($0.id) }.reduce(0) { $0 + $1.seconds }
        let nightEarned = night >= showGoalSeconds
        badges.append(StatsBadge(id: "night", emoji: "🌙", title: L10n.statsBadgeNight,
                                 detail: nightEarned ? L10n.statsBadgeNightDetail(duration(night)) : L10n.statsBadgeNightHow(duration(night)),
                                 earned: nightEarned))

        // One "almost there": the run of days, then hours, then the shows.
        var hint: String?
        if let next = nextStreak, current > 0, current == best, next - current <= 3 {
            hint = next - current == 1
                ? L10n.statsBadgeHintStreakTomorrow(L10n.statsBadgeStreak(next))
                : L10n.statsBadgeHintStreak(next - current, L10n.statsBadgeStreak(next))
        } else if let next = nextHours, total * 10 >= next * 3600 * 8 {
            hint = L10n.statsBadgeHint(L10n.statsBadgeHours(next), duration(next * 3600 - total))
        } else {
            let almost = showGoalSeconds * 8 / 10
            let candidates: [(String, Int)] = [
                (L10n.statsBadgeFavouriteLocked, top.map { $0.seconds < showGoalSeconds ? $0.seconds : 0 } ?? 0),
                (L10n.statsBadgeMorning, morningEarned ? 0 : morning),
                (L10n.statsBadgeNight, nightEarned ? 0 : night),
            ]
            // The closest; on a tie the first, as on Android.
            let closest = candidates.filter { $0.1 >= almost }.reduce(nil as (String, Int)?) { best, next in
                best.map { $0.1 >= next.1 ? $0 : next } ?? next
            }
            if let closest {
                hint = L10n.statsBadgeHint(closest.0, duration(showGoalSeconds - closest.1))
            }
        }
        return Result(badges: badges, hint: hint)
    }

    /// "7. 10. 2026" / "7 Oct 2026".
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
