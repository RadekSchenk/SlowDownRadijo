import XCTest
@testable import SlowDownRadijo

/// The same cases as `NewsTest.kt` on Android, with the same offsets.
final class NewsContentParserTests: XCTestCase {
    private func paragraph(_ html: String) -> (String, [NewsLink]) {
        let blocks = NewsContentParser.parse(html)
        guard blocks.count == 1, case .paragraph(let text, let links) = blocks[0] else {
            XCTFail("one paragraph expected, got \(blocks)")
            return ("", [])
        }
        return (text, links)
    }

    func testLinksFromAHrefKeepTheirText() {
        let (text, links) = paragraph(#"<p>Poslouchej <a href="https://slowdownradijo.cz/shows/x/?a=1&amp;b=2" target="_blank"><strong>Weekend Aftertaste</strong></a> v neděli.</p>"#)
        XCTAssertEqual(text, "Poslouchej Weekend Aftertaste v neděli.")
        XCTAssertEqual(links, [NewsLink(start: 11, end: 29, url: URL(string: "https://slowdownradijo.cz/shows/x/?a=1&b=2")!)])
    }

    func testAddressesWrittenOutBecomeLinksAlsoWWW() {
        let (text, links) = paragraph("<p>patreon: https://www.patreon.com/SLOWDOWNRADIJO/redeem/B4422. Nebo www.forendors.cz!</p>")
        XCTAssertEqual(links, [
            NewsLink(start: 9, end: 60, url: URL(string: "https://www.patreon.com/SLOWDOWNRADIJO/redeem/B4422")!),
            NewsLink(start: 67, end: 83, url: URL(string: "https://www.forendors.cz")!),
        ])
        XCTAssertEqual((text as NSString).substring(with: links[1].range), "www.forendors.cz")
    }

    func testLinkWrittenAsItsOwnAddressIsOneLink() {
        let (text, links) = paragraph(#"<p>herohero: <a href="https://herohero.co/x"> https://herohero.co/x&nbsp;</a> konec</p>"#)
        XCTAssertEqual(text, "herohero: https://herohero.co/x konec")
        XCTAssertEqual(links, [NewsLink(start: 10, end: 31, url: URL(string: "https://herohero.co/x")!)])
    }

    func testOnlyWebAndMailLinks() {
        let (text, links) = paragraph(#"<p><a href="javascript:alert(1)">x</a> <a href="/podpora/">y</a></p>"#)
        XCTAssertEqual(text, "x y")
        XCTAssertTrue(links.isEmpty)
    }

    func testLinkedTextUnderlinesAndLinks() {
        let attributed = NewsDetailView.linked("a www.b.cz", [NewsLink(start: 2, end: 10, url: URL(string: "https://www.b.cz")!)])
        let runs = attributed.runs.filter { $0.link != nil }
        XCTAssertEqual(runs.count, 1)
        XCTAssertEqual(String(attributed[runs[0].range].characters), "www.b.cz")
    }
}
