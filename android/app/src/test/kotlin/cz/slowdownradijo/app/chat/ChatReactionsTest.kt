package cz.slowdownradijo.app.chat

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ChatReactionsTest {
    private val byUser = mapOf("a" to "🔥", "b" to "🔥", "c" to "❤️", "spam" to "😂")

    @Test fun theMostUsedFirstWithoutHiddenListeners() {
        val counts = ChatService.reactionCounts(byUser, hidden = setOf("spam"), viewer = "c")
        assertEquals(
            listOf(ChatService.ReactionCount("🔥", 2, isMine = false), ChatService.ReactionCount("❤️", 1, isMine = true)),
            counts,
        )
    }

    @Test fun noReactionsNoChips() {
        assertEquals(emptyList<ChatService.ReactionCount>(), ChatService.reactionCounts(emptyMap(), emptySet(), viewer = null))
    }

    @Test fun equalCountsKeepTheMenusOrderAndUnknownOnesCount() {
        val counts = ChatService.reactionCounts(mapOf("a" to "🦄", "b" to "🍺", "c" to "👍"), emptySet(), viewer = null)
        assertEquals(listOf("👍", "🍺", "🦄"), counts.map { it.emoji })
    }

    @Test fun chipsThatDontFitAreCountedAndTheListenersOwnStays() {
        val counts = listOf("👍", "❤️", "🔥", "😂", "👏", "😮", "🍺", "🌿").map { ChatService.ReactionCount(it, 1, isMine = it == "🌿") }
        assertEquals(counts.take(6) to 0, ChatService.reactionChips(counts.take(6)))
        val (shown, more) = ChatService.reactionChips(counts)
        assertEquals(listOf("👍", "❤️", "🔥", "😂", "🌿"), shown.map { it.emoji })
        assertEquals(3, more)
    }

    @Test fun theMenusRowShowsTheListenersOwn() {
        assertEquals(ChatService.REACTION_EMOJI, ChatService.reactionRow("👍"))
        assertEquals(listOf("👍", "❤️", "🔥", "😂", "👏", "🍺"), ChatService.reactionRow("🍺"))
    }

    /** Every reaction the menu offers is one the server takes. */
    @Test fun theServerTakesEveryReaction() {
        val sql = generateSequence(java.io.File("").absoluteFile) { it.parentFile }
            .map { it.resolve("backend/supabase/sql/043_more_reactions.sql") }.first { it.exists() }.readText()
        (ChatService.REACTION_EMOJI + CHAT_PICKER_EMOJI + "🙏").forEach { assertTrue(it, "'$it'" in sql) }
    }

    @Test fun stateKnowsTheListenersOwn() {
        val state = ChatService.State(reactions = mapOf(7L to byUser))
        assertEquals("🔥", state.myReaction(7L, "a"))
        assertEquals(null, state.myReaction(7L, null))
        assertEquals(null, state.myReaction(8L, "a"))
    }
}
