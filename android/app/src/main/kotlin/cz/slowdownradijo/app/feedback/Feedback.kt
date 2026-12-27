package cz.slowdownradijo.app.feedback

import android.os.Build
import androidx.compose.animation.core.Animatable
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.outlined.Email
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import cz.slowdownradijo.app.BuildConfig
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.ui.components.BackHeader
import cz.slowdownradijo.app.ui.components.PrimaryActionButton
import cz.slowdownradijo.app.ui.components.SecondaryActionButton
import cz.slowdownradijo.app.ui.theme.Theme
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.IOException
import cz.slowdownradijo.app.ui.theme.contentColumn

/** The phone, for the feedback email (`DeviceInfo.swift`). */
@Serializable
data class DeviceInfo(
    val appVersion: String,
    val buildNumber: String,
    val osVersion: String,
    val deviceModel: String,
    val appLanguage: String,
) {
    companion object {
        fun current(languageCode: String) = DeviceInfo(
            appVersion = BuildConfig.VERSION_NAME,
            buildNumber = BuildConfig.VERSION_CODE.toString(),
            osVersion = "Android ${Build.VERSION.RELEASE}",
            deviceModel = "${Build.MANUFACTURER} ${Build.MODEL}",
            appLanguage = languageCode.uppercase(),
        )
    }
}

/**
 * Sends the message to `send-feedback`, which emails it to the station. [email]: typed in
 * the form (optional); [accessToken]: a registered listener's session, so the server can
 * use the account's email (1.5).
 */
class FeedbackService(private val client: OkHttpClient, private val endpoint: String = ENDPOINT) {
    @Serializable
    private data class Payload(val message: String, val device: DeviceInfo, val email: String? = null)

    suspend fun send(message: String, device: DeviceInfo, email: String? = null, accessToken: String? = null) = withContext(Dispatchers.IO) {
        val body = Json.encodeToString(Payload.serializer(), Payload(message, device, email)).toRequestBody("application/json".toMediaType())
        val request = Request.Builder().url(endpoint).post(body)
        if (accessToken != null) request.header("Authorization", "Bearer $accessToken")
        client.newCall(request.build()).execute().use {
            if (!it.isSuccessful) throw IOException("send-feedback: ${it.code}")
        }
    }

    companion object {
        const val ENDPOINT = "https://toqoqrshyutyezoyxvlj.supabase.co/functions/v1/send-feedback"
    }
}

/**
 * The form's state (`FeedbackViewModel.swift`). [account]: a registered listener's email
 * and a way to their session, when signed in (1.5).
 */
class FeedbackForm(
    private val service: FeedbackService,
    private val account: () -> Account? = { null },
    private val onSent: (success: Boolean, email: String) -> Unit = { _, _ -> },
) {
    data class Account(val email: String?, val accessToken: suspend () -> String?)

    enum class State { IDLE, SENDING, SENT, FAILED }

    private val _message = MutableStateFlow("")
    val message: StateFlow<String> = _message.asStateFlow()
    private val _state = MutableStateFlow(State.IDLE)
    val state: StateFlow<State> = _state.asStateFlow()

    /** Optional, so the station can ask about the details (1.5). */
    private val _email = MutableStateFlow("")
    val email: StateFlow<String> = _email.asStateFlow()

    fun edit(text: String) { _message.value = text }
    fun editEmail(text: String) { _email.value = text }

    /** A registered listener's email, when the account has one: used instead of the field. */
    val accountEmail: String? get() = account()?.email?.takeIf { it.isNotBlank() }

    val canSubmit get() = _message.value.trim().length >= 3 && _state.value != State.SENDING && isEmailValid(_email.value)

    suspend fun submit(device: DeviceInfo) {
        if (!canSubmit) return
        val signedIn = account()
        val typed = if (accountEmail == null) _email.value.trim() else ""
        val kind = when {
            accountEmail != null -> "account"
            typed.isEmpty() -> "none"
            else -> "typed"
        }
        _state.value = State.SENDING
        try {
            val token = signedIn?.let { runCatching { it.accessToken() }.getOrNull() }
            service.send(_message.value.trim(), device, typed.ifEmpty { null }, token)
            _message.value = ""
            _state.value = State.SENT
            onSent(true, kind)
        } catch (_: Exception) {
            _state.value = State.FAILED
            onSent(false, kind)
        }
    }

    companion object {
        private val emailPattern = Regex("^[^\\s@<>\",;]+@[^\\s@<>\",;]+\\.[^\\s@<>\",;]{2,}$")

        /** Empty, or something that looks like an email (as `FeedbackViewModel.looksLikeEmail`). */
        fun isEmailValid(text: String): Boolean = text.trim().let { it.isEmpty() || (it.length <= 254 && emailPattern.matches(it)) }
    }

    fun reset() { _state.value = State.IDLE }
}

private val successGreen = Theme.successGreen

/** Zpětná vazba (`FeedbackView.swift`). */
@Composable
fun FeedbackScreen(
    message: String,
    state: FeedbackForm.State,
    onEdit: (String) -> Unit,
    onSubmit: () -> Unit,
    onReset: () -> Unit,
    back: () -> Unit,
    email: String = "",
    onEditEmail: (String) -> Unit = {},
    /** A registered listener's email: shown instead of the field (1.5). */
    accountEmail: String? = null,
) {
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).contentColumn().padding(horizontal = Theme.Spacing.page).padding(top = 20.dp, bottom = Theme.Spacing.xl),
        verticalArrangement = Arrangement.spacedBy(Theme.Spacing.lg),
    ) {
        BackHeader(stringResource(R.string.settingsFeedbackTitle), stringResource(R.string.close), back)
        Text(stringResource(R.string.settingsFeedbackIntro), style = Theme.Typography.Copy.body, color = Theme.mutedText)
        if (state == FeedbackForm.State.SENT) {
            Box(Modifier.size(64.dp).background(successGreen.copy(alpha = 0.15f), CircleShape), contentAlignment = Alignment.Center) {
                Icon(Icons.Rounded.Check, null, tint = successGreen, modifier = Modifier.size(34.dp))
            }
            Row(
                Modifier.background(successGreen.copy(alpha = 0.15f), RoundedCornerShape(Theme.Radius.tile)).padding(horizontal = 12.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm),
            ) {
                Box(Modifier.size(10.dp).background(successGreen, CircleShape))
                Text(stringResource(R.string.sentBadge), style = Theme.Typography.Copy.bodyStrong, color = successGreen)
            }
            Text(stringResource(R.string.settingsFeedbackSent), style = Theme.Typography.Copy.link, color = Theme.textPrimary)
            SecondaryActionButton(stringResource(R.string.settingsFeedbackSendAnother), onClick = onReset)
        } else {
            // A shake when sending fails (library P12).
            val shake = remember { Animatable(0f) }
            LaunchedEffect(state) {
                if (state == FeedbackForm.State.FAILED) for (x in listOf(10f, -10f, 6f, -6f, 0f)) shake.animateTo(x)
            }
            Column(Modifier.offset(x = shake.value.dp), verticalArrangement = Arrangement.spacedBy(Theme.Spacing.lg)) {
                Column(verticalArrangement = Arrangement.spacedBy(Theme.Spacing.md)) {
                    Box(Modifier.fillMaxWidth().heightIn(min = 160.dp).background(Theme.hairline(0.08f), RoundedCornerShape(Theme.Radius.control)).padding(horizontal = 12.dp, vertical = Theme.Spacing.md)) {
                        val placeholder = stringResource(R.string.settingsFeedbackPlaceholder)
                        if (message.isEmpty()) Text(placeholder, style = Theme.Typography.Copy.reading, color = Theme.subtleText, modifier = Modifier.clearAndSetSemantics {})
                        BasicTextField(
                            message, onEdit,
                            enabled = state != FeedbackForm.State.SENDING,
                            textStyle = Theme.Typography.Copy.reading.copy(color = Theme.textPrimary),
                            cursorBrush = SolidColor(Theme.liveRed),
                            modifier = Modifier.fillMaxWidth().heightIn(min = 128.dp).semantics { contentDescription = placeholder },
                        )
                    }
                    ReplyEmailField(
                        email, onEditEmail, accountEmail, enabled = state != FeedbackForm.State.SENDING,
                        hint = stringResource(R.string.settingsFeedbackEmailHint),
                        accountNote = { stringResource(R.string.settingsFeedbackEmailAccount, it) },
                    )
                    PrimaryActionButton(
                        stringResource(if (state == FeedbackForm.State.SENDING) R.string.settingsFeedbackSending else R.string.settingsFeedbackSend),
                        enabled = message.trim().length >= 3 && state != FeedbackForm.State.SENDING && FeedbackForm.isEmailValid(email),
                        icon = Icons.AutoMirrored.Rounded.Send, onClick = onSubmit,
                    )
                }
                if (state == FeedbackForm.State.FAILED) {
                    Text(stringResource(R.string.settingsFeedbackFailed), style = Theme.Typography.Copy.body, color = Theme.statusError)
                }
            }
        }
    }
}

/**
 * An optional email so the station can get back to the listener (`ReplyEmailField.swift`):
 * Zpětná vazba (1.5) and Vzkaz (1.8). A registered listener's account email instead of the field.
 */
@Composable
fun ReplyEmailField(
    email: String,
    onEdit: (String) -> Unit,
    accountEmail: String?,
    enabled: Boolean = true,
    hint: String,
    accountNote: @Composable (String) -> String,
) {
    if (accountEmail != null) {
        Row(verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
            Icon(Icons.Outlined.Email, contentDescription = null, tint = Theme.mutedText, modifier = Modifier.size(16.dp).padding(top = 2.dp))
            Text(accountNote(accountEmail), style = Theme.Typography.Copy.label, color = Theme.mutedText)
        }
        return
    }
    val label = stringResource(R.string.settingsFeedbackEmailLabel)
    Column(verticalArrangement = Arrangement.spacedBy(Theme.Spacing.sm)) {
        Text(label, style = Theme.Typography.Copy.link, color = Theme.textPrimary, modifier = Modifier.clearAndSetSemantics {})
        Box(
            Modifier.fillMaxWidth().heightIn(min = 48.dp).background(Theme.hairline(0.08f), RoundedCornerShape(Theme.Radius.control)).padding(horizontal = 12.dp),
            contentAlignment = Alignment.CenterStart,
        ) {
            if (email.isEmpty()) Text(stringResource(R.string.settingsFeedbackEmailPlaceholder), style = Theme.Typography.Copy.reading, color = Theme.subtleText, modifier = Modifier.clearAndSetSemantics {})
            BasicTextField(
                email, onEdit,
                enabled = enabled,
                singleLine = true,
                textStyle = Theme.Typography.Copy.reading.copy(color = Theme.textPrimary),
                cursorBrush = SolidColor(Theme.liveRed),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email, autoCorrectEnabled = false, capitalization = KeyboardCapitalization.None),
                // Named by its label (the visible one is hidden from TalkBack, so it's said once).
                modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp).semantics { contentDescription = label },
            )
        }
        if (FeedbackForm.isEmailValid(email)) {
            Text(hint, style = Theme.Typography.Copy.label, color = Theme.mutedText)
        } else {
            Text(stringResource(R.string.settingsFeedbackEmailInvalid), style = Theme.Typography.Copy.label, color = Theme.statusError)
        }
    }
}
