package cz.slowdownradijo.app.news

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Against real posts from slowdownradijo.cz (fixture saved 10 Nov 2026). */
class NewsTest {
    private val posts = NewsService.parse(javaClass.classLoader!!.getResource("web/posts.json")!!.readText())

    @Test fun `posts parse with plain titles, dates and photos`() {
        assertEquals(5, posts.size)
        assertEquals("Vyhraj vinyl Thundercat – Distracted", posts[0].title)
        assertTrue(posts.all { it.dateGmt.epochSecond > 1_700_000_000 })
        assertTrue(posts.any { it.imageUrl != null })
    }

    @Test fun `content splits into paragraphs, images and videos`() {
        val blocks = posts.flatMap { it.blocks }
        assertTrue(blocks.any { it is NewsBlock.Paragraph })
        assertTrue(blocks.any { it is NewsBlock.Image })
        assertTrue(blocks.any { it is NewsBlock.Video })
        assertTrue(blocks.filterIsInstance<NewsBlock.Paragraph>().none { it.text.contains("<") || it.text.contains("&#") })
    }

    @Test fun `parser by hand`() {
        val blocks = NewsContentParser.parse("""<p>One &amp; two</p><p><img src="https://x/a.jpg" alt=""></p><p>Line<br/>break</p><iframe src="https://youtube.com/embed/1"></iframe>""")
        assertEquals(
            listOf(NewsBlock.Paragraph("One & two"), NewsBlock.Image("https://x/a.jpg"), NewsBlock.Paragraph("Line\nbreak"), NewsBlock.Video("https://youtube.com/embed/1")),
            blocks,
        )
    }

    @Test fun `links from a href keep their text`() {
        val block = NewsContentParser.parse("""<p>Poslouchej <a href="https://slowdownradijo.cz/shows/x/?a=1&amp;b=2" target="_blank"><strong>Weekend Aftertaste</strong></a> v neděli.</p>""").single() as NewsBlock.Paragraph
        assertEquals("Poslouchej Weekend Aftertaste v neděli.", block.text)
        assertEquals(listOf(NewsLink(11, 29, "https://slowdownradijo.cz/shows/x/?a=1&b=2")), block.links)
    }

    @Test fun `addresses written out become links, also www`() {
        val block = NewsContentParser.parse("""<p>patreon: https://www.patreon.com/SLOWDOWNRADIJO/redeem/B4422. Nebo www.forendors.cz!</p>""").single() as NewsBlock.Paragraph
        assertEquals(
            listOf(NewsLink(9, 60, "https://www.patreon.com/SLOWDOWNRADIJO/redeem/B4422"), NewsLink(67, 83, "https://www.forendors.cz")),
            block.links,
        )
        assertEquals("www.forendors.cz", block.text.substring(67, 83))
    }

    @Test fun `a link written as its own address is one link, no doubled spaces`() {
        val block = NewsContentParser.parse("""<p>herohero: <a href="https://herohero.co/x"> https://herohero.co/x&nbsp;</a> konec</p>""").single() as NewsBlock.Paragraph
        assertEquals("herohero: https://herohero.co/x konec", block.text)
        assertEquals(listOf(NewsLink(10, 31, "https://herohero.co/x")), block.links)
    }

    @Test fun `only web and mail links`() {
        val block = NewsContentParser.parse("""<p><a href="javascript:alert(1)">x</a> <a href="/podpora/">y</a></p>""").single() as NewsBlock.Paragraph
        assertEquals("x y", block.text)
        assertTrue(block.links.isEmpty())
    }

    @Test fun `real posts link out`() {
        val links = posts.flatMap { it.blocks }.filterIsInstance<NewsBlock.Paragraph>().flatMap { p -> p.links.map { p.text.substring(it.start, it.end) to it.url } }
        assertTrue(links.contains("Morning Coffee" to "https://slowdownradijo.cz/shows/morning-coffee/"))
    }
}
