package cz.slowdownradijo.app.chat

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.foundation.layout.width
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.automirrored.rounded.VolumeOff
import androidx.compose.material.icons.automirrored.rounded.VolumeUp
import androidx.compose.material.icons.outlined.Edit
import androidx.compose.material.icons.outlined.Flag
import androidx.compose.material.icons.outlined.VisibilityOff
import androidx.compose.material.icons.rounded.Block
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.PushPin
import androidx.compose.material.icons.rounded.ErrorOutline
import androidx.compose.material.icons.rounded.CheckCircleOutline
import androidx.compose.material.icons.rounded.Keyboard
import androidx.compose.material.icons.rounded.SentimentSatisfied
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import cz.slowdownradijo.app.ui.components.Motion
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.account.AccountError
import cz.slowdownradijo.app.account.AccountService
import cz.slowdownradijo.app.app
import cz.slowdownradijo.app.analytics.AnalyticsEvent
import cz.slowdownradijo.app.data.ScheduleStore
import cz.slowdownradijo.app.data.ScheduleStore.Companion.STATION_ZONE
import cz.slowdownradijo.app.data.Show
import cz.slowdownradijo.app.l10n.L10nLogic
import cz.slowdownradijo.app.l10n.LocalAppLanguage
import cz.slowdownradijo.app.profile.ChatRulesScreen
import cz.slowdownradijo.app.profile.EmailSignInScreen
import cz.slowdownradijo.app.profile.MutedBanner
import cz.slowdownradijo.app.profile.asNicknameStatus
import cz.slowdownradijo.app.profile.ProfileActions
import cz.slowdownradijo.app.profile.ProfileHeading
import cz.slowdownradijo.app.profile.SignInButtons
import cz.slowdownradijo.app.profile.signInActions
import cz.slowdownradijo.app.ui.components.ToastCenter
import cz.slowdownradijo.app.ui.theme.Theme
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.launch
import java.time.Instant
import cz.slowdownradijo.app.ui.theme.contentColumn

/** What the composer may do (Figma B, G, L3). */
data class ChatWriter(
    val signedIn: Boolean,
    val name: String?,
    val role: String,
    val mutedUntil: Instant?,
    val blocked: Boolean,
) {
    val canWrite: Boolean get() = !blocked && mutedUntil == null
    /** Has a name to write under: registered or writing without an account. */
    val hasName: Boolean get() = name != null

    companion object {
        fun of(state: AccountService.State, now: Instant): ChatWriter {
            val me = when (state) {
                is AccountService.State.SignedIn -> state.me
                is AccountService.State.Anonymous -> state.me
                else -> null
            }
            return ChatWriter(
                signedIn = state is AccountService.State.SignedIn,
                name = me?.chatName,
                role = me?.role ?: "listener",
                mutedUntil = me?.mutedUntil?.takeIf { it > now },
                blocked = me?.blocked == true,
            )
        }
    }
}

/**
 * The chat sheet's content (Figma "Chat sheet", B–G, K, L3), as `ChatSheetView.swift`:
 * header with the show on air, the pinned message, the stream with its dividers, and
 * the composer (quick emoji, the field, send), or the muted banner.
 */
@Composable
fun ChatContent(
    state: ChatService.State,
    show: Show?,
    writer: ChatWriter,
    draft: String,
    onDraft: (String) -> Unit,
    onSend: (text: String, clearsDraft: Boolean) -> Unit,
    onRetry: (String) -> Unit,
    onClose: () -> Unit,
    onRules: () -> Unit,
    onSeen: () -> Unit,
    showLabel: (showId: String?, title: String?, at: Instant) -> ChatTimeline.ShowLabel?,
    modifier: Modifier = Modifier,
    now: Instant = Instant.now(),
    focusRequester: FocusRequester = remember { FocusRequester() },
    initialEmojiOpen: Boolean = false,
    onLongPress: (ChatMessage) -> Unit = {},
    /** The listener's user id: "Ty" in quotes of their messages. */
    viewerId: String? = null,
    /** The message being answered (Figma R3): the bar above the field. */
    replyTarget: ChatMessage? = null,
    /** Start answering (`source`: swipe, menu, accessibility). */
    onReply: (message: ChatMessage, source: String) -> Unit = { _, _ -> },
    onCancelReply: () -> Unit = {},
    /** The listener's own message being changed (1.7): "Upravuješ zprávu" above the field. */
    editTarget: ChatMessage? = null,
    /** Start editing (the accessibility action; the menu goes through [onLongPress]). */
    onEdit: (ChatMessage) -> Unit = {},
    onCancelEdit: () -> Unit = {},
    /** Open on this message, highlighted (a reply to the listener tapped on the home page). */
    initialFocusId: Long? = null,
    /** A reaction picked from a chip under a message (1.5). */
    onReact: (emoji: String, message: ChatMessage) -> Unit = { _, _ -> },
    /** Holding a chip: who reacted. */
    onReactionNames: (ChatMessage) -> Unit = {},
    /** Síň slávy (1.7): a badge next to a name tapped (user id, name, badge). */
    onBadge: (userId: String, name: String, badge: cz.slowdownradijo.app.hof.HofBadge) -> Unit = { _, _, _ -> },
    /** A winner's card: save the story. */
    onSaveStory: (cz.slowdownradijo.app.hof.HofAward) -> Unit = {},
    onOpenHallOfFame: () -> Unit = {},
    /** Open on this Síň slávy card (its row key). */
    initialFocusKey: String? = null,
) {
    val words = chatWords()
    val rows = ChatTimeline.rows(state.messages, words, state.outgoing, state.outgoingShow, state.hidden, now, STATION_ZONE, state.announcements, showLabel)
    var emojiOpen by remember { mutableStateOf(initialEmojiOpen) }
    val focusManager = LocalFocusManager.current
    fun quote(message: ChatMessage) = message.replyTo?.display(viewerId, state.hidden)

    Column(modifier.fillMaxWidth().background(Theme.statsCard)) {
        // Header
        Row(Modifier.fillMaxWidth().padding(start = 20.dp, end = 20.dp, top = Theme.Spacing.sm, bottom = 14.dp), verticalAlignment = Alignment.Top) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(stringResource(R.string.chatTitle), style = Theme.Typography.Heading.hero, color = Theme.textPrimary)
                if (show != null) {
                    Text(listOfNotNull(show.displayTitle, show.hostName).joinToString(" · "), style = Theme.Typography.Copy.label, color = Theme.mutedText, maxLines = 1)
                }
            }
            Box(
                Modifier.size(32.dp).background(Theme.statsCardRaised, CircleShape).clickable(onClick = onClose),
                contentAlignment = Alignment.Center,
            ) {
                Icon(Icons.Rounded.Close, contentDescription = stringResource(R.string.chatClose), tint = Theme.textPrimary, modifier = Modifier.size(18.dp))
            }
        }
        HorizontalDivider(color = Theme.statsCardRaised)
        state.pinned?.let {
            // Holding the bar opens the same menu as the message (unpin for moderators).
            ChatPinnedBar(it, onLongPress = { onLongPress(it) })
            HorizontalDivider(color = Theme.statsCardRaised)
        }

        // Stream
        val listState = rememberLazyListState(initialFirstVisibleItemIndex = (rows.size + 1).coerceAtLeast(0))
        var bottomSeenId by remember { mutableLongStateOf(state.messages.lastOrNull()?.id ?: 0) }
        val atBottom = !listState.canScrollForward
        LaunchedEffect(atBottom, state.messages.lastOrNull()?.id) {
            if (atBottom) {
                bottomSeenId = state.messages.lastOrNull()?.id ?: 0
                onSeen()
            }
        }
        LaunchedEffect(rows.lastOrNull()?.key) {
            if (rows.isNotEmpty() && (atBottom || state.outgoing.isNotEmpty())) listState.animateScrollToItem(rows.size)
        }
        val unseen = state.visibleMessages.count { it.id > bottomSeenId }
        val scope = rememberCoroutineScope()
        // R6: a tapped quote scrolls to the original and tints it for a moment;
        // "Zpět na nejnovější" until the listener is back at the bottom.
        var highlighted by remember { mutableStateOf<Long?>(null) }
        var jumped by remember { mutableStateOf(false) }
        LaunchedEffect(atBottom) { if (atBottom) jumped = false }
        fun jump(id: Long) {
            val index = rows.indexOfFirst { it is ChatTimeline.Row.Message && it.message.id == id }
            if (index < 0) return
            jumped = true
            scope.launch {
                listState.animateScrollToItem(index + (if (state.loaded) 0 else 1), -listState.layoutInfo.viewportSize.height / 3)
                highlighted = id
                kotlinx.coroutines.delay(1500)
                if (highlighted == id) highlighted = null
            }
        }
        LaunchedEffect(initialFocusKey, state.loaded) {
            if (initialFocusKey != null && state.loaded) {
                kotlinx.coroutines.delay(350)
                val index = rows.indexOfFirst { it.key == initialFocusKey }
                if (index >= 0) {
                    jumped = true
                    listState.animateScrollToItem(index, -24)
                }
            }
        }
        LaunchedEffect(initialFocusId, state.loaded) {
            if (initialFocusId != null && state.loaded) {
                kotlinx.coroutines.delay(350)
                jump(initialFocusId)
            }
        }
        val quietToday = state.loaded && state.outgoing.isEmpty() &&
            state.visibleMessages.none { it.createdAt.atZone(STATION_ZONE).toLocalDate() == now.atZone(STATION_ZONE).toLocalDate() }

        Box(Modifier.weight(1f).fillMaxWidth()) {
            LazyColumn(
                state = listState,
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(horizontal = 20.dp, vertical = 16.dp),
                verticalArrangement = Arrangement.spacedBy(Theme.Spacing.md, Alignment.Bottom),
            ) {
                if (!state.loaded) item("loading") {
                    if (state.loadFailed) Text(stringResource(R.string.chatLoadFailed), style = Theme.Typography.Copy.body, color = Theme.mutedText)
                    else Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator(color = Theme.textPrimary, strokeWidth = 2.dp, modifier = Modifier.size(24.dp))
                    }
                }
                items(rows, key = { it.key }) { row ->
                    when (row) {
                        is ChatTimeline.Row.Divider -> ChatDividerRow(row.text)
                        is ChatTimeline.Row.Message -> {
                            val message = row.message
                            val replyLabel = stringResource(R.string.chatMenuReply)
                            val reactLabel = stringResource(R.string.chatReact)
                            val editLabel = stringResource(R.string.chatMenuEdit)
                            val editable = writer.canWrite && writer.hasName && message.canEdit(viewerId, now)
                            SwipeToReply(enabled = writer.canWrite && !message.isDeleted, onReply = { onReply(message, "swipe") }) {
                                Box(
                                    Modifier.semantics {
                                        if (writer.canWrite && !message.isDeleted) {
                                            customActions = listOfNotNull(
                                                CustomAccessibilityAction(replyLabel) { onReply(message, "accessibility"); true },
                                                CustomAccessibilityAction(reactLabel) { onLongPress(message); true },
                                                if (editable) CustomAccessibilityAction(editLabel) { onEdit(message); true } else null,
                                            )
                                        }
                                    },
                                ) {
                                    ChatMessageRow(
                                        message, onLongPress = { onLongPress(message) },
                                        quote = quote(message),
                                        onQuoteTap = message.replyToId?.let { id -> { jump(id) } },
                                        highlighted = highlighted == message.id,
                                        reactions = state.reactionCounts(message.id, viewerId),
                                        onReact = { emoji -> onReact(emoji, message) },
                                        onReactionsHold = { onReactionNames(message) },
                                        badge = message.userId?.let { state.badges[it] }?.type,
                                        onBadge = {
                                            val userId = message.userId
                                            val badge = userId?.let { state.badges[it] }
                                            if (userId != null && badge != null) onBadge(userId, message.authorName.orEmpty(), badge)
                                        },
                                    )
                                }
                            }
                        }
                        is ChatTimeline.Row.Announcement -> cz.slowdownradijo.app.hof.HofChatCard(
                            row.announcement, viewerId, onSaveStory = onSaveStory, onOpenHallOfFame = onOpenHallOfFame,
                        )
                        is ChatTimeline.Row.Emoji -> ChatEmojiRow(row.emoji, row.count, row.names, row.time)
                        is ChatTimeline.Row.Outgoing -> ChatOutgoingRow(
                            row.message, writer.name.orEmpty(), writer.role, row.message.replyTo?.display(viewerId, state.hidden),
                        ) { onRetry(row.message.id) }
                    }
                }
                if (quietToday) item("quiet") {
                    QuietState(writer.canWrite) { onSend(it, false) }
                }
            }
            if (!atBottom && (unseen > 0 || jumped)) {
                Text(
                    if (unseen > 0) "↓ " + L10nLogic.chatNewMessages(LocalAppLanguage.current.isEnglish, unseen)
                    else stringResource(R.string.chatBackToLatest) + " ↓",
                    style = Theme.Typography.Copy.bodyStrong, color = Theme.textPrimary,
                    modifier = Modifier
                        .align(Alignment.BottomCenter)
                        .padding(bottom = 12.dp)
                        .background(if (unseen > 0) Theme.liveRed else Theme.statsCardRaised, RoundedCornerShape(50))
                        .clickable { scope.launch { listState.animateScrollToItem(rows.size) } }
                        .padding(horizontal = Theme.Spacing.md, vertical = Theme.Spacing.sm),
                )
            }
        }
        HorizontalDivider(color = Theme.statsCardRaised)

        // Composer
        if (!writer.canWrite) {
            Column(Modifier.padding(horizontal = Theme.Spacing.page).padding(top = 12.dp, bottom = Theme.Spacing.sm).navigationBarsPadding(), verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
                MutedBanner(writer.mutedUntil, writer.blocked, now)
                Text(
                    stringResource(R.string.chatShowRules), style = Theme.Typography.Copy.link, color = Theme.mutedText,
                    modifier = Modifier.clickable(onClick = onRules),
                )
            }
        } else {
            Column(
                Modifier.fillMaxWidth().padding(horizontal = Theme.Spacing.page).padding(top = 12.dp, bottom = Theme.Spacing.sm).navigationBarsPadding().imePadding(),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                if (!emojiOpen && editTarget == null) {
                    Row(horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
                        CHAT_QUICK_EMOJI.forEach { emoji ->
                            Box(
                                Modifier.weight(1f).height(36.dp).background(Theme.statsCardRaised, RoundedCornerShape(Theme.Radius.pill)).clickable { onSend(emoji, false) },
                                contentAlignment = Alignment.Center,
                            ) { Text(emoji, fontSize = 17.sp) }
                        }
                    }
                }
                if (editTarget != null) EditBar(editTarget, onCancelEdit)
                else replyTarget?.let { ReplyBar(it, onCancelReply) }
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(
                        Modifier.weight(1f).heightIn(min = 44.dp).background(Theme.statsCardRaised, RoundedCornerShape(Theme.Radius.glowCard)).padding(start = Theme.Spacing.md, end = Theme.Spacing.xs),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Box(Modifier.weight(1f).padding(vertical = 12.dp)) {
                            if (draft.isEmpty()) Text(stringResource(R.string.chatPlaceholder), style = Theme.Typography.Copy.reading, color = Theme.subtleText)
                            BasicTextField(
                                value = draft,
                                onValueChange = { onDraft(it.take(500)) },
                                textStyle = Theme.Typography.Copy.reading.copy(color = Theme.textPrimary),
                                cursorBrush = SolidColor(Theme.textPrimary),
                                maxLines = 4,
                                modifier = Modifier.fillMaxWidth().focusRequester(focusRequester).onFocusChanged { if (it.isFocused) emojiOpen = false },
                            )
                        }
                        Box(
                            Modifier.size(width = 36.dp, height = 44.dp).clickable {
                                focusManager.clearFocus()
                                emojiOpen = !emojiOpen
                            },
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(
                                if (emojiOpen) Icons.Rounded.Keyboard else Icons.Rounded.SentimentSatisfied,
                                contentDescription = stringResource(R.string.chatEmoji), tint = Theme.mutedText, modifier = Modifier.size(20.dp),
                            )
                        }
                    }
                    ChatSendButton(enabled = draft.isNotBlank(), editing = editTarget != null) { onSend(draft, true) }
                }
                if (writer.hasName) {
                    Text(
                        buildAnnotatedString {
                            withStyle(SpanStyle(color = Theme.subtleText)) { append(stringResource(R.string.chatWritingAs) + " ") }
                            withStyle(SpanStyle(color = Theme.mutedText, fontWeight = FontWeight.ExtraBold)) { append(writer.name.orEmpty()) }
                        },
                        style = Theme.Typography.Copy.label, maxLines = 1,
                    )
                } else {
                    Text(stringResource(R.string.chatFirstMessageHint), style = Theme.Typography.Copy.label, color = Theme.subtleText)
                }
                AnimatedVisibility(emojiOpen, enter = fadeIn(), exit = fadeOut()) {
                    Column(verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
                        Text(stringResource(R.string.chatEmoji), style = Theme.Typography.Copy.labelStrong, color = Theme.mutedText)
                        LazyVerticalGrid(GridCells.Fixed(8), Modifier.height(220.dp)) {
                            items(CHAT_PICKER_EMOJI) { emoji ->
                                Box(Modifier.height(40.dp).clickable { onDraft((draft + emoji).take(500)) }, contentAlignment = Alignment.Center) {
                                    Text(emoji, fontSize = 24.sp)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

/**
 * R3: "Odpovídáš: karolina.pivnivila ★" and the start of the message, a stripe in the
 * author's colour, ✕ to cancel (the text stays). As `replyBar` in ChatSheetView.swift.
 */
@Composable
private fun ReplyBar(message: ChatMessage, onCancel: () -> Unit) {
    val name = (message.authorName ?: stringResource(R.string.deletedAccount)) + if (message.role == "supporter") " ★" else ""
    val color = chatNameColor(message.role)
    Row(
        Modifier
            .fillMaxWidth()
            .height(IntrinsicSize.Min)
            .background(Theme.statsCardRaised, RoundedCornerShape(Theme.Radius.toast))
            .clip(RoundedCornerShape(Theme.Radius.toast)),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.width(3.dp).fillMaxHeight().background(color))
        Column(Modifier.weight(1f).padding(start = 10.dp, top = Theme.Spacing.sm, bottom = Theme.Spacing.sm), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                buildAnnotatedString {
                    withStyle(SpanStyle(color = Theme.subtleText)) { append(stringResource(R.string.chatReplyingTo, "")) }
                    withStyle(SpanStyle(color = color, fontWeight = FontWeight.ExtraBold)) { append(name) }
                },
                style = Theme.Typography.Copy.label, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            Text(
                message.body.orEmpty().lines().joinToString(" "),
                style = Theme.Typography.Copy.label, color = Theme.mutedText, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
        Box(Modifier.size(44.dp).clickable(onClick = onCancel), contentAlignment = Alignment.Center) {
            Icon(Icons.Rounded.Close, contentDescription = stringResource(R.string.chatReplyCancel), tint = Theme.mutedText, modifier = Modifier.size(18.dp))
        }
    }
}

/**
 * "Upravuješ zprávu" and its current text, a white stripe, ✕ to stop editing (the field
 * gets back what was in it before). As `editBar` in ChatSheetView.swift (1.7).
 */
@Composable
private fun EditBar(message: ChatMessage, onCancel: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .height(IntrinsicSize.Min)
            .background(Theme.statsCardRaised, RoundedCornerShape(Theme.Radius.toast))
            .clip(RoundedCornerShape(Theme.Radius.toast)),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.width(3.dp).fillMaxHeight().background(Theme.textPrimary))
        Column(Modifier.weight(1f).padding(start = 10.dp, top = Theme.Spacing.sm, bottom = Theme.Spacing.sm), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.xs)) {
                Icon(Icons.Outlined.Edit, contentDescription = null, tint = Theme.textPrimary, modifier = Modifier.size(14.dp))
                Text(
                    stringResource(R.string.chatEditing), style = Theme.Typography.Copy.labelStrong,
                    color = Theme.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
            Text(
                message.body.orEmpty().lines().joinToString(" "),
                style = Theme.Typography.Copy.label, color = Theme.mutedText, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
        Box(Modifier.size(44.dp).clickable(onClick = onCancel), contentAlignment = Alignment.Center) {
            Icon(Icons.Rounded.Close, contentDescription = stringResource(R.string.chatEditCancel), tint = Theme.mutedText, modifier = Modifier.size(18.dp))
        }
    }
}

/** Nobody has written today yet (Figma F). */
@Composable
private fun QuietState(canWrite: Boolean, onSend: (String) -> Unit) {
    Column(Modifier.padding(top = Theme.Spacing.sm), verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
        Text(stringResource(R.string.chatQuietTitle), style = Theme.Typography.Heading.item, color = Theme.textPrimary)
        Text(stringResource(R.string.chatQuietBody), style = Theme.Typography.Copy.body, color = Theme.mutedText)
        if (canWrite) {
            Row(Modifier.padding(top = Theme.Spacing.xs), horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
                listOf(stringResource(R.string.chatStarterHello), stringResource(R.string.chatStarterWhatPlayed), "🔥").forEach { text ->
                    Text(
                        text, style = Theme.Typography.Copy.bodyStrong, color = Theme.textPrimary, maxLines = 1,
                        modifier = Modifier.background(Theme.statsCardRaised, RoundedCornerShape(50)).clickable { onSend(text) }.padding(horizontal = 14.dp, vertical = Theme.Spacing.sm),
                    )
                }
            }
        }
    }
}

/** Names the show in a divider from the programme: its start and title. */
fun ScheduleStore.chatShowLabel(showId: String?, title: String?, at: Instant): ChatTimeline.ShowLabel? {
    showId ?: return null
    val show = currentShow(at)?.takeIf { it.id == showId } ?: knownShow(showId)
    val name = title ?: show?.displayTitle ?: return null
    return ChatTimeline.ShowLabel(show?.start, name)
}

/**
 * The chat as a sheet over the home page, with the draft-first sign-in: a listener who
 * isn't signed in types as anyone else, and sending asks them to join (Figma H, J);
 * once they have a name the message goes out by itself.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ChatSheet(withKeyboard: Boolean, show: Show?, onDismiss: () -> Unit) {
    val context = LocalContext.current
    val app = context.app
    val chat = app.chat
    val state by chat.state.collectAsState()
    val accountState by app.account.state.collectAsState()
    val now = Instant.now()
    val writer = ChatWriter.of(accountState, now)
    var draft by rememberSaveable { mutableStateOf("") }
    var pending by remember { mutableStateOf<String?>(null) }
    var pendingKind by remember { mutableStateOf("text") }
    /** The message being answered (R3), and the one waiting for sign-in with [pending]. */
    var replyTarget by remember { mutableStateOf<ChatMessage?>(null) }
    var pendingReply by remember { mutableStateOf<ChatMessage?>(null) }
    /** The listener's own message being changed (1.7), and what the field held before. */
    var editTarget by remember { mutableStateOf<ChatMessage?>(null) }
    var draftBeforeEdit by remember { mutableStateOf<String?>(null) }
    val initialFocusId = remember { chat.consumeFocus() }
    val initialFocusKey = remember { chat.consumeAnnouncementFocus() }
    /** Síň slávy (1.7): the badge tapped next to a name, and that Slowrider's wins. */
    var badgeTarget by remember { mutableStateOf<Triple<String, String, cz.slowdownradijo.app.hof.HofBadge>?>(null) }
    var badgeCard by remember { mutableStateOf<cz.slowdownradijo.app.hof.HofUserCard?>(null) }
    val saveStory = cz.slowdownradijo.app.hof.rememberStorySaver("chat")
    fun track(event: AnalyticsEvent) = app.analytics.track(event)
    var joining by remember { mutableStateOf(false) }
    var rules by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val focus = remember { FocusRequester() }
    var menuMessage by remember { mutableStateOf<ChatMessage?>(null) }
    var menuStatus by remember { mutableStateOf<ChatService.UserStatus?>(null) }
    var muteTarget by remember { mutableStateOf<ChatMessage?>(null) }
    var blockTarget by remember { mutableStateOf<ChatMessage?>(null) }
    /** A reaction waiting for the nickname, as [pending] (1.5). */
    var pendingReaction by remember { mutableStateOf<Pair<String, ChatMessage>?>(null) }
    var reactionNamesTarget by remember { mutableStateOf<ChatMessage?>(null) }
    val me = when (val a = accountState) {
        is AccountService.State.SignedIn -> a.me
        is AccountService.State.Anonymous -> a.me
        else -> null
    }
    val isModerator = me?.isModerator == true
    val clipboard = androidx.compose.ui.platform.LocalClipboardManager.current
    val haptics = androidx.compose.ui.platform.LocalHapticFeedback.current

    fun toast(text: String, icon: androidx.compose.ui.graphics.vector.ImageVector = Icons.Rounded.CheckCircleOutline, undo: (() -> Unit)? = null) =
        ToastCenter.show(ToastCenter.Toast(icon, text, if (undo != null) context.getString(R.string.chatUndo) else null, undo))

    fun run(work: suspend () -> Unit) {
        scope.launch {
            try {
                work()
            } catch (e: AccountError) {
                toast(context.getString(e.messageRes), Icons.Rounded.ErrorOutline)
            }
        }
    }

    fun openMenu(message: ChatMessage) {
        if (message.isDeleted) return
        haptics.performHapticFeedback(androidx.compose.ui.hapticfeedback.HapticFeedbackType.LongPress)
        menuStatus = null
        menuMessage = message
        val author = message.userId
        if (isModerator && author != null && author != me?.userId) {
            scope.launch { menuStatus = runCatching { chat.status(author) }.getOrNull() }
        }
    }

    fun canEdit(message: ChatMessage) = writer.canWrite && writer.hasName && message.canEdit(me?.userId)

    fun cancelEdit() {
        editTarget = null
        draft = draftBeforeEdit.orEmpty()
        draftBeforeEdit = null
    }

    /** The field takes the message's text, with "Upravuješ zprávu" above it (1.7). */
    fun startEdit(message: ChatMessage) {
        if (!canEdit(message)) return
        replyTarget = null
        if (editTarget == null) draftBeforeEdit = draft
        editTarget = message
        draft = message.body.orEmpty()
        scope.launch {
            kotlinx.coroutines.delay(100)
            runCatching { focus.requestFocus() }
        }
    }

    fun saveEdit(message: ChatMessage, text: String) {
        val before = draftBeforeEdit
        cancelEdit()
        if (text == message.body) return
        val accountKind = app.account.analyticsAccount
        scope.launch {
            try {
                chat.edit(message, text)
                track(AnalyticsEvent.ChatMessageEdited(success = true, account = accountKind))
                haptics.performHapticFeedback(androidx.compose.ui.hapticfeedback.HapticFeedbackType.TextHandleMove)
            } catch (e: AccountError) {
                track(AnalyticsEvent.ChatMessageEdited(success = false, account = accountKind))
                when (e) {
                    AccountError.EditExpired, AccountError.EditUnavailable, AccountError.Blocked, is AccountError.Muted -> Unit
                    // Back in the field, to try again (offline, a link…).
                    else -> if (editTarget == null && replyTarget == null) {
                        draftBeforeEdit = before ?: draft
                        editTarget = message
                        draft = text
                    }
                }
                ToastCenter.show(ToastCenter.Toast(Icons.Rounded.ErrorOutline, context.getString(e.messageRes)))
            }
        }
    }

    fun startReply(message: ChatMessage, source: String) {
        if (!writer.canWrite || message.isDeleted) return
        if (editTarget != null) cancelEdit()
        track(AnalyticsEvent.ChatReplyStarted(source))
        replyTarget = message
        scope.launch {
            kotlinx.coroutines.delay(100)
            runCatching { focus.requestFocus() }
        }
    }

    fun mute(message: ChatMessage, minutes: Int) {
        val author = message.userId ?: return
        val name = message.authorName ?: context.getString(R.string.deletedAccount)
        run {
            val until = chat.mute(author, minutes, message) ?: Instant.now().plusSeconds(minutes * 60L)
            track(AnalyticsEvent.ChatModerated("mute", minutes))
            val (day, time) = cz.slowdownradijo.app.profile.dayAndTime(until, Instant.now(), context)
            toast(context.getString(R.string.chatMutedToast, name, day, time), Icons.AutoMirrored.Rounded.VolumeOff) {
                run { chat.unmute(author) }
            }
        }
    }

    fun perform(action: ChatMenuAction, message: ChatMessage) {
        val name = message.authorName ?: context.getString(R.string.deletedAccount)
        val author = message.userId
        when (action) {
            ChatMenuAction.REPLY -> startReply(message, "menu")
            ChatMenuAction.EDIT -> startEdit(message)
            ChatMenuAction.COPY -> clipboard.setText(androidx.compose.ui.text.AnnotatedString(message.body.orEmpty()))
            ChatMenuAction.PIN -> run {
                chat.pin(message)
                track(AnalyticsEvent.ChatModerated("pin"))
                toast(context.getString(R.string.chatPinnedToast), Icons.Rounded.PushPin)
            }
            ChatMenuAction.UNPIN -> run {
                chat.unpin()
                track(AnalyticsEvent.ChatModerated("unpin"))
                toast(context.getString(R.string.chatUnpinnedToast), Icons.Rounded.PushPin)
            }
            ChatMenuAction.DELETE -> run {
                chat.delete(message)
                track(AnalyticsEvent.ChatModerated("delete"))
                toast(context.getString(R.string.chatDeletedToast), Icons.Rounded.DeleteOutline) {
                    run {
                        chat.restore(message)
                        track(AnalyticsEvent.ChatModerated("restore"))
                    }
                }
            }
            ChatMenuAction.MUTE -> muteTarget = message
            ChatMenuAction.UNMUTE -> if (author != null) run {
                chat.unmute(author)
                track(AnalyticsEvent.ChatModerated("unmute"))
                toast(context.getString(R.string.chatUnmutedToast, name), Icons.AutoMirrored.Rounded.VolumeUp)
            }
            ChatMenuAction.BLOCK -> blockTarget = message
            ChatMenuAction.REPORT -> run {
                runCatching { app.sessions.accessToken(createAnonymous = true) }
                chat.report(message)
                track(AnalyticsEvent.ChatReported())
                toast(context.getString(R.string.chatReportedToast), Icons.Outlined.Flag)
            }
            ChatMenuAction.HIDE -> if (author != null) run {
                chat.hide(author)
                track(AnalyticsEvent.ChatUserHidden())
                toast(context.getString(R.string.chatHiddenToast, name), Icons.Outlined.VisibilityOff) { run { chat.unhide(author) } }
            }
        }
    }

    /** Picks a reaction, or takes it back. Without a chat name yet, the nickname comes first. */
    fun react(emoji: String, message: ChatMessage, source: String) {
        if (!writer.canWrite || message.isDeleted) return
        if (!writer.hasName) {
            track(AnalyticsEvent.ChatNicknamePromptShown())
            pendingReaction = emoji to message
            joining = true
            return
        }
        val added = state.myReaction(message.id, me?.userId) != emoji
        haptics.performHapticFeedback(androidx.compose.ui.hapticfeedback.HapticFeedbackType.TextHandleMove)
        scope.launch {
            try {
                chat.toggleReaction(emoji, message)
                track(AnalyticsEvent.ChatReaction(emoji, added, source, app.account.analyticsAccount))
            } catch (e: AccountError) {
                if (e == AccountError.NicknameRequired) {
                    pendingReaction = emoji to message
                    joining = true
                } else {
                    ToastCenter.show(ToastCenter.Toast(Icons.Rounded.ErrorOutline, context.getString(e.messageRes)))
                }
            }
        }
    }

    fun send(text: String, announce: Boolean, kind: String, replyTo: ChatMessage? = null) {
        val first = (me?.chatMessagesCount ?: 0) == 0 && state.messages.none { it.userId != null && it.userId == me?.userId }
        val accountKind = app.account.analyticsAccount
        scope.launch {
            try {
                chat.send(text, app.schedule.currentShow() ?: show, replyTo)
                track(AnalyticsEvent.ChatMessageSent(kind, success = true, first = first, account = accountKind, isReply = replyTo != null))
                haptics.performHapticFeedback(androidx.compose.ui.hapticfeedback.HapticFeedbackType.TextHandleMove)
                if (announce) writer.name?.let { name ->
                    ToastCenter.show(ToastCenter.Toast(Icons.Rounded.CheckCircleOutline, context.getString(R.string.chatSentAs, name)))
                }
            } catch (e: AccountError) {
                track(AnalyticsEvent.ChatMessageSent(kind, success = false, first = first, account = accountKind, isReply = replyTo != null))
                when (e) {
                    AccountError.NicknameRequired -> {
                        pending = text
                        pendingKind = kind
                        pendingReply = replyTo
                        joining = true
                    }
                    AccountError.Offline -> Unit // shown on the message itself
                    AccountError.LinksNeedAccount -> {
                        // Back in the field, to take the link out.
                        if (draft.isEmpty()) {
                            draft = text
                            replyTarget = replyTo
                        }
                        ToastCenter.show(ToastCenter.Toast(Icons.Rounded.ErrorOutline, context.getString(e.messageRes)))
                    }
                    AccountError.ReplyUnavailable -> {
                        // The original is gone: the text comes back, as a plain message.
                        if (draft.isEmpty() && kind == "text") draft = text
                        ToastCenter.show(ToastCenter.Toast(Icons.Rounded.ErrorOutline, context.getString(e.messageRes)))
                    }
                    else -> ToastCenter.show(ToastCenter.Toast(Icons.Rounded.ErrorOutline, context.getString(e.messageRes)))
                }
            }
        }
    }

    fun submit(raw: String, clearsDraft: Boolean) {
        val text = raw.trim()
        if (text.isEmpty()) return
        editTarget?.let { target ->
            if (clearsDraft) {
                saveEdit(target, text)
                return
            }
        }
        val kind = when {
            !clearsDraft && text in CHAT_QUICK_EMOJI -> "emoji"
            !clearsDraft -> "starter"
            else -> "text"
        }
        if (!writer.hasName) {
            // The first message: a nickname first (no account needed), then it goes out by itself.
            track(AnalyticsEvent.ChatNicknamePromptShown())
            pending = text
            pendingKind = kind
            pendingReply = replyTarget
            joining = true
            return
        }
        if (clearsDraft) draft = ""
        val reply = replyTarget
        replyTarget = null
        send(text, announce = false, kind = kind, replyTo = reply)
    }

    ModalBottomSheet(
        onDismissRequest = {
            chat.markSeen()
            onDismiss()
        },
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Theme.statsCard,
        shape = RoundedCornerShape(topStart = Theme.Radius.sheet, topEnd = Theme.Radius.sheet),
    ) {
        // Over the sheet, where the screen's own toasts can't be seen.
        cz.slowdownradijo.app.ui.components.ToastHost { ChatContent(
            state = state, show = show, writer = writer, draft = draft, onDraft = { draft = it },
            onSend = ::submit,
            onRetry = { id -> scope.launch { runCatching { chat.retry(id) } } },
            onClose = {
                chat.markSeen()
                onDismiss()
            },
            onRules = { rules = true },
            onSeen = chat::markSeen,
            showLabel = app.schedule::chatShowLabel,
            modifier = Modifier.fillMaxHeight(0.78f),
            now = now,
            focusRequester = focus,
            onLongPress = ::openMenu,
            viewerId = me?.userId,
            replyTarget = replyTarget,
            onReply = ::startReply,
            onCancelReply = { replyTarget = null },
            editTarget = editTarget,
            onEdit = ::startEdit,
            onCancelEdit = ::cancelEdit,
            initialFocusId = initialFocusId,
            onReact = { emoji, message -> react(emoji, message, "chip") },
            onReactionNames = { reactionNamesTarget = it },
            onBadge = { userId, name, badge ->
                badgeTarget = Triple(userId, name, badge)
                badgeCard = null
                track(AnalyticsEvent.HallOfFameBadgeOpened("chat", own = userId == me?.userId))
                scope.launch { badgeCard = runCatching { app.hallOfFame.userCard(userId) }.getOrNull() }
            },
            onSaveStory = { award -> saveStory(award, award.name ?: me?.nickname.orEmpty()) },
            onOpenHallOfFame = {
                chat.markSeen()
                onDismiss()
                app.hallOfFame.open("chat")
            },
            initialFocusKey = initialFocusKey,
        ) }
    }

    badgeTarget?.let { (userId, name, badge) ->
        ModalBottomSheet(
            onDismissRequest = { badgeTarget = null },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
            containerColor = Theme.brandPurple,
            shape = RoundedCornerShape(topStart = Theme.Radius.sheet, topEnd = Theme.Radius.sheet),
        ) {
            cz.slowdownradijo.app.ui.components.ToastHost {
                cz.slowdownradijo.app.hof.HofBadgeSheetContent(
                    badge, badgeCard?.name ?: name, badgeCard, isSelf = userId == me?.userId,
                    onSaveStory = { award -> saveStory(award, me?.nickname ?: name) },
                    onOpenHallOfFame = {
                        badgeTarget = null
                        chat.markSeen()
                        onDismiss()
                        app.hallOfFame.open("chat")
                    },
                )
            }
        }
    }

    menuMessage?.let { message ->
        ModalBottomSheet(
            onDismissRequest = { menuMessage = null },
            containerColor = Theme.statsCard,
            shape = RoundedCornerShape(topStart = Theme.Radius.sheet, topEnd = Theme.Radius.sheet),
        ) {
            ChatMessageMenu(
                message,
                ChatMenu.actions(
                    message, me?.userId, isModerator, state.pinned?.id == message.id, menuStatus,
                    canReply = writer.canWrite && !message.isDeleted,
                    canEdit = canEdit(message),
                ),
                menuStatus, Instant.now(),
                myReaction = if (writer.canWrite && !message.isDeleted) state.myReaction(message.id, me?.userId).orEmpty() else null,
                onReact = { emoji ->
                    menuMessage = null
                    react(emoji, message, "menu")
                },
            ) { action ->
                menuMessage = null
                perform(action, message)
            }
        }
    }
    reactionNamesTarget?.let { message ->
        ModalBottomSheet(
            onDismissRequest = { reactionNamesTarget = null },
            containerColor = Theme.statsCard,
            shape = RoundedCornerShape(topStart = Theme.Radius.sheet, topEnd = Theme.Radius.sheet),
        ) {
            ChatReactionNames(message)
        }
    }
    muteTarget?.let { message ->
        ModalBottomSheet(
            onDismissRequest = { muteTarget = null },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
            containerColor = Theme.statsCard,
            shape = RoundedCornerShape(topStart = Theme.Radius.sheet, topEnd = Theme.Radius.sheet),
        ) {
            ChatMuteContent(message.authorName ?: stringResource(R.string.deletedAccount), onMute = { minutes ->
                muteTarget = null
                mute(message, minutes)
            }, onCancel = { muteTarget = null })
        }
    }
    blockTarget?.let { message ->
        val name = message.authorName ?: stringResource(R.string.deletedAccount)
        ModalBottomSheet(
            onDismissRequest = { blockTarget = null },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
            containerColor = Theme.statsCard,
            shape = RoundedCornerShape(topStart = Theme.Radius.sheet, topEnd = Theme.Radius.sheet),
        ) {
            ChatBlockContent(name, onBlock = {
                blockTarget = null
                val author = message.userId ?: return@ChatBlockContent
                run {
                    chat.block(author, message)
                    track(AnalyticsEvent.ChatModerated("block"))
                    toast(context.getString(R.string.chatBlockedToast, name), Icons.Rounded.Block)
                }
            }, onCancel = { blockTarget = null })
        }
    }
    LaunchedEffect(Unit) {
        if (withKeyboard) {
            kotlinx.coroutines.delay(350)
            runCatching { focus.requestFocus() }
        }
    }

    if (joining) {
        ChatJoinSheet(
            onReady = {
                joining = false
                pendingReaction?.let { (emoji, message) ->
                    pendingReaction = null
                    react(emoji, message, "after_nickname")
                }
                val text = pending ?: return@ChatJoinSheet
                pending = null
                val reply = pendingReply
                pendingReply = null
                if (replyTarget?.id == reply?.id) replyTarget = null
                if (draft.trim() == text) draft = ""
                send(text, announce = true, kind = pendingKind, replyTo = reply)
            },
            onDismiss = {
                joining = false
                pending = null
                pendingReply = null
                pendingReaction = null
            },
            onRules = { rules = true },
        )
    }
    if (rules) {
        ModalBottomSheet(onDismissRequest = { rules = false }, containerColor = Theme.background) {
            ChatRulesScreen(back = { rules = false })
        }
    }
}

/**
 * Before the first message (Figma Chat J1–J3): "Tvoje přezdívka", no account needed.
 * "Už máš účet? Přihlas se" turns it into signing in with an existing account (H),
 * which brings the nickname and stats back. As `ChatJoinSheet` in ChatSheetView.swift.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ChatJoinSheet(onReady: () -> Unit, onDismiss: () -> Unit, onRules: () -> Unit) {
    val context = LocalContext.current
    val app = context.app
    val account = app.account
    val state by account.state.collectAsState()
    var busy by remember { mutableStateOf(false) }
    var email by remember { mutableStateOf(false) }
    var signIn by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val actions = signInActions(context, scope, account, setBusy = { busy = it }, onEmail = { email = true })

    LaunchedEffect(Unit) {
        snapshotFlow { account.me?.chatName != null }
            .distinctUntilChanged()
            .collect { if (it) onReady() }
    }
    BackHandler(email || signIn) { if (email) email = false else signIn = false }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Theme.statsCard,
        shape = RoundedCornerShape(topStart = Theme.Radius.sheet, topEnd = Theme.Radius.sheet),
    ) {
        ChatJoinContent(
            state = state, busy = busy, email = email, signIn = signIn, actions = actions,
            onSaved = { app.analytics.track(AnalyticsEvent.ChatNicknameSet("first_message")) },
            onSignIn = {
                app.analytics.track(AnalyticsEvent.RegistrationPromptShown("chat_existing_account"))
                account.registrationSource = "chat_existing_account"
                signIn = true
            },
            onBackToNickname = { signIn = false },
            onBackFromEmail = { email = false },
            onRules = onRules,
        )
    }
}

@Composable
fun ChatJoinContent(
    state: AccountService.State,
    busy: Boolean,
    email: Boolean,
    signIn: Boolean,
    actions: ProfileActions,
    onSaved: () -> Unit,
    onSignIn: () -> Unit,
    onBackToNickname: () -> Unit,
    onBackFromEmail: () -> Unit,
    onRules: () -> Unit,
) {
    val context = LocalContext.current
    val registered = state is AccountService.State.SignedIn
    val mode = when {
        email && !registered -> "email"
        signIn && !registered -> "signIn"
        else -> "nickname"
    }
    androidx.compose.animation.AnimatedContent(
        targetState = mode,
        transitionSpec = {
            (fadeIn(Motion.smoothOut(Motion.FAST)) + androidx.compose.animation.slideInVertically { it / 12 }) togetherWith
                fadeOut(Motion.smoothOut(Motion.QUICK))
        },
        label = "join",
    ) { current ->
        when (current) {
            "email" -> Box(Modifier.fillMaxHeight(0.9f).imePadding()) {
                EmailSignInScreen(
                    sendCode = context.app.account::sendEmailCode,
                    verify = context.app.account::verifyEmailCode,
                    back = onBackFromEmail,
                    onSignedIn = onBackFromEmail,
                )
            }
            "signIn" -> SignInExisting(busy, actions, onBackToNickname, onRules)
            else -> NicknameFirstStep(actions, registered, onSaved, onSignIn)
        }
    }
}

/** "Tvoje přezdívka" before the first message (J1–J3). */
@Composable
fun NicknameFirstStep(
    actions: ProfileActions,
    registered: Boolean,
    onSaved: () -> Unit,
    onSignIn: () -> Unit,
    initial: String = "",
    initialStatus: cz.slowdownradijo.app.profile.NicknameStatus = cz.slowdownradijo.app.profile.NicknameStatus.EMPTY,
) {
    var nickname by rememberSaveable { mutableStateOf(initial) }
    var status by remember { mutableStateOf(initialStatus) }
    var saving by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).contentColumn().padding(horizontal = Theme.Spacing.page).padding(top = Theme.Spacing.sm, bottom = Theme.Spacing.lg).navigationBarsPadding().imePadding(),
        verticalArrangement = Arrangement.spacedBy(Theme.Spacing.lg),
    ) {
        ProfileHeading(stringResource(R.string.chatNicknameTitle), stringResource(R.string.chatNicknameBody), hero = true)
        Column(verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
            cz.slowdownradijo.app.profile.NicknameField(nickname, { nickname = it }, status, { status = it }, actions.checkNickname)
            Text(stringResource(R.string.chatNicknameRules), style = Theme.Typography.Copy.label, color = Theme.subtleText)
        }
        cz.slowdownradijo.app.ui.components.PrimaryActionButton(
            stringResource(R.string.chatNicknameSend),
            enabled = status == cz.slowdownradijo.app.profile.NicknameStatus.OK && !saving,
        ) {
            saving = true
            scope.launch {
                val error = actions.saveNickname(nickname.trim())
                if (error == null) onSaved() else error.asNicknameStatus()?.let { status = it }
                saving = false
            }
        }
        if (!registered) {
            Text(
                buildAnnotatedString {
                    withStyle(SpanStyle(color = Theme.mutedText)) { append(stringResource(R.string.chatHaveAccount) + " ") }
                    withStyle(SpanStyle(color = Theme.textPrimary, fontWeight = FontWeight.ExtraBold, textDecoration = androidx.compose.ui.text.style.TextDecoration.Underline)) {
                        append(stringResource(R.string.chatSignInLink))
                    }
                },
                style = Theme.Typography.Copy.body, textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth().clickable(onClick = onSignIn).padding(vertical = Theme.Spacing.xs),
            )
        }
    }
}

/** "Přihlas se" with an existing account (H). */
@Composable
fun SignInExisting(busy: Boolean, actions: ProfileActions, onBack: () -> Unit, onRules: () -> Unit) {
    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).contentColumn().padding(horizontal = Theme.Spacing.page).padding(top = Theme.Spacing.sm, bottom = Theme.Spacing.lg).navigationBarsPadding(),
        verticalArrangement = Arrangement.spacedBy(Theme.Spacing.lg),
    ) {
        ProfileHeading(stringResource(R.string.chatSignInTitle), stringResource(R.string.chatSignInBody), hero = true)
        SignInButtons(busy, actions.onApple, actions.onGoogle, actions.onEmail)
        Text(
            stringResource(R.string.chatBackToNickname), style = Theme.Typography.Copy.link, color = Theme.mutedText, textAlign = TextAlign.Center,
            modifier = Modifier.fillMaxWidth().clickable(onClick = onBack).padding(vertical = Theme.Spacing.xs),
        )
        Text(
            stringResource(R.string.chatJoinLegal), style = Theme.Typography.Copy.label, color = Theme.subtleText, textAlign = TextAlign.Center,
            modifier = Modifier.fillMaxWidth().clickable(onClick = onRules),
        )
    }
}

/** Opening a DJ invite link (Figma P1–P3), shown over any tab. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HostInviteSheet(onOpenChat: () -> Unit) {
    val context = LocalContext.current
    val app = context.app
    val code by app.chat.pendingInvite.collectAsState()
    val current = code ?: return
    val account = app.account
    val accountState by account.state.collectAsState()
    var phase by remember(current) { mutableStateOf<InvitePhase>(InvitePhase.Loading) }
    var info by remember(current) { mutableStateOf<ChatService.InviteInfo?>(null) }
    var busy by remember { mutableStateOf(false) }
    var email by remember { mutableStateOf(false) }
    var claiming by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val actions = signInActions(context, scope, account, setBusy = { busy = it }, onEmail = { email = true })
    val signedIn = accountState is AccountService.State.SignedIn

    LaunchedEffect(current) {
        phase = try {
            info = app.chat.inviteInfo(current)
            app.analytics.track(AnalyticsEvent.DjInviteOpened(info != null))
            if (info == null) InvitePhase.Invalid(otherHost = false) else InvitePhase.Ready(info, linking = false)
        } catch (e: AccountError) {
            // Offline, or the server without host_invite_info (021): let the claim decide.
            app.analytics.track(AnalyticsEvent.DjInviteOpened(null))
            InvitePhase.Ready(null, linking = false)
        }
    }
    LaunchedEffect(phase is InvitePhase.Ready, signedIn) {
        if (phase !is InvitePhase.Ready || !signedIn || claiming) return@LaunchedEffect
        claiming = true
        email = false
        phase = InvitePhase.Ready(info, linking = true)
        phase = try {
            account.claimHostInvite(current)
            app.analytics.track(AnalyticsEvent.DjInviteClaimed(true))
            InvitePhase.Done(account.me?.hostName ?: info?.hostName ?: "DJ")
        } catch (e: AccountError) {
            if (e == AccountError.InviteOtherHost || e == AccountError.InviteInvalid) app.analytics.track(AnalyticsEvent.DjInviteClaimed(false))
            when (e) {
                AccountError.InviteOtherHost -> InvitePhase.Invalid(otherHost = true)
                AccountError.InviteInvalid -> InvitePhase.Invalid(otherHost = false)
                else -> {
                    ToastCenter.show(ToastCenter.Toast(Icons.Rounded.ErrorOutline, context.getString(e.messageRes)))
                    InvitePhase.Ready(info, linking = false)
                }
            }
        } finally {
            claiming = false
        }
    }
    BackHandler(email) { email = false }

    ModalBottomSheet(
        onDismissRequest = app.chat::clearInvite,
        sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Theme.statsCard,
        shape = RoundedCornerShape(topStart = Theme.Radius.sheet, topEnd = Theme.Radius.sheet),
    ) {
        if (email && !signedIn) {
            Box(Modifier.fillMaxHeight(0.9f).imePadding()) {
                EmailSignInScreen(
                    sendCode = account::sendEmailCode,
                    verify = account::verifyEmailCode,
                    back = { email = false },
                    onSignedIn = { email = false },
                )
            }
        } else {
            HostInviteContent(phase, busy, actions, onOpenChat = {
                app.chat.clearInvite()
                onOpenChat()
            }, onClose = app.chat::clearInvite)
        }
    }
}
