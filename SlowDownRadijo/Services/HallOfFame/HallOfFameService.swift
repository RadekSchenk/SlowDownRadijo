import Combine
import Foundation
import Supabase
import UIKit

/// Síň slávy (1.7, `docs/hall-of-fame.md`): the winners for Statistiky and
/// the Síň slávy screen, the cards and badges for the chat, and the
/// signed-in listener's own awards and races for Profil.
///
/// Everything public (`get_hall_of_fame`, `hof_recent_announcements`,
/// `hof_current_badges`) is read by anyone and cached for an offline start;
/// `get_my_hall_of_fame` only with an account. Coming back to the
/// foreground refreshes (at most once a minute), and then the
/// congratulation sheet appears for a new 1st place.
@MainActor
final class HallOfFameService: ObservableObject {
    static let shared = HallOfFameService()

    @Published private(set) var hall: HallOfFame?
    /// The chat's cards, oldest first.
    @Published private(set) var recent: [HofAnnouncement] = []
    /// The badge next to each name in the chat (one per listener).
    @Published private(set) var badges: [UUID: HofKind] = [:]
    /// The signed-in listener's own (nil without an account).
    @Published private(set) var mine: MyHallOfFame?
    @Published private(set) var loadFailed = false
    /// The congratulation sheet (first open after winning).
    @Published var congrats: HofCongrats?
    /// The home page's row asks the chat to open on this card (period key).
    @Published var focusAnnouncement: String?

    private static let hallKey = "hof.hall"
    private static let recentKey = "hof.recent"
    private static let shownKey = "hof.congratsShown"
    private static let minimumGap: TimeInterval = 60

    private var started = false
    private var lastRefresh = Date.distantPast
    private var isRefreshing = false
    private var cancellables = Set<AnyCancellable>()

    private var client: SupabaseClient { AppSupabase.client }

    private init() {
        hall = Self.loadCached(HallOfFame.self, key: Self.hallKey)
        recent = Self.loadCached([HofAnnouncement].self, key: Self.recentKey) ?? []
    }

    // MARK: - Lifecycle

    func start() {
        guard !started else { return }
        started = true
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "hofDemo") {
            applyDemo()
            return
        }
        #endif
        NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)
            .sink { [weak self] _ in Task { await self?.refresh() } }
            .store(in: &cancellables)
        // Signing in or out: whose awards, and the congratulations.
        AccountService.shared.$state
            .map { state -> UUID? in
                if case .signedIn(_, _, let me) = state { return me?.userID }
                return nil
            }
            .removeDuplicates()
            .sink { [weak self] _ in
                guard let self else { return }
                self.mine = nil
                Task { await self.refresh(force: true) }
            }
            .store(in: &cancellables)
        Task { await refresh(force: true) }
    }

    func refresh(force: Bool = false) async {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "hofDemo") { return }
        #endif
        guard !isRefreshing else { return }
        if !force, Date().timeIntervalSince(lastRefresh) < Self.minimumGap { return }
        isRefreshing = true
        defer { isRefreshing = false }

        async let hallData = try? rpc("get_hall_of_fame")
        async let recentData = try? rpc("hof_recent_announcements")
        async let badgeData = try? rpc("hof_current_badges")
        let (h, r, b) = await (hallData, recentData, badgeData)

        if let h, let decoded = Self.decode(HallOfFame.self, h) {
            hall = decoded
            Self.store(decoded, key: Self.hallKey)
            loadFailed = false
        } else if hall == nil {
            loadFailed = true
        }
        if let r, let decoded = Self.decode([HofAnnouncement].self, r) {
            recent = decoded.sorted { $0.announcedAt < $1.announcedAt }
            Self.store(recent, key: Self.recentKey)
        }
        if let b, let decoded = Self.decode([HofBadge].self, b) {
            badges = HofRules.badges(decoded)
        }
        await refreshMine()
        lastRefresh = Date()
        checkCongratulations()
    }

    private func refreshMine() async {
        guard AccountService.shared.isSignedIn else {
            mine = nil
            return
        }
        if let data = try? await rpc("get_my_hall_of_fame"), let decoded = Self.decode(MyHallOfFame.self, data) {
            mine = decoded
        }
    }

    private func rpc(_ name: String) async throws -> Data {
        try await client.rpc(name).execute().data
    }

    // MARK: - Profil

    /// "Ukázat mě v Síni slávy": shows the change at once, puts it back if
    /// the server says no.
    func setHidden(_ hidden: Bool) async throws {
        let before = mine?.hidden
        mine?.hidden = hidden
        do {
            try await client.rpc("set_hall_of_fame_hidden", params: ["p_hidden": hidden]).execute()
            Analytics.shared.track(.hallOfFameHiddenChanged(hidden: hidden))
            // Badges and names change with it.
            lastRefresh = .distantPast
            Task { await refresh(force: true) }
        } catch {
            if let before { mine?.hidden = before }
            throw AccountError.from(error)
        }
    }

    // MARK: - Chat

    /// The badge sheet: that Slowrider's wins, or nil when they hide.
    func userCard(_ userID: UUID) async throws -> HofUserCard? {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "hofDemo") {
            return HofUserCard(userID: userID, name: "jazzova_sova", wins: [
                .init(kind: .listenerMonth, period: HofPeriod(year: 2026, month: 11), value: 96 * 3600),
                .init(kind: .listenerMonth, period: HofPeriod(year: 2026, month: 9), value: 81 * 3600),
            ])
        }
        #endif
        do {
            let data = try await client.rpc("hof_user_card", params: ["p_user": userID.uuidString]).execute().data
            return Self.decode(HofUserCard.self, data)
        } catch {
            throw AccountError.from(error)
        }
    }

    // MARK: - Derived

    /// The last closed month with its two winners (Statistiky's preview).
    var latestMonth: (period: HofPeriod, listener: HofAward?, chat: HofAward?)? {
        guard let awards = hall?.awards else { return nil }
        let months = awards.filter { !$0.kind.isYear && $0.place == 1 }
        guard let period = months.map(\.period).max() else { return nil }
        return (period,
                months.first { $0.period == period && $0.kind == .listenerMonth },
                months.first { $0.period == period && $0.kind == .chatMonth })
    }

    /// When the card for `period` went out (nil if never).
    func announcedAt(_ period: HofPeriod) -> Date? {
        hall?.announced.first { $0.period == period }?.announcedAt
            ?? recent.first { $0.period == period }?.announcedAt
    }

    /// "NOVĚ": the newest announcement, for a week.
    func isNew(_ period: HofPeriod, now: Date = AppClock.now) -> Bool {
        guard let newest = (hall?.announced.map(\.period) ?? recent.map(\.period)).max(), newest == period,
              let at = announcedAt(period) else { return false }
        return now.timeIntervalSince(at) < HofRules.newFor
    }

    /// The home page's row: the newest card of the last week.
    var homeAnnouncement: HofAnnouncement? {
        guard let newest = recent.last, !newest.headliners.isEmpty,
              AppClock.now.timeIntervalSince(newest.announcedAt) < HofRules.newFor else { return nil }
        return newest
    }

    // MARK: - Congratulations

    /// A 1st place announced in the last 45 days that this phone hasn't
    /// congratulated on yet: the strongest one, once.
    private func checkCongratulations() {
        guard congrats == nil, let mine, !mine.hidden,
              let name = AccountService.shared.me?.nickname else { return }
        let shown = Set(UserDefaults.standard.stringArray(forKey: Self.shownKey) ?? [])
        let now = AppClock.now
        let candidates = mine.awards.filter { award in
            guard award.place == 1, !shown.contains(Self.shownID(award.kind, award.period)) else { return false }
            // A year's award goes out with December's card.
            let cardPeriod = award.kind.isYear ? HofPeriod(year: award.period.year, month: 12) : award.period
            guard let at = announcedAt(cardPeriod) else { return false }
            return now.timeIntervalSince(at) < HofRules.congratsWithin
        }
        guard let best = candidates.sorted(by: { ($0.kind.badgeRank, $1.period) < ($1.kind.badgeRank, $0.period) }).first else { return }
        congrats = HofCongrats(story: HofStoryContent(kind: best.kind, period: best.period, name: name, value: best.value))
    }

    /// The sheet closed: never again for this award.
    func congratulated(_ content: HofStoryContent) {
        var shown = UserDefaults.standard.stringArray(forKey: Self.shownKey) ?? []
        let id = Self.shownID(content.kind, content.period)
        if !shown.contains(id) { shown.append(id) }
        UserDefaults.standard.set(Array(shown.suffix(100)), forKey: Self.shownKey)
    }

    private static func shownID(_ kind: HofKind, _ period: HofPeriod) -> String {
        "\(kind.rawValue)|\(period.key)"
    }

    // MARK: - Persistence

    private static func decode<T: Decodable>(_ type: T.Type, _ data: Data) -> T? {
        try? JSONDecoder().decode(type, from: data)
    }

    private static func store<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    private static func loadCached<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return decode(type, data)
    }
}

/// The congratulation sheet's content.
struct HofCongrats: Identifiable, Equatable {
    let story: HofStoryContent
    var id: String { "\(story.kind.rawValue)|\(story.period.key)" }
}

#if DEBUG
extension HallOfFameService {
    /// `-hofDemo YES`: sample winners for looking at the screens in the
    /// simulator (no server). The viewer wins November's listening.
    private func applyDemo() {
        let me = AccountService.shared.me?.userID ?? UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let other = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
        let calendar = ScheduleStore.stationCalendar
        let now = AppClock.now
        let thisMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
        // Announced two hours ago, so the card sits among today's messages
        // and the home page shows its row.
        let at = now.addingTimeInterval(-2 * 3600)
        let last = calendar.date(byAdding: .month, value: -1, to: thisMonth) ?? now
        let p = { (back: Int) -> HofPeriod in
            let date = calendar.date(byAdding: .month, value: -back, to: last) ?? now
            return HofPeriod(year: calendar.component(.year, from: date), month: calendar.component(.month, from: date))
        }
        let names = ["jazzova_sova", "Petra K.", "nocni_jizda"]
        let chatters = ["mirek_z_tabora", "bara_v_kuchyni", "slowmo"]
        var awards: [HofAward] = []
        for back in 0..<3 {
            for place in 1...3 {
                awards.append(HofAward(kind: .listenerMonth, period: p(back), place: place,
                                       userID: back == 0 && place == 1 ? me : other,
                                       name: back == 1 && place == 2 ? nil : names[(place + back - 1) % 3],
                                       value: (100 - place * 8 - back * 5) * 3600))
                awards.append(HofAward(kind: .chatMonth, period: p(back), place: place, userID: other,
                                       name: chatters[(place + back - 1) % 3], value: 240 - place * 20 - back * 10))
            }
        }
        hall = HallOfFame(awards: awards, announced: (0..<3).map {
            .init(period: p($0), withYear: false, announcedAt: at.addingTimeInterval(-Double($0) * 30 * 86_400))
        })
        recent = [HofAnnouncement(period: p(0), withYear: false, announcedAt: at,
                                  winners: awards.filter { $0.period == p(0) && $0.place == 1 })]
        badges = [me: .listenerMonth, other: .chatMonth]
        let year = HofPeriod(year: calendar.component(.year, from: now), month: 1)
        let month = HofPeriod(year: year.year, month: calendar.component(.month, from: now))
        mine = MyHallOfFame(
            hidden: false, eligible: true,
            awards: [
                .init(kind: .listenerMonth, period: p(0), place: 1, value: 92 * 3600),
                .init(kind: .listenerMonth, period: p(2), place: 1, value: 81 * 3600),
                .init(kind: .chatMonth, period: p(1), place: 2, value: 190),
            ],
            race: .init(month: month, year: year,
                        listeningMonth: HofRace(value: 38 * 3600, rank: 2, leader: 41 * 3600 + 600, ahead: 41 * 3600 + 600),
                        listeningYear: HofRace(value: 412 * 3600, rank: 7, leader: 1012 * 3600, ahead: 430 * 3600),
                        chatMonth: HofRace(value: 40, rank: 5, leader: 120, ahead: 49),
                        chatYear: nil)
        )
        if UserDefaults.standard.bool(forKey: "hofDemoCongrats") {
            let name = AccountService.shared.me?.nickname ?? "jazzova_sova"
            congrats = HofCongrats(story: HofStoryContent(kind: .listenerMonth, period: p(0), name: name, value: 92 * 3600))
        }
    }
}
#endif
