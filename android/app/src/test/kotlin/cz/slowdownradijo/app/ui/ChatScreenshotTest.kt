package cz.slowdownradijo.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.unit.dp
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.github.takahirom.roborazzi.RobolectricDeviceQualifiers
import com.github.takahirom.roborazzi.captureRoboImage
import cz.slowdownradijo.app.chat.ChatContent
import cz.slowdownradijo.app.chat.ChatHomeSection
import cz.slowdownradijo.app.chat.ChatMessage
import cz.slowdownradijo.app.chat.ChatQuote
import cz.slowdownradijo.app.chat.ChatService
import cz.slowdownradijo.app.chat.ChatTimeline
import cz.slowdownradijo.app.chat.ChatWriter
import cz.slowdownradijo.app.chat.OutgoingChatMessage
import cz.slowdownradijo.app.data.Show
import cz.slowdownradijo.app.l10n.AppLanguage
import cz.slowdownradijo.app.l10n.ProvideAppLanguage
import cz.slowdownradijo.app.profile.ProfileActions
import cz.slowdownradijo.app.ui.components.LocalAnimationsEnabled
import cz.slowdownradijo.app.ui.theme.SlowDownTheme
import cz.slowdownradijo.app.ui.theme.Theme
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.time.Instant

/** The chat (Figma page "Chat"): the home page section, the sheet and joining, on a Pixel 7. */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(qualifiers = RobolectricDeviceQualifiers.Pixel7)
class ChatScreenshotTest {
    @get:Rule val compose = createComposeRule()

    private val now = Instant.parse("2026-11-18T07:04:00Z") // 8:04 in Prague
    private val show = Show(id = "morning-coffee", name = "Morning Coffee", start = "07:00", end = "10:00", hostName = "DJ Pufaz")
    private val shows = mapOf("morning-coffee" to "07:00", "nocni-linka" to "22:00", "weekend-aftertaste" to "20:00")

    private fun msg(id: Long, minutesAgo: Long, name: String, body: String, role: String = "listener", show: String? = "morning-coffee", title: String? = "Morning Coffee") =
        ChatMessage(id, "u-$name", name, role, body, show, title, now.minusSeconds(minutesAgo * 60).toString())

    private val yesterday = listOf(
        msg(1, 12 * 60, "Jaromir99", "Dušičková neděle 👀", show = "weekend-aftertaste", title = "Weekend Aftertaste"),
        msg(2, 11 * 60 + 50, "brancikovac", "Anderson nikdy nezklame 🔥", show = "weekend-aftertaste", title = "Weekend Aftertaste"),
    )
    private val today = listOf(
        msg(3, 50, "nela", "Zdravím z ranní tramvaje 💜"),
        msg(4, 40, "karolina.pivnivila", "Výsadba nové chmelnice není jen tak. Jsou to hromady kořínků jako uschlé mandragory.", role = "supporter"),
        msg(5, 30, "DJ Pufaz", "Díky, že jste s námi. Ještě nekončíme!", role = "dj"),
        msg(6, 20, "nela", "🔥"), msg(7, 20, "marty", "🔥"), msg(8, 19, "tom", "🔥"), msg(9, 19, "jana", "🔥"),
        msg(10, 5, "marty", "Tenhle výběr dneska fakt sedí 🎧"),
    )
    private val pinned = msg(11, 60, "DJ Pufaz", "Dobré ráno! Co dnes posloucháte u kafe? ☕", role = "dj").copy(pinnedAtText = now.minusSeconds(3000).toString())

    private val listener = ChatWriter(signedIn = true, name = "vinylovy_tom", role = "listener", mutedUntil = null, blocked = false)
    private val signedOut = ChatWriter(signedIn = false, name = null, role = "listener", mutedUntil = null, blocked = false)

    private fun capture(name: String, language: AppLanguage = AppLanguage.CS, padded: Boolean = false, content: @Composable () -> Unit) {
        compose.setContent {
            CompositionLocalProvider(LocalAnimationsEnabled provides false) {
                ProvideAppLanguage(language) {
                    SlowDownTheme {
                        Box(Modifier.fillMaxSize().background(Theme.background).then(if (padded) Modifier.padding(20.dp) else Modifier)) { content() }
                    }
                }
            }
        }
        compose.onRoot().captureRoboImage("src/test/screenshots/$name.png")
    }

    @Composable
    private fun sheet(state: ChatService.State, writer: ChatWriter, draft: String = "", replyTarget: ChatMessage? = null, editTarget: ChatMessage? = null) = ChatContent(
        state = state, show = show, writer = writer, draft = draft, onDraft = {}, onSend = { _, _ -> }, onRetry = {},
        onClose = {}, onRules = {}, onSeen = {},
        showLabel = { id, title, _ -> id?.let { ChatTimeline.ShowLabel(shows[it], title ?: it) } },
        modifier = Modifier.fillMaxSize(), now = now,
        viewerId = "u-vinylovy_tom", replyTarget = replyTarget, editTarget = editTarget,
    )

    // Replies (Figma Chat ▸ "Chat 1.4 — Odpovědi na zprávy", R3–R5, H1–H2)

    private val mine = msg(12, 4, "vinylovy_tom", "Tenhle groove jede 🔥")
    private val replies = listOf(
        msg(13, 3, "marty", "Taky sázíme, u nás na zahradě to trvalo tři roky 😅").withQuote(ChatQuote.of(today[1])),
        mine,
        msg(14, 2, "nela", "Jede! Kdo to je? 😍").withQuote(ChatQuote.of(mine)),
        msg(15, 1, "jana", "S tímhle nesouhlasím 🙂").withQuote(ChatQuote(99, "u-x", "x", "listener", null)),
    )

    // Reactions (1.5): chips under messages, the listener's own one tinted; the hold menu's strip.

    private val reactions = mapOf(
        4L to mapOf("u-nela" to "❤️", "u-marty" to "❤️", "u-vinylovy_tom" to "🔥"),
        5L to mapOf("u-nela" to "🙏", "u-jana" to "🙏", "u-tom" to "🙏", "u-marty" to "👏"),
        // More kinds than fit (1.8): the listener's own stays, the rest is "+3".
        10L to mapOf(
            "a" to "👍", "b" to "👍", "c" to "❤️", "d" to "🔥", "e" to "😂", "f" to "👏", "g" to "🎵", "h" to "🙌",
            "u-vinylovy_tom" to "🍺",
        ),
    )

    @Test fun sheetReactions() = capture("chat_sheet_reactions_cs") {
        sheet(ChatService.State(messages = yesterday + today, pinned = pinned, loaded = true, reactions = reactions), listener)
    }

    @Test fun menuReactions() = capture("chat_menu_reactions_cs") {
        cz.slowdownradijo.app.chat.ChatMessageMenu(
            today[1], listOf(cz.slowdownradijo.app.chat.ChatMenuAction.REPLY, cz.slowdownradijo.app.chat.ChatMenuAction.COPY),
            null, now, myReaction = "🔥", onReact = {},
        ) {}
    }

    @Test fun menuAllReactions() = capture("chat_menu_all_reactions_cs") {
        cz.slowdownradijo.app.chat.ChatReactionStrip("🍺", {}, startsOpen = true)
    }

    @Test fun sheetReplying() = capture("chat_sheet_replying_cs") {
        sheet(ChatService.State(messages = yesterday + today, pinned = pinned, loaded = true), listener, draft = "Ty jo, přeju hodně štěstí 🌱", replyTarget = today[1])
    }

    // Editing (1.7): "Upravit" in the hold menu of the listener's own message, the bar above
    // the field with the tick, and "· upraveno" after the time.

    private val edited = mine.copy(body = "Tenhle groove jede 🔥🔥", editedAtText = now.minusSeconds(60).toString())

    @Test fun sheetEditing() = capture("chat_sheet_editing_cs") {
        sheet(ChatService.State(messages = today + mine, pinned = pinned, loaded = true), listener, draft = "Tenhle groove jede 🔥🔥", editTarget = mine)
    }

    @Test fun sheetEdited() = capture("chat_sheet_edited_cs") {
        sheet(ChatService.State(messages = today + edited + replies.first().copy(id = 16, createdAtText = now.toString()).withQuote(ChatQuote.of(edited)), pinned = pinned, loaded = true), listener)
    }

    @Test fun menuOwnEditable() = capture("chat_menu_own_cs") {
        cz.slowdownradijo.app.chat.ChatMessageMenu(
            edited, cz.slowdownradijo.app.chat.ChatMenu.actions(edited, "u-vinylovy_tom", false, false, null, canReply = true, canEdit = true),
            null, now, myReaction = "", onReact = {},
        ) {}
    }

    @Test fun sheetReplies() = capture("chat_sheet_replies_cs") {
        sheet(ChatService.State(messages = today + replies, pinned = pinned, loaded = true), listener)
    }

    @Test fun sheetRepliesEnglish() = capture("chat_sheet_replies_en", AppLanguage.EN) {
        sheet(ChatService.State(messages = today + replies, pinned = pinned, loaded = true), listener)
    }

    @Test fun homeSectionReplies() = capture("chat_home_replies_cs", padded = true) {
        ChatHomeSection(
            ChatService.State(messages = today + replies.take(3), loaded = true, lastSeenId = 14), onOpen = {}, onSeen = {}, now = now,
            viewerId = "u-vinylovy_tom",
        )
    }

    @Test fun homeSection() = capture("chat_home_cs", padded = true) {
        ChatHomeSection(ChatService.State(messages = yesterday + today, loaded = true, lastSeenId = 10), onOpen = {}, onSeen = {}, now = now)
    }

    @Test fun homeSectionQuiet() = capture("chat_home_quiet_cs", padded = true) {
        ChatHomeSection(ChatService.State(messages = yesterday, pinned = pinned, loaded = true, lastSeenId = 2), onOpen = {}, onSeen = {}, now = now)
    }

    @Test fun sheetSignedIn() = capture("chat_sheet_cs") {
        sheet(ChatService.State(messages = yesterday + today, pinned = pinned, loaded = true), listener)
    }

    @Test fun sheetSignedOutEnglish() = capture("chat_sheet_signed_out_en", AppLanguage.EN) {
        sheet(ChatService.State(messages = yesterday + today, pinned = pinned, loaded = true), signedOut, draft = "This groove is on 🔥")
    }

    @Test fun sheetQuietToday() = capture("chat_sheet_quiet_cs") {
        sheet(ChatService.State(messages = yesterday, loaded = true), listener)
    }

    @Test fun sheetFirstMessageSent() = capture("chat_sheet_sent_cs") {
        sheet(
            ChatService.State(
                messages = yesterday, loaded = true,
                outgoing = listOf(
                    OutgoingChatMessage(id = "a", body = "Dobré ráno 👋", createdAt = now),
                    OutgoingChatMessage(id = "b", body = "Co to teď hrálo?", createdAt = now, failed = true),
                ),
                outgoingShow = "morning-coffee" to "Morning Coffee",
            ),
            listener,
        )
    }

    @Test fun sheetMuted() = capture("chat_sheet_muted_cs") {
        sheet(ChatService.State(messages = yesterday + today, loaded = true), listener.copy(mutedUntil = now.plusSeconds(24 * 3600)))
    }

    @Test fun menuListener() = capture("chat_menu_listener_cs") {
        cz.slowdownradijo.app.chat.ChatMessageMenu(
            yesterday[1], cz.slowdownradijo.app.chat.ChatMenu.actions(yesterday[1], "me", false, false, null), null, now,
        ) {}
    }

    @Test fun menuModeratorMuted() = capture("chat_menu_moderator_cs") {
        val status = ChatService.UserStatus(mutedUntilText = now.plusSeconds(17 * 3600 + 120).toString(), mutedBy = "DJ Pufaz")
        cz.slowdownradijo.app.chat.ChatMessageMenu(
            yesterday[1], cz.slowdownradijo.app.chat.ChatMenu.actions(yesterday[1], "dj", true, false, status), status, now,
        ) {}
    }

    @Test fun muteDuration() = capture("chat_mute_cs") {
        cz.slowdownradijo.app.chat.ChatMuteContent("brancikovac", onMute = {}, onCancel = {})
    }

    @Test fun blockConfirm() = capture("chat_block_cs") {
        cz.slowdownradijo.app.chat.ChatBlockContent("brancikovac", onBlock = {}, onCancel = {})
    }

    @Test fun inviteSignedOut() = capture("chat_invite_cs") {
        cz.slowdownradijo.app.chat.HostInviteContent(
            cz.slowdownradijo.app.chat.InvitePhase.Ready(ChatService.InviteInfo("DJ Pufaz", "2026-11-24T22:59:00Z"), linking = false),
            busy = false, actions = ProfileActions(), onOpenChat = {}, onClose = {},
        )
    }

    @Test fun inviteDone() = capture("chat_invite_done_cs") {
        cz.slowdownradijo.app.chat.HostInviteContent(cz.slowdownradijo.app.chat.InvitePhase.Done("DJ Pufaz"), false, ProfileActions(), {}, {})
    }

    @Test fun inviteInvalid() = capture("chat_invite_invalid_cs") {
        cz.slowdownradijo.app.chat.HostInviteContent(cz.slowdownradijo.app.chat.InvitePhase.Invalid(false), false, ProfileActions(), {}, {})
    }

    @Test fun nicknameFirstMessage() = capture("chat_nickname_first_cs") {
        cz.slowdownradijo.app.chat.NicknameFirstStep(ProfileActions(), registered = false, onSaved = {}, onSignIn = {},
            initial = "vinylovy_tom", initialStatus = cz.slowdownradijo.app.profile.NicknameStatus.OK)
    }

    @Test fun signInExisting() = capture("chat_sign_in_existing_cs") {
        cz.slowdownradijo.app.chat.SignInExisting(busy = false, actions = ProfileActions(), onBack = {}, onRules = {})
    }

    @Test fun sheetAnonymousWriter() = capture("chat_sheet_anonymous_cs") {
        sheet(ChatService.State(messages = yesterday + today, loaded = true), signedOut.copy(name = "vinylovy_tom"))
    }

}
