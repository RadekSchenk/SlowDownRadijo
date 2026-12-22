package cz.slowdownradijo.app.news

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import cz.slowdownradijo.app.MainActivity
import cz.slowdownradijo.app.R
import cz.slowdownradijo.app.data.HtmlText
import cz.slowdownradijo.app.l10n.AppLanguage
import cz.slowdownradijo.app.l10n.inLanguage
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonArray
import okhttp3.HttpUrl.Companion.toHttpUrl
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.IOException
import java.time.Instant
import java.time.LocalDateTime
import java.time.ZoneOffset

/** A post from slowdownradijo.cz (`NewsPost.swift`). */
data class NewsPost(val id: Int, val dateGmt: Instant, val title: String, val contentHtml: String, val imageUrl: String?) {
    val blocks: List<NewsBlock> get() = NewsContentParser.parse(contentHtml)
}

sealed interface NewsBlock {
    /** [links] are where the text links out: `<a href>` in the post, or an address written out in it. */
    data class Paragraph(val text: String, val links: List<NewsLink> = emptyList()) : NewsBlock
    data class Image(val url: String) : NewsBlock
    data class Video(val url: String) : NewsBlock
}

/** A link in a paragraph: characters [start, end) of its text open [url] (`NewsLink` in `NewsContentParser.swift`). */
data class NewsLink(val start: Int, val end: Int, val url: String)

/** Paragraphs, images and embedded videos from a post's HTML, as `NewsContentParser.swift`. */
object NewsContentParser {
    private val media = Regex("""<img[^>]+src="([^"]+)"[^>]*>|<iframe[^>]+src="([^"]+)"[^>]*>.*?</iframe>""", setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL))

    fun parse(html: String): List<NewsBlock> {
        val blocks = mutableListOf<NewsBlock>()
        var cursor = 0
        for (match in media.findAll(html)) {
            paragraphs(html.substring(cursor, match.range.first), blocks)
            val image = match.groups[1]?.value
            val video = match.groups[2]?.value
            when {
                !image.isNullOrEmpty() -> blocks += NewsBlock.Image(HtmlText.decodeEntities(image))
                !video.isNullOrEmpty() -> blocks += NewsBlock.Video(HtmlText.decodeEntities(video))
            }
            cursor = match.range.last + 1
        }
        paragraphs(html.substring(cursor), blocks)
        return blocks
    }

    private fun paragraphs(raw: String, into: MutableList<NewsBlock>) {
        val normalized = raw.replace(Regex("</p>", RegexOption.IGNORE_CASE), "\n\n")
            .replace(Regex("<br\\s*/?>", RegexOption.IGNORE_CASE), "\n")
        for (chunk in normalized.split("\n\n")) {
            // An <a href> keeps its text between two marks, so the link survives taking the tags out.
            val urls = mutableListOf<String?>()
            val marked = anchor.replace(chunk) { match ->
                urls += linkUrl(HtmlText.decodeEntities(match.groupValues[1].trim()))
                LINK_START + match.groupValues[2].replace(Regex("<[^>]+>"), "") + LINK_END
            }
            // Line breaks inside a paragraph stay; tags and entities go.
            val plain = marked.split("\n").joinToString("\n") { HtmlText.plain(it) }
            val (text, links) = links(plain, urls)
            if (text.isNotEmpty()) into += NewsBlock.Paragraph(text, links)
        }
    }

    private const val LINK_START = '\uE000'
    private const val LINK_END = '\uE001'
    private val anchor = Regex("""<a\s[^>]*?href\s*=\s*["']([^"']+)["'][^>]*>((?:(?!<a[\s>]).)*?)</a>""", setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL))

    /** Addresses written out in the text, also without `https://`. */
    private val bareUrl = Regex("""(?:https?://|www\.)[^\s<>"\u00A0]+""", RegexOption.IGNORE_CASE)
    private const val TRAILING = ".,;:!?)]}'\"…»“”"

    /** Only web and e-mail links open; `www.…` gets `https://`. */
    private fun linkUrl(raw: String): String? = when {
        raw.startsWith("http://", true) || raw.startsWith("https://", true) || raw.startsWith("mailto:", true) -> raw
        raw.startsWith("www.", true) -> "https://$raw"
        else -> null
    }

    /** Takes the marks out and trims; links from the marks first, then the addresses in the rest of the text. */
    private fun links(marked: String, urls: List<String?>): Pair<String, List<NewsLink>> {
        val text = StringBuilder()
        val links = mutableListOf<NewsLink>()
        var start = -1
        var index = 0
        for (char in marked) when (char) {
            LINK_START -> start = text.length
            LINK_END -> {
                val url = urls.getOrNull(index++)
                if (start >= 0 && url != null) links += NewsLink(start, text.length, url)
                start = -1
            }
            // A space next to a mark would double the one beside it.
            ' ' -> if (text.lastOrNull() != ' ' && text.lastOrNull() != '\u00A0') text.append(char)
            else -> text.append(char)
        }
        // Trim the paragraph and every link's ends, as the text shown.
        val lead = text.indexOfFirst { !it.isWhitespace() && it != '\u00A0' }.let { if (it < 0) text.length else it }
        val trimmed = text.toString().trim { it.isWhitespace() || it == '\u00A0' }
        fun shrink(link: NewsLink): NewsLink? {
            var s = (link.start - lead).coerceIn(0, trimmed.length)
            var e = (link.end - lead).coerceIn(s, trimmed.length)
            while (s < e && (trimmed[s].isWhitespace() || trimmed[s] == '\u00A0')) s++
            while (e > s && (trimmed[e - 1].isWhitespace() || trimmed[e - 1] == '\u00A0')) e--
            return if (s < e) link.copy(start = s, end = e) else null
        }
        val anchors = links.mapNotNull(::shrink)
        val written = bareUrl.findAll(trimmed).mapNotNull { match ->
            val e = match.range.first + match.value.trimEnd { it in TRAILING }.length
            val s = match.range.first
            val url = linkUrl(trimmed.substring(s, e)) ?: return@mapNotNull null
            if (anchors.any { s < it.end && it.start < e }) null else NewsLink(s, e, url)
        }
        return trimmed to (anchors + written).sortedBy { it.start }
    }
}

/** `/wp/v2/posts`, newest first (`NewsService.swift`). */
class NewsService(private val client: OkHttpClient, private val baseUrl: String = "https://slowdownradijo.cz") {
    suspend fun fetchRecent(limit: Int = 30): List<NewsPost> = withContext(Dispatchers.IO) {
        val url = "$baseUrl/wp-json/wp/v2/posts".toHttpUrl().newBuilder()
            .addQueryParameter("_embed", "true")
            .addQueryParameter("per_page", "$limit")
            .addQueryParameter("orderby", "date")
            .addQueryParameter("order", "desc")
            .build()
        client.newCall(Request.Builder().url(url).build()).execute().use {
            if (!it.isSuccessful) throw IOException("posts: ${it.code}")
            parse(it.body.string())
        }
    }

    companion object {
        fun parse(text: String): List<NewsPost> =
            cz.slowdownradijo.app.data.ScheduleStore.json.parseToJsonElement(text).jsonArray.mapNotNull { element ->
                val post = element as? JsonObject ?: return@mapNotNull null
                fun rendered(key: String) = ((post[key] as? JsonObject)?.get("rendered") as? JsonPrimitive)?.content
                val media = ((post["_embedded"] as? JsonObject)?.get("wp:featuredmedia") as? JsonArray)?.firstOrNull() as? JsonObject
                NewsPost(
                    id = (post["id"] as? JsonPrimitive)?.intOrNull ?: return@mapNotNull null,
                    dateGmt = (post["date_gmt"] as? JsonPrimitive)?.content
                        ?.let { runCatching { LocalDateTime.parse(it).toInstant(ZoneOffset.UTC) }.getOrNull() } ?: Instant.EPOCH,
                    title = HtmlText.plain(rendered("title") ?: ""),
                    contentHtml = rendered("content") ?: "",
                    imageUrl = (media?.get("source_url") as? JsonPrimitive)?.content,
                )
            }
    }
}

/** The news list's state, and "Nová novinka" at launch (`NewsViewModel`, `NewsNotificationManager.swift`). */
class NewsStore(private val context: Context, private val service: NewsService) {
    sealed interface State {
        data object Loading : State
        data object Failed : State
        data class Loaded(val posts: List<NewsPost>) : State
    }

    private val prefs = context.getSharedPreferences("news", Context.MODE_PRIVATE)
    private val _state = MutableStateFlow<State>(State.Loading)
    val state: StateFlow<State> = _state.asStateFlow()
    private val _notificationsEnabled = MutableStateFlow(prefs.getBoolean(ENABLED, true))
    val notificationsEnabled: StateFlow<Boolean> = _notificationsEnabled.asStateFlow()

    fun setNotificationsEnabled(on: Boolean) {
        prefs.edit().putBoolean(ENABLED, on).apply()
        _notificationsEnabled.value = on
    }

    fun post(id: Int): NewsPost? = (_state.value as? State.Loaded)?.posts?.firstOrNull { it.id == id }

    suspend fun loadIfNeeded() {
        if (_state.value is State.Loaded) return
        refresh()
    }

    suspend fun refresh() {
        _state.value = runCatching { State.Loaded(service.fetchRecent()) }.getOrElse { State.Failed }
    }

    /**
     * At launch: a post newer than the last one seen is announced, if the
     * listener allowed notifications. The first run only notes the latest.
     */
    suspend fun checkForNewPost(language: AppLanguage, notificationsAllowed: Boolean) {
        if (!_notificationsEnabled.value) return
        val latest = runCatching { service.fetchRecent(limit = 1) }.getOrNull()?.firstOrNull() ?: return
        if (!prefs.contains(LAST_SEEN)) {
            prefs.edit().putInt(LAST_SEEN, latest.id).apply()
            return
        }
        if (prefs.getInt(LAST_SEEN, 0) == latest.id) return
        prefs.edit().putInt(LAST_SEEN, latest.id).apply()
        if (!notificationsAllowed) return

        val res = context.inLanguage(language)
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(NotificationChannel(CHANNEL, res.getString(R.string.newsTitle), NotificationManager.IMPORTANCE_DEFAULT))
        val open = PendingIntent.getActivity(
            context, latest.id, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        runCatching {
            manager.notify(
                "news".hashCode() + latest.id,
                NotificationCompat.Builder(context, CHANNEL)
                    .setSmallIcon(R.drawable.tab_icon_message)
                    .setContentTitle(res.getString(R.string.newsNotificationTitle))
                    .setContentText(latest.title)
                    .setContentIntent(open)
                    .setAutoCancel(true)
                    .build(),
            )
        }
    }

    companion object {
        private const val ENABLED = "newsNotificationsEnabled"
        private const val LAST_SEEN = "news.lastSeenPostID"
        const val CHANNEL = "news"
    }
}
