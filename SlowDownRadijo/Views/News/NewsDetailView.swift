import SwiftUI

/// A single "Novinky" article — deliberately not a mirror of the site's
/// own layout (no categories, likes, ratings, sharing, comments; those
/// are WordPress-theme chrome). Just the publish date, title, and content
/// in original order, parsed by `NewsContentParser`.
struct NewsDetailView: View {
    let post: NewsPost
    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss
    @State private var safariURL: URL?
    @State private var isShowingSafari = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                BackHeaderView(title: L10n.newsTitle, onBack: { dismiss() })

                if let imageURL = post.featuredImageURL {
                    RemoteArtworkView(url: imageURL, cornerRadius: 2)
                        .frame(maxWidth: .infinity)
                        .frame(height: 200)
                        // The picture fills the width and is cut to 200,
                        // but what's cut still took clicks: on the wide Mac
                        // page it reached over the back arrow above it.
                        .allowsHitTesting(false)
                }

                VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                    Text(L10n.formattedDate(post.date))
                        .font(Theme.Typography.Copy.label)
                        .foregroundStyle(Theme.mutedText)
                    Text(post.title)
                        .font(Theme.Typography.Heading.hero)
                        .foregroundStyle(Theme.textPrimary)
                }

                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    ForEach(post.contentBlocks) { block in
                        blockView(block)
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.top, 20)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $isShowingSafari) {
            if let safariURL {
                SafariView(url: safariURL)
            }
        }
    }

    /// The paragraph with its links: the text's colour, underlined (as on
    /// Android), opening in the browser.
    static func linked(_ text: String, _ links: [NewsLink]) -> AttributedString {
        var attributed = AttributedString(text)
        for link in links {
            guard let range = Range(link.range, in: attributed) else { continue }
            attributed[range].link = link.url
            attributed[range].underlineStyle = .single
        }
        return attributed
    }

    @ViewBuilder
    private func blockView(_ block: NewsContentBlock) -> some View {
        switch block {
        case .paragraph(let text, let links):
            Text(Self.linked(text, links))
                .font(Theme.Typography.Copy.reading)
                .foregroundStyle(Theme.textPrimary)
                .tint(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .environment(\.openURL, OpenURLAction { url in
                    Analytics.shared.track(.linkOpened(target: "news"))
                    return .systemAction(url)
                })
        case .image(let url):
            RemoteArtworkView(url: url, cornerRadius: 2)
                .frame(maxWidth: .infinity)
                .frame(height: 200)
        case .videoEmbed(let url):
            PrimaryActionButton(title: L10n.newsWatchVideo, systemImage: "play.fill") {
                safariURL = url
                isShowingSafari = true
            }
        }
    }
}
