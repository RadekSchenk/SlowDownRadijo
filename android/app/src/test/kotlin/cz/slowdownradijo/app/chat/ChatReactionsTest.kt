package cz.slowdownradijo.app.chat

import org.junit.Assert.assertEquals
import org.junit.Test

class ChatReactionsTest {
    private val byUser = mapOf("a" to "🔥", "b" to "🔥", "c" to "❤️", "spam" to "😂")

    @Test fun countsInTheAppsOrderWithoutHiddenListeners() {
        val counts = ChatService.reactionCounts(byUser, hidden = setOf("spam"), viewer = "c")
        assertEquals(
            listOf(ChatService.ReactionCount("❤️", 1, isMine = true), ChatService.ReactionCount("🔥", 2, isMine = false)),
            counts,
        )
    }

    @Test fun noReactionsNoChips() {
        assertEquals(emptyList<ChatService.ReactionCount>(), ChatService.reactionCounts(emptyMap(), emptySet(), viewer = null))
    }

    @Test fun stateKnowsTheListenersOwn() {
        val state = ChatService.State(reactions = mapOf(7L to byUser))
        assertEquals("🔥", state.myReaction(7L, "a"))
        assertEquals(null, state.myReaction(7L, null))
        assertEquals(null, state.myReaction(8L, "a"))
    }
}
