import SwiftUI

/// Menu → "O rádiu" (1.5): who we are (the web's "O nás" rewritten for the
/// app), how to reach us, who runs the station and our partners. As
/// `AboutScreen` on Android.
struct AboutView: View {
    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    static let email = "info@slowdownradijo.cz"
    static let phone = "+420 724 820 859"

    struct Partner: Identifiable {
        let name: String
        let url: URL
        var id: String { name }
    }

    static let partners: [Partner] = [
        Partner(name: "Molotow Praha", url: URL(string: "https://blog.molotow.cz/molotow-praha/")!),
        Partner(name: "U Merkura", url: URL(string: "https://www.umerkura.cz/")!),
        Partner(name: "Brýlárna", url: URL(string: "https://brylarna.cz/")!),
        Partner(name: "Sonos", url: URL(string: "https://www.sonos.com/cs-cz")!),
        Partner(name: "moovement", url: URL(string: "https://www.instagram.com/m.o.o.v.e.m.e.n.t/")!),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                BackHeaderView(title: L10n.aboutTitle, onBack: { dismiss() })

                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    // Made at exactly this size (64 pt tall, 1x–3x), as in the
                    // Mac's sidebar: the big wordmark scaled down breaks up at 1x.
                    Image("SidebarLogo")
                        .accessibilityHidden(true)
                    Text(L10n.aboutTagline)
                        .font(Theme.Typography.Heading.hero)
                        .foregroundStyle(Theme.textPrimary)
                    Text(L10n.aboutText)
                        .font(Theme.Typography.Copy.reading)
                        .foregroundStyle(Theme.textPrimary.opacity(0.92))
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(L10n.aboutHistory)
                        .font(Theme.Typography.Copy.body)
                        .foregroundStyle(Theme.mutedText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                section(L10n.aboutContactTitle) {
                    ListDivider()
                    contactRow(icon: "envelope.fill", title: L10n.aboutEmail, value: Self.email,
                               url: URL(string: "mailto:\(Self.email)")!, target: "about_email")
                    ListDivider()
                    contactRow(icon: "phone.fill", title: L10n.aboutPhone, value: Self.phone,
                               url: URL(string: "tel:\(Self.phone.replacingOccurrences(of: " ", with: ""))")!, target: "about_phone")
                    ListDivider()
                }

                section(L10n.aboutOperatorTitle) {
                    Text("Slow Down Radio s.r.o.\nIČO 23309440\nJeseniova 1575/69, 130 00 Praha 3")
                        .font(Theme.Typography.Copy.body)
                        .foregroundStyle(Theme.mutedText)
                        .lineSpacing(3)
                        .textSelection(.enabled)
                }

                section(L10n.aboutPartnersTitle) {
                    ForEach(Self.partners) { partner in
                        ListDivider()
                        Button {
                            Analytics.shared.track(.linkOpened(target: "partner"))
                            openURL(partner.url)
                        } label: {
                            HStack {
                                Text(partner.name)
                                    .font(Theme.Typography.Heading.item)
                                    .foregroundStyle(Theme.textPrimary)
                                Spacer(minLength: Theme.Spacing.sm)
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(Theme.textPrimary)
                            }
                            .padding(.vertical, Theme.Spacing.md)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(.isLink)
                    }
                    ListDivider()
                }
            }
            .padding(.horizontal, Theme.Spacing.page)
            .padding(.top, 20)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { Analytics.shared.screen(.about) }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(Theme.Typography.Heading.section)
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 10)
            content()
        }
        .padding(.top, Theme.Spacing.sm)
    }

    private func contactRow(icon: String, title: String, value: String, url: URL, target: String) -> some View {
        Button {
            Analytics.shared.track(.linkOpened(target: target))
            openURL(url)
        } label: {
            ListRow(title: value, subtitle: title) {
                ListRowIcon(systemName: icon)
            } trailing: {
                ListRowChevron()
            }
        }
        .buttonStyle(.plain)
    }
}
