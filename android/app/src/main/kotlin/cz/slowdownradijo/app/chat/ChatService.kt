package cz.slowdownradijo.app.chat

import android.content.SharedPreferences
import cz.slowdownradijo.app.account.AccountError
import cz.slowdownradijo.app.account.AccountService
import cz.slowdownradijo.app.data.Show
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.postgrest.query.Order
import io.github.jan.supabase.realtime.PostgresAction
import io.github.jan.supabase.realtime.RealtimeChannel
import io.github.jan.supabase.realtime.channel
import io.github.jan.supabase.realtime.decodeRecord
import io.github.jan.supabase.realtime.postgresChangeFlow
import io.github.jan.supabase.realtime.realtime
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.drop
import kotlinx.coroutines.flow.launchIn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.launch
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.longOrNull
import kotlinx.serialization.json.put
import java.time.Duration
import java.time.Instant

/**
 * The listeners' chat, as `ChatService.swift`: one stream for the whole radio, read
 * by anyone, written by signed-in listeners. Loads the last week, then follows
 * `chat_messages` over Realtime while the app is in the foreground ([resume] /
 * [pause] from `MainActivity`).
 */
class ChatService(
    private val supabase: SupabaseClient,
    private val account: AccountService,
    private val prefs: SharedPreferences,
    private val scope: CoroutineScope,
) {
    data class State(
        /** Oldest first. */
        val messages: List<ChatMessage> = emptyList(),
        val outgoing: List<OutgoingChatMessage> = emptyList(),
        /** The show the listener's unsent messages go under (id, title). */
        val outgoingShow: Pair<String?, String?> = null to null,
        val pinned: ChatMessage? = null,
        val hidden: Set<String> = emptySet(),
        val loaded: Boolean = false,
        val loadFailed: Boolean = false,
        /** The newest message seen on the home page or in the chat (the ticker plays from here). */
        val lastSeenId: Long = 0,
        /** A message the chat should open on, highlighted (a reply to the listener tapped on the home page). */
        val focusMessageId: Long? = null,
        /** Reactions (1.5, `031_chat_reactions.sql`): message id → user id → emoji. */
        val reactions: Map<Long, Map<String, String>> = emptyMap(),
        /** Síň slávy (1.7): the winners' cards of the last 45 days, oldest first. */
        val announcements: List<cz.slowdownradijo.app.hof.HofAnnouncement> = emptyList(),
        /** The badge next to each winner's name: user id → the title they hold now. */
        val badges: Map<String, cz.slowdownradijo.app.hof.HofBadge> = emptyMap(),
        /** The card the chat should open on (tapped on the home page). */
        val focusAnnouncement: String? = null,
    ) {
        /** The chips under a message, hidden listeners left out. */
        fun reactionCounts(messageId: Long, viewer: String?): List<ReactionCount> =
            ChatService.reactionCounts(reactions[messageId].orEmpty(), hidden, viewer)

        fun myReaction(messageId: Long, viewer: String?): String? = viewer?.let { reactions[messageId]?.get(it) }

        val visibleMessages: List<ChatMessage> get() = messages.filter { it.userId == null || it.userId !in hidden }
    }

    private val _state = MutableStateFlow(State(lastSeenId = prefs.getLong(LAST_SEEN_KEY, 0)))
    val state: StateFlow<State> = _state.asStateFlow()

    private var channel: RealtimeChannel? = null
    private var channelCount = 0
    private var listenJob: Job? = null
    private var reactionJob: Job? = null
    private var started = false

    fun start() {
        if (started) return
        started = true
        // Signing in or out changes whose messages are hidden.
        account.state.map { it is AccountService.State.SignedIn }.distinctUntilChanged().drop(1)
            .onEach { refreshHidden() }.launchIn(scope)
    }

    fun resume() {
        start()
        scope.launch {
            reload()
            subscribe()
            refreshHidden()
        }
    }

    fun pause() {
        listenJob?.cancel()
        listenJob = null
        reactionJob?.cancel()
        reactionJob = null
        val old = channel ?: return
        channel = null
        scope.launch {
            runCatching { old.unsubscribe() }
            runCatching { supabase.realtime.removeChannel(old) }
        }
    }

    suspend fun reload() {
        val since = Instant.now().minus(Duration.ofDays(HISTORY_DAYS))
        try {
            val recent = supabase.postgrest.from("chat_messages").select {
                filter { gte("created_at", since.toString()) }
                order("created_at", Order.DESCENDING)
                limit(HISTORY_LIMIT)
            }.decodeList<ChatMessage>()
            val pins = supabase.postgrest.from("chat_messages").select {
                filter { filterNot("pinned_at", io.github.jan.supabase.postgrest.query.filter.FilterOperator.IS, "null") }
                order("pinned_at", Order.DESCENDING)
                limit(1)
            }.decodeList<ChatMessage>()
            val oldest = recent.lastOrNull()?.id
            // A failure here leaves the messages without reactions rather than failing the load.
            val reactionRows = if (oldest == null) emptyList() else runCatching {
                supabase.postgrest.from("chat_reactions").select(io.github.jan.supabase.postgrest.query.Columns.list("message_id", "user_id", "emoji")) {
                    filter { gte("message_id", oldest) }
                    limit(2000)
                }.decodeList<ReactionRow>()
            }.getOrNull()
            _state.value = _state.value.copy(
                reactions = reactionRows?.groupBy { it.messageId }?.mapValues { (_, rows) -> rows.associate { it.userId to it.emoji } }
                    ?: _state.value.reactions,
                messages = recent.reversed(),
                pinned = pins.firstOrNull()?.takeUnless { it.isDeleted },
                loaded = true,
                loadFailed = false,
            )
            loadHallOfFame()
            val newest = _state.value.messages.lastOrNull()
            // First time: nothing is "new" yet, no ticker to play.
            if (_state.value.lastSeenId == 0L && newest != null) setLastSeen(newest.id)
        } catch (e: Exception) {
            if (!_state.value.loaded) _state.value = _state.value.copy(loadFailed = true)
        }
    }

    /** The Síň slávy cards and badges; a server without them (or offline) keeps what there was. */
    private suspend fun loadHallOfFame() {
        runCatching { cz.slowdownradijo.app.hof.HallOfFameService.recentAnnouncements(supabase) }.getOrNull()?.let {
            _state.value = _state.value.copy(announcements = it.sortedBy { card -> card.announcedAt })
        }
        runCatching { cz.slowdownradijo.app.hof.HallOfFameService.currentBadges(supabase) }.getOrNull()?.let {
            _state.value = _state.value.copy(badges = it)
        }
    }

    private suspend fun subscribe() {
        if (channel != null) return
        // A name of its own each time: `channel()` hands back one that is still
        // leaving after pause(), and listening on a joined one throws.
        channelCount += 1
        val channel = supabase.channel("chat-messages-$channelCount")
        this.channel = channel
        val changes = channel.postgresChangeFlow<PostgresAction>(schema = "public") { table = "chat_messages" }
        val reactionChanges = channel.postgresChangeFlow<PostgresAction>(schema = "public") { table = "chat_reactions" }
        reactionJob = reactionChanges.onEach { action ->
            when (action) {
                is PostgresAction.Insert -> applyReaction(action.record, removed = false)
                is PostgresAction.Update -> applyReaction(action.record, removed = false)
                is PostgresAction.Delete -> applyReaction(action.oldRecord, removed = true)
                else -> Unit
            }
        }.launchIn(scope)
        listenJob = changes.onEach { action ->
            when (action) {
                is PostgresAction.Insert -> runCatching { action.decodeRecord<ChatMessage>() }.getOrNull()?.let(::upsert)
                is PostgresAction.Update -> runCatching { action.decodeRecord<ChatMessage>() }.getOrNull()?.let(::upsert)
                is PostgresAction.Delete -> action.oldRecord["id"]?.jsonPrimitive?.longOrNull?.let { id ->
                    _state.value = _state.value.copy(
                        messages = _state.value.messages.filterNot { it.id == id },
                        reactions = _state.value.reactions - id,
                    )
                }
                else -> Unit
            }
        }.launchIn(scope)
        runCatching { channel.subscribe() }.onFailure {
            // Paused (and maybe resumed) meanwhile: the listeners are another channel's.
            if (this.channel !== channel) return@onFailure
            listenJob?.cancel()
            listenJob = null
            reactionJob?.cancel()
            reactionJob = null
            this.channel = null
        }
    }

    private fun upsert(message: ChatMessage) {
        val s = _state.value
        val list = s.messages.toMutableList()
        val index = list.indexOfFirst { it.id == message.id }
        if (index >= 0) list[index] = message
        else {
            val at = list.indexOfFirst { it.createdAt > message.createdAt }.let { if (it < 0) list.size else it }
            list.add(at, message)
        }
        val pinned = when {
            message.pinnedAt != null && !message.isDeleted &&
                (s.pinned == null || message.pinnedAt!! >= (s.pinned.pinnedAt ?: Instant.EPOCH)) -> message
            s.pinned?.id == message.id && (message.pinnedAt == null || message.isDeleted) -> null
            else -> s.pinned
        }
        _state.value = s.copy(messages = list, pinned = pinned)
    }

    // Seen

    fun markSeen() {
        _state.value.messages.lastOrNull()?.let { markSeen(it.id) }
    }

    fun markSeen(upTo: Long) {
        if (upTo > _state.value.lastSeenId) setLastSeen(upTo)
    }

    private fun setLastSeen(id: Long) {
        _state.value = _state.value.copy(lastSeenId = id)
        prefs.edit().putLong(LAST_SEEN_KEY, id).apply()
    }

    // Hidden listeners

    suspend fun refreshHidden() {
        if (account.state.value !is AccountService.State.SignedIn) {
            _state.value = _state.value.copy(hidden = emptySet())
            return
        }
        runCatching { account.hiddenUsers() }.getOrNull()?.let { users ->
            _state.value = _state.value.copy(hidden = users.map { it.userId }.toSet())
        }
    }

    // Sending

    /**
     * Sends [rawBody] under the show on air (the app knows the programme; the server
     * only checks it). Shows "sending…" at once; on failure the message stays with
     * "Zkusit znovu", except for errors the listener must act on (muted, no
     * nickname), which are thrown.
     */
    suspend fun send(rawBody: String, show: Show?, replyTo: ChatMessage? = null) {
        val body = rawBody.trim().take(500)
        if (body.isEmpty()) return
        val pending = OutgoingChatMessage(body = body, createdAt = Instant.now(), replyTo = replyTo?.let(ChatQuote::of))
        _state.value = _state.value.copy(
            outgoing = _state.value.outgoing + pending,
            outgoingShow = show?.id to show?.displayTitle,
        )
        deliver(pending.id)
    }

    suspend fun retry(id: String) {
        updateOutgoing(id) { it.copy(failed = false) }
        deliver(id)
    }

    private fun updateOutgoing(id: String, change: (OutgoingChatMessage) -> OutgoingChatMessage) {
        _state.value = _state.value.copy(outgoing = _state.value.outgoing.map { if (it.id == id) change(it) else it })
    }

    private fun removeOutgoing(id: String) {
        _state.value = _state.value.copy(outgoing = _state.value.outgoing.filterNot { it.id == id })
    }

    private suspend fun deliver(id: String) {
        val pending = _state.value.outgoing.firstOrNull { it.id == id } ?: return
        val (showId, showTitle) = _state.value.outgoingShow
        try {
            val message = supabase.postgrest.rpc(
                "send_chat_message",
                buildJsonObject {
                    put("p_body", pending.body)
                    put("p_show_id", showId)
                    put("p_show_title", showTitle)
                    // Only for a reply: a server without 030 still takes ordinary messages.
                    pending.replyTo?.let { put("p_reply_to", it.id) }
                },
            ).decodeAs<ChatMessage>()
            removeOutgoing(id)
            upsert(message)
            markSeen(message.id)
        } catch (e: Exception) {
            val error = AccountError.from(e)
            when (error) {
                is AccountError.Muted, AccountError.Blocked, AccountError.NicknameRequired, AccountError.NotSignedIn,
                AccountError.AccountRequired, AccountError.MessageInvalid,
                AccountError.DuplicateMessage, AccountError.LinksNeedAccount, AccountError.ReplyUnavailable -> {
                    removeOutgoing(id)
                    if (error is AccountError.Muted || error == AccountError.Blocked) account.refresh()
                }
                else -> updateOutgoing(id) { it.copy(failed = true) }
            }
            throw error
        }
    }

    // Reactions (1.5)

    private fun setReaction(messageId: Long, userId: String, emoji: String?) {
        val all = _state.value.reactions
        val forMessage = all[messageId].orEmpty().let { if (emoji == null) it - userId else it + (userId to emoji) }
        _state.value = _state.value.copy(reactions = if (forMessage.isEmpty()) all - messageId else all + (messageId to forMessage))
    }

    private fun applyReaction(record: kotlinx.serialization.json.JsonObject, removed: Boolean) {
        val id = record["message_id"]?.jsonPrimitive?.longOrNull ?: return
        val user = record["user_id"]?.jsonPrimitive?.contentOrNull ?: return
        val emoji = record["emoji"]?.jsonPrimitive?.contentOrNull
        if (removed) {
            // A swap arrives as an update; a delete only takes back the same emoji.
            if (emoji != null && _state.value.reactions[id]?.get(user) != emoji) return
            setReaction(id, user, null)
        } else if (emoji != null) {
            setReaction(id, user, emoji)
        }
    }

    /**
     * Picks [emoji] (or takes it back, when it's already the listener's). Shows the
     * change at once and puts it back if the server says no.
     */
    suspend fun toggleReaction(emoji: String, message: ChatMessage) {
        val viewer = account.me?.userId ?: throw AccountError.NotSignedIn
        val before = _state.value.myReaction(message.id, viewer)
        setReaction(message.id, viewer, if (before == emoji) null else emoji)
        try {
            val result = supabase.postgrest.rpc(
                "toggle_chat_reaction",
                buildJsonObject {
                    put("p_message_id", message.id)
                    put("p_emoji", emoji)
                },
            ).decodeAsOrNull<String>()
            setReaction(message.id, viewer, result)
        } catch (e: Exception) {
            setReaction(message.id, viewer, before)
            throw AccountError.from(e)
        }
    }

    @kotlinx.serialization.Serializable
    data class ReactionName(
        @kotlinx.serialization.SerialName("user_id") val userId: String,
        val name: String? = null,
        val emoji: String,
    )

    /** Who reacted, for holding a chip (current names, newest first). */
    suspend fun reactionNames(message: ChatMessage): List<ReactionName> =
        call("chat_reaction_names", buildJsonObject { put("p_message_id", message.id) })
            .decodeList<ReactionName>().filterNot { it.userId in _state.value.hidden }

    // Moderation and reports (phase 5)

    /** What a moderator sees about an author ("Ztlumený do zítra 8:04 · ztlumil DJ Pufaz"). */
    @kotlinx.serialization.Serializable
    data class UserStatus(
        @kotlinx.serialization.SerialName("muted_until") val mutedUntilText: String? = null,
        val blocked: Boolean = false,
        @kotlinx.serialization.SerialName("muted_by") val mutedBy: String? = null,
    ) {
        val mutedUntil: Instant? get() = mutedUntilText?.let(ChatMessage::parse)
        val isMuted: Boolean get() = blocked || (mutedUntil?.isAfter(Instant.now()) ?: false)
    }

    /** A DJ invite before it is claimed (`host_invite_info`, 021). */
    @kotlinx.serialization.Serializable
    data class InviteInfo(
        @kotlinx.serialization.SerialName("host_name") val hostName: String,
        @kotlinx.serialization.SerialName("expires_at") val expiresAtText: String? = null,
    ) {
        val expiresAt: Instant? get() = expiresAtText?.let(ChatMessage::parse)
    }

    private suspend fun call(function: String, params: kotlinx.serialization.json.JsonObject = buildJsonObject {}) = try {
        supabase.postgrest.rpc(function, params)
    } catch (e: Exception) {
        throw AccountError.from(e)
    }

    private fun replace(id: Long, change: (ChatMessage) -> ChatMessage) {
        _state.value = _state.value.copy(messages = _state.value.messages.map { if (it.id == id) change(it) else it })
    }

    suspend fun report(message: ChatMessage) {
        call("report_chat_message", buildJsonObject { put("p_message_id", message.id) })
    }

    suspend fun hide(userId: String) {
        call("hide_chat_user", buildJsonObject { put("p_user", userId) })
        _state.value = _state.value.copy(hidden = _state.value.hidden + userId)
    }

    suspend fun unhide(userId: String) {
        call("unhide_chat_user", buildJsonObject { put("p_user", userId) })
        _state.value = _state.value.copy(hidden = _state.value.hidden - userId)
    }

    suspend fun delete(message: ChatMessage) {
        call("delete_chat_message", buildJsonObject { put("p_message_id", message.id) })
        replace(message.id) { it.copy(body = null, deletedAtText = Instant.now().toString(), pinnedAtText = null) }
        if (_state.value.pinned?.id == message.id) _state.value = _state.value.copy(pinned = null)
        updateQuotes(message.id, null)
    }

    /**
     * Changes the text of the listener's own message (1.7), within 15 minutes of sending
     * it. The new text shows at once; Realtime brings it to everyone else, quotes included.
     */
    suspend fun edit(message: ChatMessage, rawBody: String) {
        val body = rawBody.trim().take(500)
        if (body.isEmpty() || body == message.body) return
        val updated = try {
            supabase.postgrest.rpc(
                "edit_chat_message",
                buildJsonObject {
                    put("p_message_id", message.id)
                    put("p_body", body)
                },
            ).decodeAs<ChatMessage>()
        } catch (e: Exception) {
            val error = AccountError.from(e)
            if (error is AccountError.Muted || error == AccountError.Blocked) account.refresh()
            throw error
        }
        upsert(updated)
        updateQuotes(updated.id, updated.body)
    }

    /** The server updates replies' quotes itself (Realtime brings them); this only shows a moderator's change at once. */
    private fun updateQuotes(id: Long, body: String?) {
        _state.value = _state.value.copy(
            messages = _state.value.messages.map { if (it.replyToId == id) it.copy(replyToBody = body?.take(140)) else it },
        )
    }

    /** The chat opens on [id] (a reply to the listener tapped on the home page). */
    fun requestFocus(id: Long?) {
        _state.value = _state.value.copy(focusMessageId = id)
    }

    fun consumeFocus(): Long? = _state.value.focusMessageId.also {
        if (it != null) _state.value = _state.value.copy(focusMessageId = null)
    }

    /** The chat opens on a Síň slávy card (its row key), tapped on the home page. */
    fun requestAnnouncementFocus(key: String?) {
        _state.value = _state.value.copy(focusAnnouncement = key)
    }

    fun consumeAnnouncementFocus(): String? = _state.value.focusAnnouncement.also {
        if (it != null) _state.value = _state.value.copy(focusAnnouncement = null)
    }

    /** "Vrátit" within 10 minutes of deleting. */
    suspend fun restore(message: ChatMessage) {
        call("restore_chat_message", buildJsonObject { put("p_message_id", message.id) })
        replace(message.id) { message }
        if (message.pinnedAtText != null && _state.value.pinned == null) _state.value = _state.value.copy(pinned = message)
        updateQuotes(message.id, message.body)
    }

    suspend fun pin(message: ChatMessage) {
        call("pin_chat_message", buildJsonObject { put("p_message_id", message.id) })
        val pinnedAt = Instant.now().toString()
        _state.value.pinned?.let { old -> if (old.id != message.id) replace(old.id) { it.copy(pinnedAtText = null) } }
        val updated = message.copy(pinnedAtText = pinnedAt)
        replace(message.id) { updated }
        _state.value = _state.value.copy(pinned = updated)
    }

    suspend fun unpin() {
        call("unpin_chat_message")
        _state.value.pinned?.let { old -> replace(old.id) { it.copy(pinnedAtText = null) } }
        _state.value = _state.value.copy(pinned = null)
    }

    /** Mutes for 60, 1440 or 10080 minutes; returns when it ends. */
    suspend fun mute(userId: String, minutes: Int, message: ChatMessage?): Instant? {
        val result = call("mute_chat_user", buildJsonObject {
            put("p_user", userId)
            put("p_minutes", minutes)
            put("p_message_id", message?.id)
        })
        return runCatching { result.decodeAs<String>() }.getOrNull()?.let(ChatMessage::parse)
    }

    suspend fun unmute(userId: String) {
        call("unmute_chat_user", buildJsonObject { put("p_user", userId) })
    }

    suspend fun block(userId: String, message: ChatMessage?) {
        call("block_chat_user", buildJsonObject {
            put("p_user", userId)
            put("p_message_id", message?.id)
        })
    }

    suspend fun status(userId: String): UserStatus =
        call("chat_user_status", buildJsonObject { put("p_user", userId) }).decodeAs()

    /** Null for an unknown, used or expired code. */
    suspend fun inviteInfo(code: String): InviteInfo? =
        call("host_invite_info", buildJsonObject { put("p_code", code) }).decodeAsOrNull()

    // Opening from elsewhere

    private val _openRequests = MutableStateFlow(0)
    /** Grows when something (the DJ invite) asks to open the chat sheet. */
    val openRequests: StateFlow<Int> = _openRequests.asStateFlow()
    fun requestOpen() {
        _openRequests.value += 1
    }

    private val _pendingInvite = MutableStateFlow<String?>(null)
    /** The code of a DJ invite link the app was opened with. */
    val pendingInvite: StateFlow<String?> = _pendingInvite.asStateFlow()
    fun clearInvite() {
        _pendingInvite.value = null
    }

    /** Takes a DJ invite link; false for any other link. */
    fun handleInvite(url: String?): Boolean {
        val code = inviteCode(url) ?: return false
        _pendingInvite.value = code
        return true
    }

    /** Screenshot tests. */
    internal fun preview(state: State) {
        _state.value = state
    }

    /** One chip under a message: "🔥 3", highlighted when it's the listener's. */
    data class ReactionCount(val emoji: String, val count: Int, val isMine: Boolean)

    @kotlinx.serialization.Serializable
    private data class ReactionRow(
        @kotlinx.serialization.SerialName("message_id") val messageId: Long,
        @kotlinx.serialization.SerialName("user_id") val userId: String,
        val emoji: String,
    )

    companion object {
        /**
         * The reactions at hand in a message's menu; the rest of [CHAT_PICKER_EMOJI] is behind its
         * "+" (1.8). The server takes the same ones (`043_more_reactions.sql`).
         */
        val REACTION_EMOJI = listOf("👍", "❤️", "🔥", "😂", "👏", "😮")

        /** The most chips under a message; the others are counted in "+3". */
        const val REACTION_CHIPS = 6

        fun reactionCounts(byUser: Map<String, String>, hidden: Set<String>, viewer: String?): List<ReactionCount> {
            val counts = byUser.filterKeys { it !in hidden }.values.groupingBy { it }.eachCount()
            val mine = viewer?.let { byUser[it] }
            // The most used first, then in the menu's order. One this version doesn't know (from a
            // newer app) still counts, last of its equals.
            val order = (REACTION_EMOJI + CHAT_PICKER_EMOJI).distinct()
            fun place(emoji: String) = order.indexOf(emoji).let { if (it < 0) order.size else it }
            return counts.map { (emoji, count) -> ReactionCount(emoji, count, mine == emoji) }
                .sortedWith(compareByDescending<ReactionCount> { it.count }.thenBy { place(it.emoji) }.thenBy { it.emoji })
        }

        /**
         * The chips that fit under a message and how many kinds are left out. The listener's own
         * one is always among them.
         */
        fun reactionChips(counts: List<ReactionCount>): Pair<List<ReactionCount>, Int> {
            if (counts.size <= REACTION_CHIPS) return counts to 0
            val first = counts.take(REACTION_CHIPS - 1)
            val mine = counts.firstOrNull { it.isMine }
            val shown = if (mine != null && mine !in first) first.dropLast(1) + mine else first
            return shown to counts.size - shown.size
        }

        /**
         * The menu's row: the usual six, the last one giving way to the listener's own when that
         * came from "+".
         */
        fun reactionRow(mine: String?): List<String> =
            if (mine == null || mine in REACTION_EMOJI) REACTION_EMOJI else REACTION_EMOJI.dropLast(1) + mine

        const val HISTORY_DAYS = 7L
        const val HISTORY_LIMIT = 300L
        private const val LAST_SEEN_KEY = "lastSeenId"
        private val codePattern = Regex("^[0-9a-f]{6,64}$")

        /** `https://slowdownradijo.cz/dj/<code>` or `slowdownradijo://dj/<code>`. */
        fun inviteCode(url: String?): String? {
            val uri = runCatching { java.net.URI(url ?: return null) }.getOrNull() ?: return null
            val segments = (uri.path ?: "").split('/').filter { it.isNotEmpty() }
            val code = when {
                uri.scheme == "slowdownradijo" && uri.host == "dj" -> segments.firstOrNull()
                uri.scheme in setOf("https", "http") && uri.host in setOf("slowdownradijo.cz", "www.slowdownradijo.cz") &&
                    segments.firstOrNull() == "dj" -> segments.getOrNull(1)
                else -> null
            }?.lowercase() ?: return null
            return code.takeIf { codePattern.matches(it) }
        }
    }
}
