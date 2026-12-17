package cz.slowdownradijo.app.hof

import cz.slowdownradijo.app.chat.ChatMessage
import cz.slowdownradijo.app.chat.ChatTimeline
import cz.slowdownradijo.app.chat.ChatTimeline.Row
import cz.slowdownradijo.app.l10n.L10nLogic
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

class HallOfFameTest {
    private val json = Json { ignoreUnknownKeys = true }

    // The gap line: within 10 % of the leader, the way to 1st place; else the next place.

    @Test fun gapWithinTenPercentOfLeaderAimsAtFirst() {
        // 90 h vs 100 h leader: 10 h is exactly 10 % → to 1st place.
        val race = HofRace(value = 90 * 3600, rank = 4, leader = 100 * 3600, ahead = 92 * 3600)
        assertEquals(HofLogic.Gap(1, 10L * 3600), HofLogic.gap(race))
    }

    @Test fun gapFurtherBehindAimsAtNextPlace() {
        val race = HofRace(value = 50 * 3600, rank = 7, leader = 100 * 3600, ahead = 53 * 3600)
        assertEquals(HofLogic.Gap(6, 3L * 3600), HofLogic.gap(race))
    }

    @Test fun noGapInFirstPlace() {
        assertNull(HofLogic.gap(HofRace(value = 100, rank = 1, leader = 100, ahead = null)))
    }

    @Test fun leaderboardKnowsOnlyTheNextPlace() {
        assertEquals(HofLogic.Gap(2, 120), HofLogic.nextPlace(3, 1000, 1120))
        assertNull(HofLogic.nextPlace(1, 1000, null))
        assertNull(HofLogic.nextPlace(3, 1000, null))
        assertNull(HofLogic.nextPlace(3, 1000, 1000)) // tied: nothing to say
    }

    // Badges in the chat: one per listener, year over month, listening over chat.

    @Test fun oneBadgePerListener() {
        val badges = HofLogic.badges(listOf(
            HofBadge("a", "chat_month", "2026-11-01", 214),
            HofBadge("a", "listener_month", "2026-11-01", 96 * 3600),
            HofBadge("b", "chat_month", "2026-11-01", 100),
            HofBadge("b", "chat_year", "2025-01-01", 2000),
            HofBadge("c", "listener_month", "2026-11-01", 10),
            HofBadge("c", "listener_year", "2025-01-01", 10),
            HofBadge("c", "chat_year", "2025-01-01", 10),
            HofBadge("d", "unknown_kind", "2026-11-01", 10),
        ))
        assertEquals(HofKind.LISTENER_MONTH, badges["a"]?.type)
        assertEquals(HofKind.CHAT_YEAR, badges["b"]?.type)
        assertEquals(HofKind.LISTENER_YEAR, badges["c"]?.type)
        assertNull(badges["d"])
    }

    // The congratulation: newest 1st place within 45 days, once per phone.

    @Test fun announcedAtSevenInPrague() {
        assertEquals(Instant.parse("2026-12-01T06:00:00Z"), HofLogic.announcedAt(HofKind.LISTENER_MONTH, LocalDate.of(2026, 11, 1)))
        assertEquals(Instant.parse("2027-01-01T06:00:00Z"), HofLogic.announcedAt(HofKind.CHAT_YEAR, LocalDate.of(2026, 1, 1)))
        // Summer time: 7:00 CEST is 5:00 UTC.
        assertEquals(Instant.parse("2026-07-01T05:00:00Z"), HofLogic.announcedAt(HofKind.LISTENER_MONTH, LocalDate.of(2026, 6, 1)))
    }

    @Test fun congratulationWindowAndOnce() {
        val nov = HofAward("listener_month", "2026-11-01", 1, "me", "sova", 96 * 3600)
        val second = HofAward("chat_month", "2026-11-01", 2, "me", "sova", 100)
        val now = Instant.parse("2026-12-17T10:00:00Z")
        assertEquals(nov, HofLogic.congratulation(listOf(nov, second), emptySet(), now))
        assertNull(HofLogic.congratulation(listOf(nov), setOf(nov.key), now))
        // Before the announcement, and after 45 days: nothing.
        assertNull(HofLogic.congratulation(listOf(nov), emptySet(), Instant.parse("2026-12-01T05:59:00Z")))
        assertNull(HofLogic.congratulation(listOf(nov), emptySet(), Instant.parse("2027-01-15T07:00:00Z")))
    }

    @Test fun yearComesBeforeTheSameMorningsMonth() {
        val dec = HofAward("listener_month", "2026-12-01", 1, "me", "sova", 10)
        val year = HofAward("listener_year", "2026-01-01", 1, "me", "sova", 10)
        val now = Instant.parse("2027-01-01T08:00:00Z")
        assertEquals(year, HofLogic.congratulation(listOf(dec, year), emptySet(), now))
        assertEquals(dec, HofLogic.congratulation(listOf(dec, year), setOf(year.key), now))
    }

    @Test fun monthNames() {
        assertEquals("listopadu", L10nLogic.hofMonth(false, 11, genitive = true))
        assertEquals("listopad", L10nLogic.hofMonth(false, 11, genitive = false))
        assertEquals("November", L10nLogic.hofMonth(true, 11, genitive = true))
        assertEquals("ledna", L10nLogic.hofMonth(false, 1, genitive = true))
    }

    // The server's JSON.

    @Test fun decodesHallOfFame() {
        val hall = json.decodeFromString<HallOfFame>(
            """{"awards":[
                {"kind":"listener_month","period":"2026-11-01","place":1,"user_id":"u1","name":"jazzova_sova","value":345600},
                {"kind":"listener_month","period":"2026-11-01","place":2,"user_id":null,"name":null,"value":300000},
                {"kind":"chat_month","period":"2026-11-01","place":1,"user_id":"u2","name":"karolina","value":214},
                {"kind":"listener_month","period":"2026-10-01","place":1,"user_id":"u3","name":"tom","value":200000}
              ],
              "announced":[{"period":"2026-11-01","with_year":false,"announced_at":"2026-12-01T06:00:00+00:00"}]}""",
        )
        assertEquals(listOf(LocalDate.of(2026, 11, 1), LocalDate.of(2026, 10, 1)), hall.months)
        val (listener, chatter) = hall.latestMonthWinners()!!
        assertEquals("jazzova_sova", listener?.name)
        assertEquals("karolina", chatter?.name)
        assertEquals(Instant.parse("2026-12-01T06:00:00Z"), hall.announcedAt(LocalDate.of(2026, 11, 1)))
        assertEquals(2, hall.places(HofKind.LISTENER_MONTH, LocalDate.of(2026, 11, 1)).size)
    }

    @Test fun decodesMyHallOfFame() {
        val mine = json.decodeFromString<MyHallOfFame>(
            """{"hidden":false,"eligible":true,
              "awards":[{"kind":"listener_month","period":"2026-11-01","place":1,"value":345600},
                        {"kind":"listener_month","period":"2026-09-01","place":1,"value":300000},
                        {"kind":"chat_month","period":"2026-11-01","place":3,"value":50}],
              "race":{"month":"2026-12-01","year":"2026-01-01",
                "listening_month":{"value":3600,"rank":4,"leader":7200,"ahead":4000},
                "listening_year":{"value":360000,"rank":1,"leader":360000,"ahead":null},
                "chat_month":null,"chat_year":null}}""",
        )
        assertEquals(2, mine.wins(HofKind.LISTENER_MONTH).size)
        assertEquals(0, mine.wins(HofKind.CHAT_MONTH).size) // a 3rd place isn't a win
        assertEquals(4, mine.race?.of(HofKind.LISTENER_MONTH)?.rank)
        assertNull(mine.race?.of(HofKind.CHAT_MONTH))
    }

    // The chat: winners' cards merged in by when they were announced.

    private val zone = ZoneId.of("Europe/Prague")
    private val now = Instant.parse("2026-12-01T09:00:00Z")
    private val words = ChatTimeline.Words("Dnes", "Včera", "Hudba bez moderace", "Smazaný účet", english = false)

    private fun msg(id: Long, at: String) =
        ChatMessage(id = id, userId = "u$id", authorName = "user$id", body = "Ahoj $id", showId = "morning-coffee", showTitle = "Morning Coffee", createdAtText = at)

    private fun card(at: String) = HofAnnouncement("2026-11-01", false, at, listOf(HofAward("listener_month", "2026-11-01", 1, "u1", "sova", 10)))

    private fun rows(messages: List<ChatMessage>, cards: List<HofAnnouncement>) =
        ChatTimeline.rows(messages, words, emptyList(), null to null, emptySet(), now, zone, cards) { _, title, _ -> ChatTimeline.ShowLabel("07:00", title ?: "") }

    @Test fun cardGoesUnderTheSameDaysDivider() {
        val r = rows(
            listOf(msg(1, "2026-11-30T20:00:00Z"), msg(2, "2026-12-01T06:30:00Z")),
            listOf(card("2026-12-01T06:00:00+00:00")),
        )
        val types = r.map { it::class.simpleName }
        assertEquals(listOf("Divider", "Message", "Divider", "Announcement", "Message"), types)
        assertEquals("Dnes, 1. 12. · 07:00 Morning Coffee", (r[2] as Row.Divider).text)
    }

    @Test fun cardOnADayWithoutMessagesGetsItsOwnDay() {
        val r = rows(listOf(msg(1, "2026-11-29T20:00:00Z"), msg(2, "2026-12-02T06:30:00Z")), listOf(card("2026-12-01T06:00:00+00:00")))
        val types = r.map { it::class.simpleName }
        assertEquals(listOf("Divider", "Message", "Divider", "Announcement", "Divider", "Message"), types)
    }

    @Test fun cardAfterAllMessagesComesLast() {
        val r = rows(listOf(msg(1, "2026-11-30T20:00:00Z")), listOf(card("2026-12-01T06:00:00+00:00")))
        assertTrue(r.last() is Row.Announcement)
        assertEquals(1, r.count { it is Row.Announcement })
    }

    @Test
    fun gapDurationNeverShowsDays() {
        val f = cz.slowdownradijo.app.stats.StatsFormat
        assertEquals("30 m", f.gapDuration(false, 1_800))
        assertEquals("31 m", f.gapDuration(false, 1_801))
        assertEquals("3 h 10 m", f.gapDuration(false, 11_400))
        assertEquals("3 h", f.gapDuration(false, 10_800))
        assertEquals("18 h", f.gapDuration(false, 64_800))
        assertEquals("50 h", f.gapDuration(false, 180_000))
    }
}
