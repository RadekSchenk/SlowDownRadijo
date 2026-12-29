package cz.slowdownradijo.app.data

import cz.slowdownradijo.app.data.ScheduleStore.Companion.STATION_ZONE
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.KSerializer
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import okhttp3.HttpUrl.Companion.toHttpUrl
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.IOException
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.OffsetDateTime

internal object TimestampSerializer : KSerializer<Instant> {
    override val descriptor = PrimitiveSerialDescriptor("timestamptz", PrimitiveKind.STRING)
    override fun deserialize(decoder: Decoder): Instant = OffsetDateTime.parse(decoder.decodeString()).toInstant()
    override fun serialize(encoder: Encoder, value: Instant) = encoder.encodeString(value.toString())
}

/**
 * A song recognised in the broadcast (1.8), as `RecognizedTrack` in
 * `Tracklist.swift`: `tools/tracklist` listens to the stream and writes
 * `recognized_tracks` (`backend/supabase/sql/039_tracklist.sql`).
 */
@Serializable
data class RecognizedTrack(
    @SerialName("show_id") val showId: String,
    /** The broadcast it was played in: when that show started and ended. */
    @SerialName("starts_at") @Serializable(TimestampSerializer::class) val startsAt: Instant,
    @SerialName("ends_at") @Serializable(TimestampSerializer::class) val endsAt: Instant,
    val artist: String,
    val title: String,
    @SerialName("artwork_url") val artworkUrl: String? = null,
    @SerialName("apple_music_url") val appleMusicUrl: String? = null,
    @SerialName("played_at") @Serializable(TimestampSerializer::class) val playedAt: Instant,
    @SerialName("last_heard_at") @Serializable(TimestampSerializer::class) val lastHeardAt: Instant,
) {
    /**
     * The song in Apple Music, or a search for it. Apple asks for the link
     * wherever songs recognised by ShazamKit are listed.
     */
    val appleMusicLink: String
        get() = Tracklist.appleMusicLink(appleMusicUrl, artist, title)

    /** The cover at the size of a list row; the stored address is for 600 px. */
    val thumbnailUrl: String? get() = Tracklist.thumbnail(artworkUrl)
}

/** One airing of a show that has recognised songs. */
@Serializable
data class TracklistBroadcast(
    @SerialName("starts_at") @Serializable(TimestampSerializer::class) val startsAt: Instant,
    @SerialName("ends_at") @Serializable(TimestampSerializer::class) val endsAt: Instant,
    val songs: Int,
) {
    fun isLive(now: Instant): Boolean = startsAt <= now && now < endsAt
}

/** A song of a broadcast, only to tell whether two broadcasts are the same episode. */
@Serializable
data class TracklistSong(
    @SerialName("starts_at") @Serializable(TimestampSerializer::class) val startsAt: Instant,
    val artist: String,
    val title: String,
)

/** A broadcast in the Tracklist tab, with the later ones that repeated it. */
data class TracklistEpisode(
    val broadcast: TracklistBroadcast,
    val airing: Airing? = null,
    /** When it was on again, and when it still will be. */
    val reruns: List<Instant> = emptyList(),
    /** On air now and a repeat of the episode that started then. */
    val rerunOf: Instant? = null,
) {
    val startsAt: Instant get() = broadcast.startsAt
    val day: LocalDate get() = startsAt.atZone(STATION_ZONE).toLocalDate()
}

/** What the screens show from the songs; as `Tracklist` on iOS. */
object Tracklist {
    fun appleMusicLink(url: String?, artist: String, title: String): String =
        url ?: "https://music.apple.com/cz/search".toHttpUrl().newBuilder().addQueryParameter("term", "$artist $title").build().toString()

    fun thumbnail(artworkUrl: String?): String? = artworkUrl?.replace(Regex("/\\d+x\\d+"), "/200x200")

    /** Silence between two songs from which the list says so. */
    private const val GAP_MINUTES = 10

    sealed interface Row {
        data class Song(val track: RecognizedTrack) : Row
        data class Gap(val minutes: Int) : Row
        /** "14:00" above the hour's songs, in long broadcasts. */
        data class Hour(val hour: Int) : Row
    }

    /**
     * The songs in the order played ([newestFirst] while the show is on
     * air), with a row where nothing was recognised for a while.
     */
    fun rows(tracks: List<RecognizedTrack>, newestFirst: Boolean = false): List<Row> {
        val sorted = tracks.sortedBy { it.playedAt }
        val rows = buildList {
            sorted.forEachIndexed { index, track ->
                if (index > 0) {
                    val silence = Duration.between(sorted[index - 1].lastHeardAt, track.playedAt).toMinutes().toInt()
                    if (silence >= GAP_MINUTES) add(Row.Gap(silence))
                }
                add(Row.Song(track))
            }
        }
        val ordered = if (newestFirst) rows.reversed() else rows
        if (tracks.size <= HOURS_FROM) return ordered
        var last: Int? = null
        return ordered.flatMap { row ->
            val hour = (row as? Row.Song)?.track?.playedAt?.atZone(STATION_ZONE)?.hour
            if (hour == null || hour == last) listOf(row) else listOf(Row.Hour(hour), row).also { last = hour }
        }
    }

    /** More songs than this in a broadcast, and its hours are marked. */
    private const val HOURS_FROM = 25

    /** A song's name for comparing broadcasts. */
    fun key(artist: String, title: String): String = "$artist|$title".lowercase()

    /**
     * Whether two broadcasts are the same episode: at least three songs in
     * common and half of the shorter list. Real repeats share 88 % and more
     * (not every song is recognised each time), other broadcasts of one show
     * at most a third.
     */
    fun isSameEpisode(a: Set<String>, b: Set<String>): Boolean {
        val shared = a.intersect(b).size
        return shared >= 3 && shared * 2 >= minOf(a.size, b.size)
    }

    /** How long after the first airing a repeat is looked for. */
    private val RERUN_WINDOW: Duration = Duration.ofDays(8)

    /**
     * The show's broadcasts, newest first, without the ones that only repeat
     * an earlier one: those are the earlier one's `reruns`. By the songs, not
     * the programme, so an episode put in a rerun's place is never hidden.
     * The one on air always stays.
     */
    fun episodes(
        showId: String, broadcasts: Collection<TracklistBroadcast>, songs: Map<Instant, Set<String>>, rules: Reruns, now: Instant,
    ): List<TracklistEpisode> {
        val episodes = mutableListOf<TracklistEpisode>()
        for (broadcast in broadcasts.sortedBy { it.startsAt }) {
            var episode = TracklistEpisode(broadcast, rules.airing(showId, broadcast.startsAt))
            val own = songs[broadcast.startsAt].orEmpty()
            val isLive = broadcast.isLive(now)
            val original = if (!rules.repeats(showId)) -1 else episodes.indexOfLast {
                Duration.between(it.startsAt, broadcast.startsAt) < RERUN_WINDOW && isSameEpisode(songs[it.startsAt].orEmpty(), own)
            }
            if (original >= 0) {
                val first = episodes[original]
                episodes[original] = first.copy(reruns = first.reruns + broadcast.startsAt, airing = first.airing ?: Airing.PREMIERE)
                if (!isLive) continue
                episode = episode.copy(airing = Airing.RERUN, rerunOf = first.startsAt)
            } else if (episode.airing == Airing.RERUN && !isLive && rules.premiere(showId, broadcast.startsAt) in songs) {
                // In a rerun's place, but with other songs than the premiere.
                episode = episode.copy(airing = null)
            }
            episodes += episode
        }
        return episodes.asReversed().map { episode ->
            val planned = rules.reruns(showId, episode.startsAt).filter { it > now }
            episode.copy(reruns = (episode.reruns + planned).distinct().sorted())
        }
    }

    /** The first days of the calendar's months, from [last]'s back to [first]'s. */
    fun months(first: LocalDate, last: LocalDate): List<LocalDate> {
        val oldest = first.withDayOfMonth(1)
        return generateSequence(last.withDayOfMonth(1)) { it.minusMonths(1) }.takeWhile { it >= oldest }.toList()
    }

    /** How many shows, not broadcasts: The Best of Slow Down is on several times a day. */
    fun showsCount(broadcasts: List<Show>): Int = broadcasts.distinctBy { it.id }.size

    /**
     * The first three different artists for "Hráli A, B, C a další"; `null`
     * when there are fewer and the show keeps its description.
     */
    fun leadArtists(tracks: List<RecognizedTrack>): List<String>? =
        tracks.sortedBy { it.playedAt }.map { it.artist }.distinctBy { it.lowercase() }.take(3).takeIf { it.size == 3 }

    /** Up to three different covers, in the order played. */
    fun covers(tracks: List<RecognizedTrack>): List<String> =
        tracks.sortedBy { it.playedAt }.mapNotNull { it.thumbnailUrl }.distinct().take(3)

    /** How many songs the home page's header reads: the one playing and ten before. */
    const val HEADER_LIMIT = 11

    /**
     * How long a new show without a song of its own yet shows the last show's
     * last one ("před 6 min"): a song is confirmed by a second match, so the
     * first one of a show can take a few minutes, but one heard long ago (the
     * Mac listener stopped) is no longer worth showing.
     */
    val CARRY_OVER_LIMIT: Duration = Duration.ofMinutes(15)

    /**
     * The header's song line from the last songs recognised: the one playing
     * (even one the last show began and that runs into this one), or else
     * the show's last one (a mix has stretches ShazamKit doesn't know), and
     * the show's ones before it, newest first. A show with no song yet shows
     * the last show's last one for [CARRY_OVER_LIMIT], as an earlier song; it
     * never becomes one of this show's songs.
     */
    fun songLine(tracks: List<RecognizedTrack>, showId: String, startsAt: Instant, now: Instant): SongLine? {
        val newestFirst = tracks.sortedByDescending { it.playedAt }
        // Two at once in a mix: the one heard last.
        val playing = newestFirst.filter { isPlaying(it, now) }.maxByOrNull { it.lastHeardAt }
        val ofShow = newestFirst.filter { it.showId == showId && it.startsAt == startsAt }
        val current = playing ?: ofShow.firstOrNull() ?: run {
            val last = newestFirst.filter { it.startsAt.isBefore(startsAt) }.maxByOrNull { it.lastHeardAt } ?: return null
            if (Duration.between(last.lastHeardAt, now) >= CARRY_OVER_LIMIT) return null
            return SongLine(RecentSong(last), false, emptyList())
        }
        return SongLine(RecentSong(current), playing != null, (ofShow - current).take(HEADER_LIMIT - 1).map { RecentSong(it) })
    }

    /**
     * Whether the song is what's playing: heard within the last minute and a
     * half (it is listened to every 16 s and read here every 40 s).
     */
    fun isPlaying(track: RecognizedTrack, now: Instant): Boolean = Duration.between(track.lastHeardAt, now).seconds < 90

    /** When a show of [day] started; counted from midnight as on iOS and in the listener. */
    fun startOf(show: Show, day: LocalDate): Instant? {
        val parts = show.start.split(':').map { it.toIntOrNull() ?: return null }
        if (parts.size != 2) return null
        return day.atStartOfDay(STATION_ZONE).toInstant().plus(Duration.ofMinutes(parts[0] * 60L + parts[1]))
    }

    /** "9:05", in the station's zone. */
    fun time(at: Instant): String = at.atZone(STATION_ZONE).let { "%d:%02d".format(it.hour, it.minute) }

    /** "9:00–12:00" */
    fun range(broadcast: TracklistBroadcast): String = "${time(broadcast.startsAt)}–${time(broadcast.endsAt)}"
}

/** Reads the recognised songs through Supabase's REST API, as `TracklistService.swift`. */
class TracklistService(
    private val client: OkHttpClient,
    private val baseUrl: String = BASE_URL,
) {
    /** Everything recognised in broadcasts that started since [since]. */
    suspend fun tracksSince(since: Instant): List<RecognizedTrack> = get(
        "recognized_tracks", "select" to COLUMNS, "starts_at" to "gte.$since", "order" to "played_at.asc", "limit" to "1000",
    )

    /** The show's songs from broadcasts that started on [day], in the station's zone. */
    suspend fun tracks(showId: String, day: LocalDate): List<RecognizedTrack> = get(
        "recognized_tracks", "select" to COLUMNS, "show_id" to "eq.$showId",
        "starts_at" to "gte.${day.atStartOfDay(STATION_ZONE).toInstant()}", "starts_at" to "lt.${day.plusDays(1).atStartOfDay(STATION_ZONE).toInstant()}",
        "order" to "played_at.asc", "limit" to "$PAGE_SIZE",
    )

    /** Which songs the show's broadcasts had, newest broadcasts first. */
    suspend fun songs(showId: String, page: Int = 0): List<TracklistSong> = get(
        "recognized_tracks", "select" to "starts_at,artist,title", "show_id" to "eq.$showId", "order" to "starts_at.desc,played_at.desc",
        "limit" to "$PAGE_SIZE", "offset" to "${page * PAGE_SIZE}",
    )

    /** One broadcast's songs, to compare with another's. */
    suspend fun songs(showId: String, startsAt: Instant): List<TracklistSong> = get(
        "recognized_tracks", "select" to "starts_at,artist,title", "show_id" to "eq.$showId", "starts_at" to "eq.$startsAt",
    )

    /** The last songs recognised, whatever the show, for the home page's header. */
    suspend fun latest(): List<RecognizedTrack> = get(
        "recognized_tracks", "select" to COLUMNS, "order" to "played_at.desc", "limit" to "${Tracklist.HEADER_LIMIT}",
    )

    /** [Reruns] as the server has them. */
    suspend fun rerunRules(): String = fetch("rpc/show_rerun_rules", emptyList())

    /** [cz.slowdownradijo.app.player.StreamAddresses] as the server has them. */
    suspend fun streamAddresses(): String = fetch("rpc/stream_addresses", emptyList())

    /** The show's broadcasts with songs, newest first. */
    suspend fun broadcasts(showId: String, limit: Int = PAGE_SIZE, page: Int = 0): List<TracklistBroadcast> = get(
        "tracklist_broadcasts", "select" to "starts_at,ends_at,songs", "show_id" to "eq.$showId", "order" to "starts_at.desc",
        "limit" to "$limit", "offset" to "${page * limit}",
    )

    private suspend inline fun <reified T> get(table: String, vararg query: Pair<String, String>): List<T> {
        val body = fetch(table, query.toList())
        return ScheduleStore.json.decodeFromString<List<T>>(body)
    }

    private suspend fun fetch(table: String, query: List<Pair<String, String>>): String = withContext(Dispatchers.IO) {
        val url = "$baseUrl/$table".toHttpUrl().newBuilder().apply { query.forEach { (name, value) -> addQueryParameter(name, value) } }.build()
        val request = Request.Builder().url(url).header("apikey", RemoteHistoryService.ANON_KEY).build()
        client.newCall(request).execute().use { response ->
            if (!response.isSuccessful) throw IOException("$table: ${response.code}")
            response.body.string()
        }
    }

    companion object {
        /** The server gives at most this many rows at once. */
        const val PAGE_SIZE = 1000
        const val BASE_URL = "https://toqoqrshyutyezoyxvlj.supabase.co/rest/v1"
        private const val COLUMNS = "show_id,starts_at,ends_at,artist,title,artwork_url,apple_music_url,played_at,last_heard_at"
    }
}
