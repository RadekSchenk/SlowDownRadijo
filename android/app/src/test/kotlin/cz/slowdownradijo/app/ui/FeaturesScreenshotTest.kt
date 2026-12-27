package cz.slowdownradijo.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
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
import cz.slowdownradijo.app.feedback.FeedbackForm
import cz.slowdownradijo.app.feedback.FeedbackScreen
import cz.slowdownradijo.app.home.AnalyticsConsentCard
import cz.slowdownradijo.app.l10n.AppLanguage
import cz.slowdownradijo.app.l10n.ProvideAppLanguage
import cz.slowdownradijo.app.message.MessageActions
import cz.slowdownradijo.app.message.MessageContent
import cz.slowdownradijo.app.message.MessageUi
import cz.slowdownradijo.app.message.VoiceMessageState
import cz.slowdownradijo.app.news.NewsDetailScreen
import cz.slowdownradijo.app.news.NewsListScreen
import cz.slowdownradijo.app.news.NewsPost
import cz.slowdownradijo.app.news.NewsService
import cz.slowdownradijo.app.news.NewsStore
import cz.slowdownradijo.app.ui.components.LocalAnimationsEnabled
import cz.slowdownradijo.app.ui.theme.SlowDownTheme
import cz.slowdownradijo.app.ui.theme.Theme
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import java.io.File

/** Vzkaz, Novinky, Zpětná vazba and the consent card, on a Pixel 7. */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(qualifiers = RobolectricDeviceQualifiers.Pixel7)
class FeaturesScreenshotTest {
    @get:Rule val compose = createComposeRule()

    private fun capture(name: String, language: AppLanguage = AppLanguage.CS, content: @Composable () -> Unit) {
        compose.setContent {
            CompositionLocalProvider(LocalAnimationsEnabled provides false) {
                ProvideAppLanguage(language) {
                    SlowDownTheme { Box(Modifier.fillMaxSize().background(Theme.background)) { content() } }
                }
            }
        }
        compose.onRoot().captureRoboImage("src/test/screenshots/$name.png")
    }

    private val levels = listOf(0.35f, 0.7f, 0.55f, 0.9f, 0.6f, 0.8f, 0.45f, 0.95f, 0.65f, 0.5f, 0.85f, 0.4f, 0.75f) + List(5) { 0f }

    @Composable
    private fun message(ui: MessageUi) = Column(Modifier.padding(20.dp)) { MessageContent(ui, MessageActions()) }

    @Test fun messageReady() = capture("message_ready_cs") { message(MessageUi(VoiceMessageState.Ready)) }

    @Test fun messageRecording() = capture("message_recording_cs") { message(MessageUi(VoiceMessageState.Recording, elapsed = 23.4, levels = levels)) }

    @Test fun messageRecorded() = capture("message_recorded_cs") {
        message(MessageUi(VoiceMessageState.Recorded(File("x.m4a"), 38.0), levels = levels, isPlaying = true, playbackProgress = 0.55))
    }

    /** 1.8: a registered listener sees their account's email instead of the field. */
    @Test fun messageRecordedAccount() = capture("message_recorded_account_cs") {
        message(MessageUi(VoiceMessageState.Recorded(File("x.m4a"), 38.0), levels = levels, accountEmail = "posluchac@example.com"))
    }

    @Test fun messageRecordedInvalidEmail() = capture("message_recorded_email_invalid_cs") {
        message(MessageUi(VoiceMessageState.Recorded(File("x.m4a"), 38.0), levels = levels, email = "posluchac@"))
    }

    @Test fun messageSentEnglish() = capture("message_sent_en", AppLanguage.EN) { message(MessageUi(VoiceMessageState.Sent)) }

    private val posts = NewsService.parse(javaClass.classLoader!!.getResource("web/posts.json")!!.readText())

    @Test fun newsList() = capture("news_cs") { NewsListScreen(NewsStore.State.Loaded(posts), true, {}, {}, {}) }

    @Test fun newsDetail() = capture("news_detail_cs") { NewsDetailScreen(posts[2], {}) }

    /** Links in a post: `<a href>` with its own text, long addresses that wrap, `www.` without https. */
    @Test fun newsDetailLinks() = capture("news_detail_links_cs") {
        NewsDetailScreen(
            NewsPost(
                1, java.time.Instant.parse("2026-12-20T09:00:00Z"), "Vyhraj 3 ceny pro slowridery",
                """<p>Soutěž běží pro naše slowridery na <a href="https://slowdownradijo.cz/podpora/">platformách herohero / patreon / forendors</a>.</p>""" +
                    """<p>herohero: <a href="https://herohero.co/slowdownradijo/invites/SOUTEZ3CENY">https://herohero.co/slowdownradijo/invites/SOUTEZ3CENY</a></p>""" +
                    """<p>patreon: https://www.patreon.com/SLOWDOWNRADIJO/redeem/B4422</p>""" +
                    """<p>Výherce vylosujeme během vysílání Morning Coffee (7:00–10:00).<br>info: www.canna-cz.com</p>""",
                null,
            ),
            {},
        )
    }

    @Test fun feedback() = capture("feedback_cs") { FeedbackScreen("Super appka, jen bych chtěl…", FeedbackForm.State.FAILED, {}, {}, {}, {}) }

    @Test fun feedbackEmail() = capture("feedback_email_cs") {
        FeedbackScreen("Super appka, jen bych chtěl…", FeedbackForm.State.IDLE, {}, {}, {}, {}, email = "posluchac@")
    }

    @Test fun feedbackAccount() = capture("feedback_account_cs") {
        FeedbackScreen("Super appka, jen bych chtěl…", FeedbackForm.State.IDLE, {}, {}, {}, {}, accountEmail = "radek@example.com")
    }

    @Test fun listen() = capture("listen_cs") { cz.slowdownradijo.app.menu.ListenScreen({}) }

    @Test fun about() = capture("about_cs") { cz.slowdownradijo.app.menu.AboutScreen({}) }

    private val days = cz.slowdownradijo.app.data.ScheduleStore.parse(File("../../SlowDownRadijo/Resources/schedule.json").readText())
    private val showInfo = cz.slowdownradijo.app.data.ShowInfo.parse(File("../../SlowDownRadijo/Resources/hosts.json").readText())
    private val wednesday = java.time.Instant.parse("2026-12-02T07:30:00Z")

    @Test fun showPage() = capture("show_page_cs") {
        val show = days.flatMap { it.shows }.first { it.id == "beat-brunch-s-jaro-cossiga" }
        cz.slowdownradijo.app.shows.ShowDetailContent(show, showInfo, days, wednesday, isOnAir = false, isFollowing = true, onBell = {}, onHost = {})
    }

    @Test fun showPageTwoHostsEnglish() = capture("show_page_en", AppLanguage.EN) {
        val show = days.flatMap { it.shows }.first { it.id == "grind-time" }
        cz.slowdownradijo.app.shows.ShowDetailContent(show, showInfo, days, wednesday, isOnAir = true, isFollowing = false, onBell = {}, onHost = {})
    }

    // Tracklist (1.8)

    private fun broadcast(day: Int, songs: Int) =
        cz.slowdownradijo.app.data.TracklistBroadcast(java.time.Instant.parse("2026-12-%02dT08:00:00Z".format(day)), java.time.Instant.parse("2026-12-%02dT11:00:00Z".format(day)), songs)

    private fun song(artist: String, title: String, from: String, to: String) = cz.slowdownradijo.app.data.RecognizedTrack(
        "beat-brunch-s-jaro-cossiga", java.time.Instant.parse("2026-12-02T08:00:00Z"), java.time.Instant.parse("2026-12-02T11:00:00Z"), artist, title,
        playedAt = java.time.Instant.parse("2026-12-02T$from:00Z"), lastHeardAt = java.time.Instant.parse("2026-12-02T$to:00Z"),
    )

    private val songs = listOf(
        song("Donald Byrd", "Wind Parade", "08:02", "08:08"),
        song("Gwen McCrae", "Funky Sensation", "08:09", "08:14"),
        song("The Supreme Jubilees", "It'll All Be Over", "08:31", "08:35"),
        song("Tyler, The Creator", "SMUCKERS (feat. Lil Wayne and Kanye West)", "08:36", "08:41"),
    )

    private fun tracklist(name: String, now: String, language: AppLanguage = AppLanguage.CS) = capture(name, language) {
        val show = days.flatMap { it.shows }.first { it.id == "beat-brunch-s-jaro-cossiga" }
        val airings = listOf(broadcast(2, 4), broadcast(1, 31)).map { cz.slowdownradijo.app.data.TracklistEpisode(it) }
        cz.slowdownradijo.app.shows.ShowDetailContent(
            show, showInfo, days, java.time.Instant.parse(now), isOnAir = false, isFollowing = false, onBell = {}, onHost = {},
            tracklist = cz.slowdownradijo.app.shows.TracklistUi(isOpen = true, episodes = airings, day = airings[0].day, open = airings[0].startsAt, tracks = songs),
            tracklistActions = cz.slowdownradijo.app.shows.TracklistActions(songs = cz.slowdownradijo.app.shows.SongActions(saved = setOf("gwen mccrae|funky sensation"))),
        )
    }

    @Test fun showTracklist() = tracklist("show_tracklist_cs", "2026-12-02T20:00:00Z")

    @Test fun showTracklistLiveEnglish() = tracklist("show_tracklist_live_en", "2026-12-02T08:41:30Z", AppLanguage.EN)

    /** A day of The Best of Slow Down: several broadcasts, one open. */
    @Test fun showTracklistDay() = capture("show_tracklist_day_cs") {
        val show = days.flatMap { it.shows }.first { it.id == "the-best-of-slow-down" }
        fun at(hour: Int) = java.time.Instant.parse("2026-12-02T00:00:00Z").plusSeconds(hour * 3600L)
        fun episode(from: Int, to: Int) = cz.slowdownradijo.app.data.TracklistEpisode(cz.slowdownradijo.app.data.TracklistBroadcast(at(from), at(to), 30))
        val list = listOf(episode(20, 23), episode(16, 19), episode(11, 12)) +
            (1..9).map { cz.slowdownradijo.app.data.TracklistEpisode(cz.slowdownradijo.app.data.TracklistBroadcast(at(11 - 24 * it), at(12 - 24 * it), 12)) }
        val tracks = listOf(20 to 30, 16 to 28, 11 to 12).flatMap { (from, count) ->
            (0 until count).map {
                val played = at(from).plusSeconds(it * 330L)
                cz.slowdownradijo.app.data.RecognizedTrack(show.id, at(from), at(from + 3), "Interpret $it", "Skladba $it", playedAt = played, lastHeardAt = played.plusSeconds(200))
            }
        }
        cz.slowdownradijo.app.shows.ShowDetailContent(
            show, showInfo, days, java.time.Instant.parse("2026-12-03T10:00:00Z"), isOnAir = false, isFollowing = false, onBell = {}, onHost = {},
            tracklist = cz.slowdownradijo.app.shows.TracklistUi(isOpen = true, episodes = list, day = list[0].day, open = at(16), tracks = tracks),
        )
    }

    private val africa = "africa-incorporated-s-chuck-diesal"

    /** A show that repeats: one episode of the day, its label and when it's on again. */
    @Test fun showTracklistPremiere() = capture("show_tracklist_premiere_cs") {
        val show = days.flatMap { it.shows }.first { it.id == africa }
        val start = java.time.Instant.parse("2026-12-24T14:00:00Z")
        val rules = cz.slowdownradijo.app.data.Reruns.parse(File("../../SlowDownRadijo/Resources/reruns.json").readText())
        val now = java.time.Instant.parse("2026-12-24T18:00:00Z")
        val airing = cz.slowdownradijo.app.data.TracklistBroadcast(start, start.plusSeconds(3600), 1)
        val list = cz.slowdownradijo.app.data.Tracklist.episodes(africa, listOf(airing), emptyMap(), rules, now)
        cz.slowdownradijo.app.shows.ShowDetailContent(
            show, showInfo, days, now, isOnAir = false, isFollowing = false, onBell = {}, onHost = {},
            tracklist = cz.slowdownradijo.app.shows.TracklistUi(
                isOpen = true, episodes = list, day = list[0].day, open = start,
                tracks = listOf(cz.slowdownradijo.app.data.RecognizedTrack(africa, start, airing.endsAt, "Alicia Keys", "Little Drummer Girl", playedAt = start.plusSeconds(360), lastHeardAt = start.plusSeconds(560))),
            ),
        )
    }

    /** The labels in "Kdy vysíláme". */
    @Test fun showPageReruns() = capture("show_page_reruns_cs") {
        val show = days.flatMap { it.shows }.first { it.id == africa }
        cz.slowdownradijo.app.shows.ShowDetailContent(show, showInfo, days, wednesday, isOnAir = false, isFollowing = false, onBell = {}, onHost = {})
    }

    @Test fun tracklistCalendar() = capture("tracklist_calendar_cs") {
        val last = java.time.LocalDate.of(2026, 12, 27)
        Box(Modifier.fillMaxSize().background(Theme.statsCard).padding(top = 28.dp)) {
            cz.slowdownradijo.app.shows.TracklistCalendar((0L..36L).map { last.minusDays(it) }, last.minusDays(2), java.time.Instant.parse("2026-12-27T20:00:00Z")) {}
        }
    }

    @Test fun hostProfile() = capture("host_profile_cs") {
        cz.slowdownradijo.app.shows.HostProfileContent(showInfo.host("dj-pufaz")!!, showInfo, days, {}, {}, {})
    }

    @Test fun hostProfileInitials() = capture("host_profile_initials_cs") {
        cz.slowdownradijo.app.shows.HostProfileContent(showInfo.host("dj-magic")!!, showInfo, days, {}, {}, {})
    }

    @Test fun listenMap() = capture("listen_map_cs") {
        Box(Modifier.padding(20.dp)) { cz.slowdownradijo.app.menu.DabCoverageMap(initiallySelected = "Brno") }
    }

    @Test fun listenMapTwoSites() = capture("listen_map_two_sites_cs") {
        Box(Modifier.padding(20.dp)) { cz.slowdownradijo.app.menu.DabCoverageMap(initiallySelected = "České Budějovice-TOWN") }
    }

    @Test fun consentCard() = capture("consent_card_cs") { Box(Modifier.padding(20.dp)) { AnalyticsConsentCard({}) } }
}
