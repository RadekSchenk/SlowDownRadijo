import Foundation

/// One piece of a parsed `NewsPost.contentRendered` body, in original
/// document order.
enum NewsContentBlock: Identifiable, Equatable {
    /// `links` are where the text links out: `<a href>` in the post, or an
    /// address written out in it.
    case paragraph(String, links: [NewsLink] = [])
    case image(URL)
    case videoEmbed(URL)

    var id: String {
        switch self {
        case .paragraph(let text, _): return "p-\(text.hashValue)"
        case .image(let url): return "i-\(url.absoluteString)"
        case .videoEmbed(let url): return "v-\(url.absoluteString)"
        }
    }
}

/// A link in a paragraph: UTF-16 characters `start..<end` of its text open
/// `url` (`NewsLink` in Android's `News.kt`, the same offsets).
struct NewsLink: Equatable {
    let start: Int
    let end: Int
    let url: URL

    var range: NSRange { NSRange(location: start, length: end - start) }
}

/// Breaks a WordPress post's raw HTML into an ordered sequence of plain
/// paragraphs, images, and video embeds — deliberately not a full HTML
/// renderer (no WebView, no site styling). `<img>`/`<iframe>` tags are
/// pulled out as their own blocks in place; everything else is flattened
/// to plain text, splitting on paragraph/line-break boundaries.
enum NewsContentParser {
    private static let mediaPattern = try! NSRegularExpression(
        pattern: #"<img[^>]+src="([^"]+)"[^>]*>|<iframe[^>]+src="([^"]+)"[^>]*>.*?</iframe>"#,
        options: [.dotMatchesLineSeparators, .caseInsensitive]
    )

    static func parse(_ html: String) -> [NewsContentBlock] {
        let nsHTML = html as NSString
        let matches = mediaPattern.matches(in: html, range: NSRange(location: 0, length: nsHTML.length))

        var blocks: [NewsContentBlock] = []
        var cursor = 0

        for match in matches {
            let precedingRange = NSRange(location: cursor, length: match.range.location - cursor)
            appendParagraphs(from: nsHTML.substring(with: precedingRange), into: &blocks)

            if let imgRange = Range(match.range(at: 1), in: html), !imgRange.isEmpty,
               let url = URL(string: String(html[imgRange])) {
                blocks.append(.image(url))
            } else if match.range(at: 2).location != NSNotFound,
                      let iframeRange = Range(match.range(at: 2), in: html),
                      let url = URL(string: String(html[iframeRange])) {
                blocks.append(.videoEmbed(url))
            }
            cursor = match.range.location + match.range.length
        }
        appendParagraphs(from: nsHTML.substring(from: cursor), into: &blocks)
        return blocks
    }

    private static func appendParagraphs(from raw: String, into blocks: inout [NewsContentBlock]) {
        let normalized = raw
            .replacingOccurrences(of: "</p>", with: "\n\n", options: .caseInsensitive)
            .replacingOccurrences(of: "<br />", with: "\n", options: .caseInsensitive)
            .replacingOccurrences(of: "<br/>", with: "\n", options: .caseInsensitive)
            .replacingOccurrences(of: "<br>", with: "\n", options: .caseInsensitive)

        for chunk in normalized.components(separatedBy: "\n\n") {
            // An <a href> keeps its text between two marks, so the link
            // survives taking the tags out.
            var urls: [URL?] = []
            let nsChunk = chunk as NSString
            var marked = ""
            var cursor = 0
            for match in anchorPattern.matches(in: chunk, range: NSRange(location: 0, length: nsChunk.length)) {
                marked += nsChunk.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
                urls.append(linkURL(decodeEntities(nsChunk.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespaces))))
                let inner = nsChunk.substring(with: match.range(at: 2))
                    .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                marked += "\(linkStart)\(inner)\(linkEnd)"
                cursor = match.range.location + match.range.length
            }
            marked += nsChunk.substring(from: cursor)

            let (text, links) = links(in: marked.htmlStripped, urls: urls)
            guard !text.isEmpty else { continue }
            blocks.append(.paragraph(text, links: links))
        }
    }

    private static let linkStart: Character = "\u{E000}"
    private static let linkEnd: Character = "\u{E001}"
    private static let anchorPattern = try! NSRegularExpression(
        pattern: #"<a\s[^>]*?href\s*=\s*["']([^"']+)["'][^>]*>((?:(?!<a[\s>]).)*?)</a>"#,
        options: [.dotMatchesLineSeparators, .caseInsensitive]
    )
    /// Addresses written out in the text, also without `https://`.
    private static let bareURLPattern = try! NSRegularExpression(
        pattern: #"(?:https?://|www\.)[^\s<>"\u00A0]+"#,
        options: [.caseInsensitive]
    )
    private static let trailing = CharacterSet(charactersIn: ".,;:!?)]}'\"…»“”")
    private static let blank = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{00A0}"))

    /// Only web and e-mail links open; `www.…` gets `https://`.
    private static func linkURL(_ raw: String) -> URL? {
        let lower = raw.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("mailto:") {
            return URL(string: raw)
        }
        if lower.hasPrefix("www.") { return URL(string: "https://" + raw) }
        return nil
    }

    private static func decodeEntities(_ text: String) -> String {
        text.replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&#038;", with: "&")
            .replacingOccurrences(of: "&#38;", with: "&")
    }

    /// Takes the marks out and trims; links from the marks first, then the
    /// addresses in the rest of the text. Offsets are UTF-16, as on Android.
    private static func links(in marked: String, urls: [URL?]) -> (String, [NewsLink]) {
        var text = ""
        var length = 0
        var anchors: [NewsLink] = []
        var start: Int?
        var index = 0
        for char in marked {
            switch char {
            case linkStart:
                start = length
            case linkEnd:
                let url = index < urls.count ? urls[index] : nil
                index += 1
                if let start, let url { anchors.append(NewsLink(start: start, end: length, url: url)) }
                start = nil
            case " " where text.last == " ":
                // A space next to a mark would double the one beside it.
                continue
            case " " where text.last == "\u{00A0}":
                // …and so would a no-break space (Android's text has none).
                text.removeLast()
                text.append(" ")
            default:
                text.append(char)
                length += char.utf16.count
            }
        }

        // Trim the paragraph and every link's ends, as the text shown.
        let utf16 = Array(text.utf16)
        func isBlank(_ unit: UInt16) -> Bool {
            Unicode.Scalar(unit).map { blank.contains($0) } ?? false
        }
        var lead = 0
        while lead < utf16.count, isBlank(utf16[lead]) { lead += 1 }
        var tail = utf16.count
        while tail > lead, isBlank(utf16[tail - 1]) { tail -= 1 }
        let trimmed = String(decoding: utf16[lead..<tail], as: UTF16.self)
        let units = Array(utf16[lead..<tail])

        let shrunk: [NewsLink] = anchors.compactMap { link in
            var s = min(max(link.start - lead, 0), units.count)
            var e = min(max(link.end - lead, s), units.count)
            while s < e, isBlank(units[s]) { s += 1 }
            while e > s, isBlank(units[e - 1]) { e -= 1 }
            return s < e ? NewsLink(start: s, end: e, url: link.url) : nil
        }

        let nsTrimmed = trimmed as NSString
        let written: [NewsLink] = bareURLPattern.matches(in: trimmed, range: NSRange(location: 0, length: nsTrimmed.length)).compactMap { match in
            var candidate = nsTrimmed.substring(with: match.range)
            while let last = candidate.unicodeScalars.last, trailing.contains(last) {
                candidate.unicodeScalars.removeLast()
            }
            let s = match.range.location
            let e = s + (candidate as NSString).length
            guard s < e, let url = linkURL(candidate),
                  !shrunk.contains(where: { s < $0.end && $0.start < e }) else { return nil }
            return NewsLink(start: s, end: e, url: url)
        }
        return (trimmed, (shrunk + written).sorted { $0.start < $1.start })
    }
}

extension String {
    /// Strips tags and decodes entities (e.g. `&#038;` → `&`) — WordPress
    /// titles and content are always UTF-8 HTML fragments, so this is safe
    /// to run synchronously for the small strings involved here.
    var htmlStripped: String {
        guard let data = data(using: .utf8) else { return self }
        let attributed = try? NSAttributedString(
            data: data,
            options: [
                .documentType: NSAttributedString.DocumentType.html,
                .characterEncoding: String.Encoding.utf8.rawValue,
            ],
            documentAttributes: nil
        )
        return attributed?.string.trimmingCharacters(in: .whitespacesAndNewlines) ?? self
    }
}
