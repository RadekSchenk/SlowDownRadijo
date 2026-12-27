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
import cz.slowdownradijo.app.account.AccountService
import cz.slowdownradijo.app.account.AccountService.SignInMethod
import cz.slowdownradijo.app.account.AccountService.State
import cz.slowdownradijo.app.l10n.AppLanguage
import cz.slowdownradijo.app.l10n.ProvideAppLanguage
import cz.slowdownradijo.app.profile.ChatRulesScreen
import cz.slowdownradijo.app.profile.EmailSignInScreen
import cz.slowdownradijo.app.profile.HiddenUsersScreen
import cz.slowdownradijo.app.profile.NicknameEditScreen
import cz.slowdownradijo.app.profile.NicknameSetup
import cz.slowdownradijo.app.profile.NicknameStatus
import cz.slowdownradijo.app.profile.ProfileActions
import cz.slowdownradijo.app.profile.ProfileContent
import cz.slowdownradijo.app.ui.components.LocalAnimationsEnabled
import cz.slowdownradijo.app.ui.theme.SlowDownTheme
import cz.slowdownradijo.app.ui.theme.Theme
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.time.Instant

/** The Profil tab's states (Figma page "Profil"), on a Pixel 7. */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(qualifiers = RobolectricDeviceQualifiers.Pixel7)
class ProfileScreenshotTest {
    @get:Rule val compose = createComposeRule()

    private val now = Instant.parse("2026-11-18T14:30:00Z")
    private val listener = AccountService.Me(userId = "u1", nickname = "vinylovy_tom")

    private fun capture(name: String, language: AppLanguage = AppLanguage.CS, padded: Boolean = true, tall: Boolean = false, content: @Composable () -> Unit) {
        if (tall) org.robolectric.RuntimeEnvironment.setQualifiers("+h1400dp")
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

    @Test fun signedOut() = capture("profile_signed_out_cs") { ProfileContent(State.SignedOut, busy = false, ProfileActions(), now) }

    private val savedSongs = listOf("Herbie Hancock" to "No Means Yes", "Samuel Jonathan Johnson" to "My Music", "Jalen Ngonda" to "Anyone In Love", "Zhané" to "Vibe",
        "Dames Brown" to "What Would You Do? (feat. Andrés & Amp Fiddler)").mapIndexed { index, (artist, title) ->
        cz.slowdownradijo.app.data.SavedSong(artist, title, showName = "Beat Brunch", playedAt = now.minusSeconds(86_400L * index))
    }
    private val songActions = cz.slowdownradijo.app.shows.SongActions(saved = savedSongs.map { it.key }.toSet())

    @Test fun signedOutWithSavedSongs() = capture("profile_signed_out_saved_cs", tall = true) { ProfileContent(State.SignedOut, busy = false, ProfileActions(savedSongs = savedSongs), now) }

    @Test fun savedSongs() = capture("saved_songs_cs", padded = false) { cz.slowdownradijo.app.profile.SavedSongsScreen(savedSongs, songActions, onSignIn = null) {} }

    @Test fun savedSongsWithoutAccountEnglish() = capture("saved_songs_no_account_en", AppLanguage.EN, padded = false) { cz.slowdownradijo.app.profile.SavedSongsScreen(savedSongs, songActions, onSignIn = {}) {} }

    @Test fun savedSongsEmpty() = capture("saved_songs_empty_cs", padded = false) { cz.slowdownradijo.app.profile.SavedSongsScreen(emptyList(), songActions, onSignIn = {}) {} }

    @Test fun signedOutEnglish() = capture("profile_signed_out_en", AppLanguage.EN) { ProfileContent(State.SignedOut, busy = false, ProfileActions(), now) }

    private val slowrider = listener.copy(registeredAtText = "2026-11-07T09:00:00+00:00", chatMessagesCount = 48, voiceMessagesCount = 3)
    private val stats = cz.slowdownradijo.app.profile.SlowrideStats(
        310_440,
        listOf(
            cz.slowdownradijo.app.stats.StatsSummary.ShowShare("diggin-time", "Diggin' Time", "DJ Magič", null, "ShowArtDigginTime", 115_200, 0.52),
            cz.slowdownradijo.app.stats.StatsSummary.ShowShare("beat-brunch", "Beat Brunch", "Jaro Cossiga", null, "ShowArtBeatBrunch", 75_600, 0.34),
            cz.slowdownradijo.app.stats.StatsSummary.ShowShare("weekend-aftertaste", "Weekend Aftertaste", null, null, "ShowArtWeekendAftertaste", 32_400, 0.14),
        ),
    )

    @Test fun signedIn() = capture("profile_signed_in_cs", tall = true) {
        ProfileContent(State.SignedIn(SignInMethod.APPLE, "tom@example.cz", slowrider), busy = false, ProfileActions(savedSongs = savedSongs), now, stats)
    }

    @Test fun anonymousWriter() = capture("profile_anonymous_cs", tall = true) {
        ProfileContent(State.Anonymous(listener.copy(isAnonymous = true, nicknameLocked = true)), busy = false, ProfileActions(), now)
    }

    @Test fun superadmin() = capture("profile_superadmin_cs", tall = true) {
        ProfileContent(State.SignedIn(SignInMethod.EMAIL, "radek@example.cz", slowrider.copy(nickname = "radek", isAdmin = true, isSuperadmin = true)), busy = false, ProfileActions(), now, stats)
    }

    @Test fun registerToChangeNickname() = capture("profile_register_nickname_cs", padded = false) {
        cz.slowdownradijo.app.profile.RegisterContent("nickname_change", "vinylovy_tom", busy = false, ProfileActions(), onDismiss = {})
    }

    @Test fun adminModerators() = capture("admin_moderators_cs", padded = false) {
        cz.slowdownradijo.app.profile.AdminModeratorsScreen(
            listOf(
                cz.slowdownradijo.app.profile.ModeratorRow("dj-pufaz", "DJ Pufaz", "Propojený · Morning Coffee, Noční linka", pending = false, linked = true),
                cz.slowdownradijo.app.profile.ModeratorRow("philip-tbc", "Philip TBC", "Pozvánka čeká, platí do 25. 11. 2026", pending = true, linked = false),
                cz.slowdownradijo.app.profile.ModeratorRow("cube-positive", "Cube Positive", "Bez účtu", pending = false, linked = false),
            ),
            onOpen = {}, onInvite = {}, back = {},
        )
    }

    @Test fun adminInviteReady() = capture("admin_invite_ready_cs", padded = false) {
        cz.slowdownradijo.app.profile.AdminInviteReadyScreen(
            cz.slowdownradijo.app.chat.ChatAdmin.Invite("a1b2c3d4e5f6", "2026-11-25T14:30:00Z", "cube-positive"), "Cube Positive",
            onShare = {}, onCopy = {}, back = {},
        )
    }

    @Test fun host() = capture("profile_dj_cs") {
        ProfileContent(State.SignedIn(SignInMethod.GOOGLE, null, AccountService.Me(userId = "d", hostId = "dj-pufaz", hostName = "DJ Pufaz", role = "dj", isModerator = true)), busy = false, ProfileActions(), now)
    }

    @Test fun muted() = capture("profile_muted_cs") {
        ProfileContent(State.SignedIn(SignInMethod.EMAIL, "tom@example.cz", listener.copy(mutedUntilText = "2026-11-19T07:04:00+00:00")), busy = false, ProfileActions(), now)
    }

    @Test fun nicknameSetupTaken() = capture("profile_nickname_setup_cs") {
        NicknameSetup(ProfileActions(), initial = "Vinylovy_Tom", initialStatus = NicknameStatus.TAKEN)
    }

    @Test fun nicknameCooldown() = capture("profile_nickname_cooldown_cs", padded = false) {
        NicknameEditScreen(listener.copy(nicknameNextChangeAtText = "2026-11-19T07:04:00+00:00"), ProfileActions(), back = {}, now = now)
    }

    @Test fun emailCodeInvalid() = capture("profile_email_code_cs", padded = false) {
        EmailSignInScreen(
            sendCode = { AccountService.EmailCodeRequest(it, false) },
            verify = { _, _ -> },
            back = {}, onSignedIn = {},
            initialRequest = AccountService.EmailCodeRequest("tom@example.cz", false),
            initialCode = "481902", initialCodeInvalid = true,
        )
    }

    @Test fun hiddenUsers() = capture("profile_hidden_users_cs", padded = false) {
        HiddenUsersScreen(listOf(AccountService.HiddenUser("x", "brancikovac")), onShow = {}, back = {})
    }

    @Test fun rules() = capture("profile_rules_cs", padded = false) { ChatRulesScreen(back = {}) }
}
