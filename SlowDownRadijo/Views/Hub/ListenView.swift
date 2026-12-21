import SwiftUI

/// Menu → "Jak nás pustit" (1.5): the station's web page
/// slowdownradijo.cz/jak-si-nas-pustit, made into a screen. DAB+ with the
/// coverage map and its transmitters, the car, home devices, and the other
/// services that carry the stream. As `ListenScreen` on Android.
///
/// Store rules: links only to the station's own pages on other services
/// (no other app store, no other platform named); the car text names
/// CarPlay here and Android Auto on Android.
struct ListenView: View {
    @ObservedObject private var loc = LocalizationManager.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                BackHeaderView(title: L10n.listenTitle, onBack: { dismiss() })

                Text(L10n.listenIntro)
                    .font(Theme.Typography.Copy.body)
                    .foregroundStyle(Theme.mutedText)
                    .fixedSize(horizontal: false, vertical: true)

                section(L10n.listenDabTitle, icon: "dot.radiowaves.left.and.right", text: L10n.listenDabText)
                DabCoverageMap()

                section(L10n.listenCarTitle, icon: "car.fill", text: L10n.listenCarText)
                section(L10n.listenHomeTitle, icon: "tv.fill", text: L10n.listenHomeText)

                links
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .background(Theme.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { Analytics.shared.screen(.listen) }
    }

    private func section(_ title: String, icon: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.liveRed)
                    .frame(width: 32, height: 32)
                    .background(Theme.liveRed.opacity(0.15), in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
                    .accessibilityHidden(true)
                Text(title)
                    .font(Theme.Typography.Heading.section)
                    .foregroundStyle(Theme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(text)
                .font(Theme.Typography.Copy.body)
                .foregroundStyle(Theme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, Theme.Spacing.sm)
    }

    private var links: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L10n.listenLinksTitle)
                .font(Theme.Typography.Heading.section)
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, Theme.Spacing.sm)
                .padding(.bottom, 4)
            ForEach(ListenLink.all) { link in
                ListDivider()
                Button {
                    Analytics.shared.track(.linkOpened(target: link.id))
                    openURL(link.url)
                } label: {
                    ListRow(title: link.title, subtitle: link.kind.label) {
                        ListRowIcon(systemName: link.icon)
                    } trailing: {
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(.isLink)
            }
            ListDivider()
        }
    }
}

/// The places that carry the stream, in the order of the web page.
struct ListenLink: Identifiable {
    enum Kind {
        case web, app, station

        var label: String {
            switch self {
            case .web: return L10n.listenLinkWeb
            case .app: return L10n.listenLinkApp
            case .station: return L10n.listenLinkStation
            }
        }
    }

    /// Also the `link_opened` target.
    let id: String
    let title: String
    let kind: Kind
    let icon: String
    let url: URL

    static let all: [ListenLink] = [
        ListenLink(id: "playcz", title: "Play.cz", kind: .web, icon: "play.circle.fill",
                   url: URL(string: "https://listen.play.cz/player?format&shortcut=radio-slowdown")!),
        ListenLink(id: "playcz_app", title: "Play.cz", kind: .app, icon: "apps.iphone",
                   url: URL(string: "https://aplikace.play.cz/")!),
        ListenLink(id: "tunein", title: "TuneIn", kind: .station, icon: "radio.fill",
                   url: URL(string: "https://tunein.com/radio/Slow-Down-Radio-s334543/")!),
        ListenLink(id: "apple_music", title: "Apple Music", kind: .station, icon: "music.note",
                   url: URL(string: "https://music.apple.com/cz/station/slow-down-radio/ra.1774860528?l=cs")!),
        ListenLink(id: "ceskaradiaonline", title: "Česká rádia online", kind: .web, icon: "globe",
                   url: URL(string: "https://ceskaradiaonline.cz/slow-down/")!),
        ListenLink(id: "radiohub", title: "Radiohub", kind: .web, icon: "globe",
                   url: URL(string: "https://radiohub.cz/radio/slow-down-radijo")!),
    ]
}

/// A DAB+ transmitter on the coverage map; `x`, `y` relative to the image
/// (`tools/listen/dab_coverage_map.py` prints them). Seven in the Play.cz
/// network and seven in Fiera touch. Two at the same `place` are too close for
/// two pins: they share one and differ by `site`.
struct DabTransmitter: Identifiable, Equatable {
    enum Site: String {
        case klet, town, cernaHora, cableCar

        var name: String {
            switch self {
            case .klet: return "Kleť"
            case .town: return L10n.listenSiteTown
            case .cernaHora: return "Černá hora"
            case .cableCar: return L10n.listenSiteCableCar
            }
        }
    }

    let place: String
    var site: Site?
    let x: CGFloat
    let y: CGFloat

    var id: String { site.map { "\(place)-\($0.rawValue)" } ?? place }
    var name: String { site.map { "\(place) – \($0.name)" } ?? place }

    static let all: [DabTransmitter] = [
        // Play.cz
        DabTransmitter(place: "Praha", x: 0.3511, y: 0.3983),
        DabTransmitter(place: "Brno", x: 0.6966, y: 0.6760),
        DabTransmitter(place: "Ostrava", x: 0.9000, y: 0.4850),
        DabTransmitter(place: "Ústí nad Labem", x: 0.3193, y: 0.1635),
        DabTransmitter(place: "Liberec", x: 0.4293, y: 0.1393),
        DabTransmitter(place: "České Budějovice", site: .klet, x: 0.3262, y: 0.8710),
        // Fiera touch
        DabTransmitter(place: "České Budějovice", site: .town, x: 0.3567, y: 0.8223),
        DabTransmitter(place: "Tábor", x: 0.3847, y: 0.6562),
        // Play.cz
        DabTransmitter(place: "Trutnov", site: .cernaHora, x: 0.5393, y: 0.1708),
        // Fiera touch
        DabTransmitter(place: "Trutnov", site: .cableCar, x: 0.5393, y: 0.1708),
        DabTransmitter(place: "Klínovec", x: 0.1337, y: 0.2766),
        DabTransmitter(place: "Jihlava", x: 0.5088, y: 0.6642),
        DabTransmitter(place: "Třebíč", x: 0.5611, y: 0.7291),
        DabTransmitter(place: "Jemnice", x: 0.5155, y: 0.8065),
    ]

    /// The pins: the transmitters of each place, in the order of `all`.
    static let pins: [[DabTransmitter]] = all.reduce(into: []) { pins, transmitter in
        if let index = pins.firstIndex(where: { $0[0].place == transmitter.place }) {
            pins[index].append(transmitter)
        } else {
            pins.append([transmitter])
        }
    }

    /// What a tap on a pin selects: its transmitters one after another, then none.
    static func next(in pin: [DabTransmitter], after selected: DabTransmitter?) -> DabTransmitter? {
        guard let selected, let index = pin.firstIndex(of: selected) else { return pin.first }
        return index + 1 < pin.count ? pin[index + 1] : nil
    }
}

/// The coverage map with its transmitters: tap a pin (or a name below) and
/// it lights up with its name.
struct DabCoverageMap: View {
    @ObservedObject private var loc = LocalizationManager.shared
    @State private var selected: DabTransmitter?

    private static let aspect: CGFloat = 1400.0 / 802.0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            GeometryReader { proxy in
                let size = proxy.size
                ZStack(alignment: .topLeading) {
                    Image("DabCoverage")
                        .resizable()
                        .aspectRatio(Self.aspect, contentMode: .fit)
                        .frame(width: size.width, height: size.height)
                        .accessibilityLabel(L10n.listenMapA11y)
                    ForEach(DabTransmitter.pins, id: \.first?.place) { transmitters in
                        let shown = transmitters.first { $0 == selected } ?? transmitters[0]
                        pin(shown, of: transmitters)
                            .position(x: shown.x * size.width, y: shown.y * size.height)
                    }
                    if let selected {
                        // Half the callout's width: names with a site are longer.
                        let half: CGFloat = selected.site == nil ? 70 : 105
                        callout(selected.name)
                            .position(x: min(max(selected.x * size.width, half), size.width - half),
                                      y: max(selected.y * size.height - 30, 14))
                            .transition(.opacity.combined(with: .scale(scale: 0.9)))
                            .allowsHitTesting(false)
                    }
                }
            }
            .aspectRatio(Self.aspect, contentMode: .fit)
            .padding(12)
            .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: Theme.Radius.option, style: .continuous))

            HStack(spacing: 16) {
                legend(Theme.liveRed, L10n.listenMapGood)
                legend(Color(hex: 0x8E2E58), L10n.listenMapWeak)
            }
            Text(L10n.listenMapCaption)
                .font(Theme.Typography.Copy.label)
                .foregroundStyle(Theme.subtleText)
            transmitterNames
        }
        .animation(Motion.smoothOut(Motion.fast), value: selected)
    }

    private func pin(_ transmitter: DabTransmitter, of transmitters: [DabTransmitter]) -> some View {
        let isSelected = selected == transmitter
        return Button {
            selected = DabTransmitter.next(in: transmitters, after: selected)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.system(size: isSelected ? 12 : 10, weight: .bold))
                .foregroundStyle(isSelected ? Theme.liveRed : Theme.textPrimary)
                .frame(width: isSelected ? 26 : 20, height: isSelected ? 26 : 20)
                .background(Circle().fill(isSelected ? Color.white : Theme.background))
                .overlay(Circle().strokeBorder(Color.white.opacity(isSelected ? 0 : 0.85), lineWidth: 1.5))
                .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.listenTransmitterA11y(transmitter.name))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func callout(_ name: String) -> some View {
        Text(name)
            .font(Theme.Typography.Manrope.extraBold(size: 13, relativeTo: .footnote))
            .foregroundStyle(Theme.background)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(Color.white, in: Capsule())
            .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(color)
                .frame(width: 14, height: 14)
            Text(text)
                .font(Theme.Typography.Copy.label)
                .foregroundStyle(Theme.mutedText)
        }
        .accessibilityElement(children: .combine)
    }

    /// "Vysílače": the names as chips; tapping one shows it on the map.
    private var transmitterNames: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.listenTransmittersTitle)
                .font(Theme.Typography.Manrope.bold(size: 14, relativeTo: .subheadline))
                .foregroundStyle(Theme.textPrimary)
            ChipWrapLayout(spacing: 6) {
                ForEach(DabTransmitter.all) { transmitter in
                    let isSelected = selected == transmitter
                    Button {
                        selected = isSelected ? nil : transmitter
                    } label: {
                        Text(transmitter.name)
                            .font(Theme.Typography.Manrope.semibold(size: 13, relativeTo: .footnote))
                            .foregroundStyle(isSelected ? Theme.textPrimary : Theme.mutedText)
                            .padding(.horizontal, 10)
                            .frame(height: 30)
                            .background(isSelected ? Theme.liveRed.opacity(0.22) : Theme.statsCard, in: Capsule())
                            .overlay(Capsule().strokeBorder(isSelected ? Theme.liveRed.opacity(0.7) : .clear, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }
}

/// Lays its children out in rows, wrapping to the next one when full.
struct ChipWrapLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(maxX, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
