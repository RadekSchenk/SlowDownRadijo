import XCTest
@testable import SlowDownRadijo

/// The chips under a message and the menu's row (1.8), as Android's `ChatReactionsTest`.
@MainActor
final class ChatReactionsTests: XCTestCase {
    private func count(_ emoji: String, _ count: Int = 1, mine: Bool = false) -> ChatService.ReactionCount {
        .init(emoji: emoji, count: count, isMine: mine)
    }

    func testTheMostUsedFirstWithoutHiddenListeners() {
        let me = UUID(), spam = UUID()
        let counts = ChatService.reactionCounts([UUID(): "🔥", UUID(): "🔥", me: "❤️", spam: "😂"], hidden: [spam], viewer: me)
        XCTAssertEqual(counts, [count("🔥", 2), count("❤️", mine: true)])
    }

    func testEqualCountsKeepTheMenusOrderAndUnknownOnesCount() {
        let counts = ChatService.reactionCounts([UUID(): "🦄", UUID(): "🍺", UUID(): "👍"], hidden: [], viewer: nil)
        XCTAssertEqual(counts.map(\.emoji), ["👍", "🍺", "🦄"])
    }

    func testChipsThatDontFitAreCountedAndTheListenersOwnStays() {
        let counts = ["👍", "❤️", "🔥", "😂", "👏", "😮", "🍺", "🌿"].map { count($0, mine: $0 == "🌿") }
        XCTAssertEqual(ChatService.reactionChips(Array(counts.prefix(6))).more, 0)
        let chips = ChatService.reactionChips(counts)
        XCTAssertEqual(chips.shown.map(\.emoji), ["👍", "❤️", "🔥", "😂", "🌿"])
        XCTAssertEqual(chips.more, 3)
    }

    func testTheMenusRowShowsTheListenersOwn() {
        XCTAssertEqual(ChatService.reactionRow(mine: "👍"), ChatService.reactionEmoji)
        XCTAssertEqual(ChatService.reactionRow(mine: "🍺"), ["👍", "❤️", "🔥", "😂", "👏", "🍺"])
    }

    func testEveryReactionAtHandIsAlsoInThePicker() {
        XCTAssertTrue(ChatService.reactionEmoji.allSatisfy(ChatStyle.pickerEmoji.contains))
    }
}
