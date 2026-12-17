package cz.slowdownradijo.app.ui

import android.graphics.Bitmap
import android.graphics.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.unit.dp
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.github.takahirom.roborazzi.RobolectricDeviceQualifiers
import com.github.takahirom.roborazzi.captureRoboImage
import cz.slowdownradijo.app.account.AccountService
import cz.slowdownradijo.app.account.AccountService.SignInMethod
import cz.slowdownradijo.app.account.AccountService.State
import cz.slowdownradijo.app.chat.ChatMessage
import cz.slowdownradijo.app.chat.ChatService
import cz.slowdownradijo.app.hof.HallOfFame
import cz.slowdownradijo.app.hof.HallOfFameContent
import cz.slowdownradijo.app.hof.HallOfFamePreview
import cz.slowdownradijo.app.hof.HallOfFameUi
import cz.slowdownradijo.app.hof.HofAnnounced
import cz.slowdownradijo.app.hof.HofAnnouncement
import cz.slowdownradijo.app.hof.HofAward
import cz.slowdownradijo.app.hof.HofBadge
import cz.slowdownradijo.app.hof.HofBadgeDetail
import cz.slowdownradijo.app.hof.HofBadgeSheetContent
import cz.slowdownradijo.app.hof.HofChatCard
import cz.slowdownradijo.app.hof.HofColors
import cz.slowdownradijo.app.hof.HofCongratsContent
import cz.slowdownradijo.app.hof.HofHomeRow
import cz.slowdownradijo.app.hof.HofKind
import cz.slowdownradijo.app.hof.HofRace
import cz.slowdownradijo.app.hof.HofTheme
import cz.slowdownradijo.app.hof.HofUserCard
import cz.slowdownradijo.app.hof.MyHallOfFame
import cz.slowdownradijo.app.hof.StoryRenderer
import cz.slowdownradijo.app.hof.StoryTexts
import cz.slowdownradijo.app.l10n.AppLanguage
import cz.slowdownradijo.app.l10n.ProvideAppLanguage
import cz.slowdownradijo.app.profile.ProfileActions
import cz.slowdownradijo.app.profile.ProfileContent
import cz.slowdownradijo.app.stats.PeriodStanding
import cz.slowdownradijo.app.stats.StatsContent
import cz.slowdownradijo.app.stats.StatsPeriod
import cz.slowdownradijo.app.stats.StatsSummary
import cz.slowdownradijo.app.stats.StatsUi
import cz.slowdownradijo.app.ui.components.LocalAnimationsEnabled
import cz.slowdownradijo.app.ui.theme.SlowDownTheme
import cz.slowdownradijo.app.ui.theme.Theme
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File
import java.time.Instant
import java.time.LocalDate

/** Síň slávy (1.7): Statistiky, the page, Profil, the chat, the congratulation and the story. */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(qualifiers = RobolectricDeviceQualifiers.Pixel7)
class HallOfFameScreenshotTest {
    @get:Rule val compose = createComposeRule()

    private val now = Instant.parse("2026-12-03T10:00:00Z")

    private fun capture(name: String, language: AppLanguage = AppLanguage.CS, tall: Boolean = false, background: androidx.compose.ui.graphics.Color? = null, padded: Boolean = true, content: @Composable () -> Unit) {
        if (tall) org.robolectric.RuntimeEnvironment.setQualifiers("+h1600dp")
        compose.setContent {
            CompositionLocalProvider(LocalAnimationsEnabled provides false) {
                ProvideAppLanguage(language) {
                    SlowDownTheme {
                        Box(Modifier.fillMaxSize().background(background ?: Theme.background).then(if (padded) Modifier.padding(20.dp) else Modifier)) { content() }
                    }
                }
            }
        }
        compose.onRoot().captureRoboImage("src/test/screenshots/$name.png")
    }

    private fun award(kind: String, period: String, place: Int, name: String?, value: Long, user: String? = name) = HofAward(kind, period, place, user, name, value)

    private val hall = HallOfFame(
        awards = listOf(
            award("listener_month", "2026-11-01", 1, "jazzova_sova", 96 * 3600 + 1200),
            award("listener_month", "2026-11-01", 2, "vinylovy_tom", 88 * 3600),
            award("listener_month", "2026-11-01", 3, null, 80 * 3600),
            award("chat_month", "2026-11-01", 1, "karolina.pivnivila", 214),
            award("chat_month", "2026-11-01", 2, "marty", 180),
            award("chat_month", "2026-11-01", 3, "nela", 151),
            award("listener_month", "2026-10-01", 1, "basový_kuba", 91 * 3600),
            award("listener_month", "2026-10-01", 2, "jazzova_sova", 85 * 3600),
            award("chat_month", "2026-10-01", 1, "nela", 190),
            award("listener_year", "2025-01-01", 1, "night_owl", 820 * 3600),
            award("chat_year", "2025-01-01", 1, "marty", 2400),
            award("listener_month", "2025-12-01", 1, "night_owl", 101 * 3600),
            award("chat_month", "2025-12-01", 1, "marty", 260),
        ),
        announced = listOf(
            HofAnnounced("2026-11-01", false, "2026-12-01T06:00:00+00:00"),
            HofAnnounced("2026-10-01", false, "2026-11-01T06:00:00+00:00"),
            HofAnnounced("2025-12-01", true, "2026-01-01T06:00:00+00:00"),
        ),
    )

    private val mine = MyHallOfFame(
        hidden = false, eligible = true,
        awards = listOf(
            award("listener_month", "2026-11-01", 1, "jazzova_sova", 96 * 3600 + 1200),
            award("listener_month", "2026-08-01", 1, "jazzova_sova", 77 * 3600),
            award("listener_month", "2026-10-01", 2, "jazzova_sova", 85 * 3600),
        ),
        race = MyHallOfFame.Races(
            month = "2026-12-01", year = "2026-01-01",
            listeningMonth = HofRace(value = 9 * 3600, rank = 3, leader = 14 * 3600, ahead = 11 * 3600 + 1800),
            listeningYear = HofRace(value = 690 * 3600, rank = 2, leader = 740 * 3600, ahead = 740 * 3600),
            chatMonth = HofRace(value = 12, rank = 9, leader = 80, ahead = 15),
        ),
    )

    private val ui = HallOfFameUi(hall, loadFailed = false, signedIn = true, hasNickname = true, mine = mine, now = now)

    @Test fun statsPreviewAndYear() = capture("hof_stats_week_cs", tall = true, padded = false) {
        val summary = StatsSummary(
            todaySeconds = 3600, totalSeconds = 690 * 3600, listeningDays = 200,
            periods = mapOf(
                StatsPeriod.WEEK to PeriodStanding(seconds = 8 * 3600, rank = 4, ranked = 128, isOpen = true, aheadSeconds = 9 * 3600, behindSeconds = 7 * 3600),
                StatsPeriod.YEAR to PeriodStanding(seconds = 690 * 3600, rank = 7, ranked = 900, isOpen = true, aheadSeconds = 702 * 3600, behindSeconds = 650 * 3600),
            ),
        )
        Column(Modifier.verticalScroll(rememberScrollState()).padding(horizontal = 20.dp)) {
            StatsContent(StatsUi(summary, enabled = true, measuring = true, communityUnlocked = true, loadFailed = false), {}, {}, hallOfFame = hall)
        }
    }.also {
        compose.onNodeWithText("Rok").performClick()
        compose.waitForIdle()
        compose.onRoot().captureRoboImage("src/test/screenshots/hof_stats_year_cs.png")
    }

    @Test fun preview() = capture("hof_preview_cs") { HallOfFamePreview(hall) {} }

    @Test fun page() = capture("hof_page_cs", tall = true) {
        Column(Modifier.verticalScroll(rememberScrollState())) { HallOfFameContent(ui) }
    }

    @Test fun pageEnglish() = capture("hof_page_en", AppLanguage.EN, tall = true) {
        Column(Modifier.verticalScroll(rememberScrollState())) { HallOfFameContent(ui) }
    }

    /** 1 January: the year's winner on top. */
    @Test fun pageYearHero() = capture("hof_page_year_cs", tall = true) {
        Column(Modifier.verticalScroll(rememberScrollState())) {
            HallOfFameContent(ui.copy(now = Instant.parse("2026-01-02T10:00:00Z"), mine = null, signedIn = false))
        }
    }

    @Test fun pageEmpty() = capture("hof_page_empty_cs") {
        HallOfFameContent(HallOfFameUi(HallOfFame(), loadFailed = false, signedIn = false, hasNickname = false, mine = null, now = now))
    }

    @Test fun profileAwards() = capture("hof_profile_cs", tall = true) {
        val me = AccountService.Me(userId = "u1", nickname = "jazzova_sova", registeredAtText = "2026-01-07T09:00:00+00:00")
        Column(Modifier.verticalScroll(rememberScrollState())) {
            ProfileContent(State.SignedIn(SignInMethod.APPLE, "sova@example.cz", me), busy = false, ProfileActions(hallOfFame = mine), now)
        }
    }

    @Test fun badgeDetail() = capture("hof_badge_detail_cs", tall = true, padded = false) {
        HofBadgeDetail(HofKind.LISTENER_MONTH, mine, onBack = {}, onSaveStory = {})
    }

    @Test fun badgeDetailLocked() = capture("hof_badge_detail_locked_cs", padded = false) {
        HofBadgeDetail(HofKind.CHAT_YEAR, mine, onBack = {}, onSaveStory = {})
    }

    private val monthCard = HofAnnouncement(
        "2026-11-01", false, "2026-12-01T06:00:00+00:00",
        listOf(hall.awards[0], hall.awards[3]),
    )

    private val yearCard = HofAnnouncement(
        "2025-12-01", true, "2026-01-01T06:00:00+00:00",
        listOf(hall.awards[9], hall.awards[10], hall.awards[11], hall.awards[12]),
    )

    @Test fun chatCardMonth() = capture("hof_chat_month_cs", background = Theme.statsCard) { HofChatCard(monthCard, viewerId = null, onSaveStory = {}, onOpenHallOfFame = {}) }

    @Test fun chatCardMonthWinner() = capture("hof_chat_month_winner_cs", background = Theme.statsCard) { HofChatCard(monthCard, viewerId = "jazzova_sova", onSaveStory = {}, onOpenHallOfFame = {}) }

    @Test fun chatCardYear() = capture("hof_chat_year_cs", tall = true, background = Theme.statsCard) { HofChatCard(yearCard, viewerId = null, onSaveStory = {}, onOpenHallOfFame = {}) }

    @Test fun chatCardYearEnglish() = capture("hof_chat_year_en", AppLanguage.EN, tall = true, background = Theme.statsCard) { HofChatCard(yearCard, viewerId = null, onSaveStory = {}, onOpenHallOfFame = {}) }

    /** The card in the stream, the badge next to the winner's name. */
    @Test fun chatStream() = capture("hof_chat_stream_cs", tall = true, padded = false) {
        val messages = listOf(
            ChatMessage(id = 1, userId = "u9", authorName = "marty", body = "Dobrou noc!", showId = "nocni-linka", showTitle = "Noční linka", createdAtText = "2026-11-30T22:10:00Z"),
            ChatMessage(id = 2, userId = "jazzova_sova", authorName = "jazzova_sova", body = "Díky všem, to je paráda!", showId = "morning-coffee", showTitle = "Morning Coffee", createdAtText = "2026-12-01T06:20:00Z"),
            ChatMessage(id = 3, userId = "u7", authorName = "nela", body = "Gratuluju!", showId = "morning-coffee", showTitle = "Morning Coffee", createdAtText = "2026-12-01T06:25:00Z"),
        )
        val state = ChatService.State(
            messages = messages, loaded = true, lastSeenId = 3, announcements = listOf(monthCard),
            badges = mapOf("jazzova_sova" to HofBadge("jazzova_sova", "listener_month", "2026-11-01", 96 * 3600)),
        )
        cz.slowdownradijo.app.chat.ChatContent(
            state = state, show = null, writer = cz.slowdownradijo.app.chat.ChatWriter.of(State.Loading, now), draft = "",
            onDraft = {}, onSend = { _, _ -> }, onRetry = {}, onClose = {}, onRules = {}, onSeen = {},
            showLabel = { _, title, _ -> cz.slowdownradijo.app.chat.ChatTimeline.ShowLabel("07:00", title ?: "") },
            now = Instant.parse("2026-12-01T06:30:00Z"),
        )
    }

    @Test fun homeRow() = capture("hof_home_row_cs") {
        Column { HofHomeRow(monthCard, viewerId = "jazzova_sova", onOpen = {}) }
    }

    @Test fun badgeSheetOther() = capture("hof_badge_sheet_cs", background = HofTheme.purple) {
        HofBadgeSheetContent(
            HofBadge("u1", "listener_month", "2026-11-01", 96 * 3600 + 1200), "jazzova_sova",
            HofUserCard("u1", "jazzova_sova", listOf(hall.awards[0], award("listener_month", "2026-08-01", 1, "jazzova_sova", 77 * 3600), award("chat_month", "2026-05-01", 1, "jazzova_sova", 120))),
            isSelf = false, onSaveStory = {}, onOpenHallOfFame = {},
        )
    }

    @Test fun badgeSheetSelf() = capture("hof_badge_sheet_self_cs", background = HofTheme.purple) {
        HofBadgeSheetContent(HofBadge("u1", "listener_year", "2025-01-01", 820 * 3600), "night_owl", null, isSelf = true, onSaveStory = {}, onOpenHallOfFame = {})
    }

    @Test fun congrats() = capture("hof_congrats_cs", background = HofTheme.purple) {
        HofCongratsContent(hall.awards[0], "jazzova_sova", onSaveStory = {}, onLater = {})
    }

    @Test fun congratsEnglish() = capture("hof_congrats_en", AppLanguage.EN, background = HofTheme.purple) {
        HofCongratsContent(hall.awards[3], "karolina.pivnivila", onSaveStory = {}, onLater = {})
    }

    /** The story video's frames, drawn as the encoder gets them (MediaCodec itself needs a phone). */
    @Test fun storyFrames() {
        org.robolectric.RuntimeEnvironment.setQualifiers("cs")
        val context = ApplicationProvider.getApplicationContext<android.content.Context>()
        for ((name, kind, period, value, who) in listOf(
            Story("hof_story_listener_cs", HofKind.LISTENER_MONTH, LocalDate.of(2026, 11, 1), 96L * 3600 + 1200, "jazzova_sova"),
            Story("hof_story_chat_year_cs", HofKind.CHAT_YEAR, LocalDate.of(2026, 1, 1), 2400L, "karolina.pivnivila"),
        )) {
            val texts = StoryTexts.of(context, english = false, kind, period, value, who)
            val renderer = StoryRenderer(context, texts, HofColors.of(kind))
            val bitmap = Bitmap.createBitmap(540, 960, Bitmap.Config.ARGB_8888)
            renderer.draw(Canvas(bitmap), 5.0)
            File("src/test/screenshots/$name.png").outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
            // Mid-animation: still draws (the medal popping, the band over the logo).
            renderer.draw(Canvas(bitmap), 0.9)
        }
    }

    private data class Story(val name: String, val kind: HofKind, val period: LocalDate, val value: Long, val who: String)
}
