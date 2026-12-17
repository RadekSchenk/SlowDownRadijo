import SwiftUI

/// The Síň slávy hexagon (canvas "Síň slávy a odznaky (1.7)"), drawn in the
/// design's 96 × 104 box: the outline, the inner ring, and on the story a
/// third, fainter ring.
struct HofHexagon: Shape {
    enum Ring { case outline, inner, third }
    var ring: Ring = .outline

    func path(in rect: CGRect) -> Path {
        let points: [CGPoint]
        switch ring {
        case .outline: points = [.init(x: 48, y: 4), .init(x: 86, y: 26), .init(x: 86, y: 78), .init(x: 48, y: 100), .init(x: 10, y: 78), .init(x: 10, y: 26)]
        case .inner: points = [.init(x: 48, y: 12), .init(x: 79, y: 30), .init(x: 79, y: 74), .init(x: 48, y: 92), .init(x: 17, y: 74), .init(x: 17, y: 30)]
        case .third: points = [.init(x: 48, y: 19), .init(x: 73, y: 33.5), .init(x: 73, y: 70.5), .init(x: 48, y: 85), .init(x: 23, y: 70.5), .init(x: 23, y: 33.5)]
        }
        let sx = rect.width / 96, sy = rect.height / 104
        var path = Path()
        path.addLines(points.map { CGPoint(x: rect.minX + $0.x * sx, y: rect.minY + $0.y * sy) })
        path.closeSubpath()
        return path
    }
}

/// The warm band of light that sweeps the logo's sun (`AnimatedBrandLogo`)
/// and the medals: sunlight yellow at the rims, near-white in the middle.
struct HofShineBand: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: Color(hex: 0xFFD66B, alpha: 0.85), location: 0.3),
                .init(color: Color(hex: 0xFFF6DC, alpha: 0.95), location: 0.5),
                .init(color: Color(hex: 0xFFD66B, alpha: 0.85), location: 0.7),
                .init(color: .clear, location: 1),
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

/// A medal as it looks at one moment: the hexagon in its colours, the
/// kicker (MĚSÍC, CHAT, ROK) and "#1" or the year, and the band of light at
/// `shine` (0 waits left of it, 1 has passed out right). Also drawn frame by
/// frame into the story video.
struct HofMedalFace: View {
    let kicker: String
    let number: String
    let palette: HofPalette
    let width: CGFloat
    var ringWidth: CGFloat = 2.5
    var thirdRing = false
    var shine: CGFloat = 0
    var kickerSize: CGFloat?
    var numberSize: CGFloat?

    var height: CGFloat { width * 104 / 96 }

    var body: some View {
        ZStack {
            HofHexagon().fill(palette.fill)
            HofHexagon(ring: .inner)
                .stroke(palette.ring, lineWidth: ringWidth * width / 96)
            if thirdRing {
                HofHexagon(ring: .third)
                    .stroke(palette.ring.opacity(0.45), lineWidth: width / 96)
            }
            VStack(spacing: 0) {
                Text(kicker)
                    .font(font(weight: "ExtraBold", size: kickerSize ?? max(8, width * 0.14)))
                    .tracking((kickerSize ?? width * 0.14) * 0.1)
                Text(number)
                    .font(font(weight: "ExtraBold", size: numberSize ?? width * 0.31))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .foregroundStyle(palette.ink)
            .padding(.horizontal, width * 0.14)
            if shine > 0, shine < 1 {
                GeometryReader { proxy in
                    let band = proxy.size.width * 0.7
                    HofShineBand()
                        .frame(width: band, height: proxy.size.height)
                        .offset(x: -band + shine * (proxy.size.width + band))
                }
                .clipShape(HofHexagon())
                .opacity(0.55)
                .allowsHitTesting(false)
            }
        }
        .frame(width: width, height: height)
    }

    /// Fixed sizes: the medal is a picture, its text doesn't grow with
    /// Dynamic Type (the medal's accessibility label carries it).
    private func font(weight: String, size: CGFloat) -> Font {
        .custom("ManropeExtraLight-\(weight)", fixedSize: size)
    }
}

/// A medal on screen: pops in (scale .6 → 1.06 → 1) after `popDelay`, and the
/// band of light sweeps it every `shineInterval` seconds from `shineDelay`.
/// Still with Reduce Motion.
struct HofMedal: View {
    let kind: HofKind
    let number: String
    let width: CGFloat
    var palette: HofPalette?
    var ringWidth: CGFloat = 2.5
    var kickerSize: CGFloat?
    var numberSize: CGFloat?
    var popDelay: Double? = nil
    var shineDelay: Double? = nil
    var shineInterval: Double = 6

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var popped = false
    @State private var shine: CGFloat = 0

    var body: some View {
        HofMedalFace(
            kicker: kind.medalKicker,
            number: number,
            palette: palette ?? kind.palette,
            width: width,
            ringWidth: ringWidth,
            shine: shine,
            kickerSize: kickerSize,
            numberSize: numberSize
        )
        .scaleEffect(popDelay == nil || popped || reduceMotion ? 1 : 0.6)
        .opacity(popDelay == nil || popped || reduceMotion ? 1 : 0)
        .accessibilityHidden(true)
        .onAppear {
            guard let popDelay, !reduceMotion, !popped else { return }
            withAnimation(.timingCurve(0.2, 0.9, 0.3, 1.2, duration: 0.7).delay(popDelay)) { popped = true }
        }
        .task {
            guard let shineDelay, !reduceMotion else { return }
            try? await Task.sleep(for: .seconds(shineDelay))
            while !Task.isCancelled {
                shine = 0.001
                withAnimation(.easeInOut(duration: shineInterval * 0.3)) { shine = 0.999 }
                try? await Task.sleep(for: .seconds(shineInterval))
            }
        }
    }
}

/// The small hexagon next to a name in the chat and in lists.
struct HofMiniBadge: View {
    let kind: HofKind
    var width: CGFloat = 14
    var ring = false

    var body: some View {
        ZStack {
            HofHexagon().fill(kind.palette.fill)
            if ring {
                HofHexagon(ring: .inner).stroke(kind.palette.ring, lineWidth: 6 * width / 96)
            }
        }
        .frame(width: width, height: width * 104 / 96)
        .accessibilityHidden(true)
    }
}

/// A four-pointed star that twinkles (opacity .25 ↔ 1, scale .7 ↔ 1).
struct HofTwinkle: View {
    let size: CGFloat
    let color: Color
    let period: Double
    let delay: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bright = false

    var body: some View {
        HofStar()
            .fill(color)
            .frame(width: size, height: size)
            .scaleEffect(reduceMotion ? 1 : bright ? 1 : 0.7)
            .opacity(reduceMotion ? 0.8 : bright ? 1 : 0.25)
            .accessibilityHidden(true)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: period / 2).repeatForever(autoreverses: true).delay(delay)) {
                    bright = true
                }
            }
    }
}

struct HofStar: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        let k = r * 0.3
        var path = Path()
        path.move(to: CGPoint(x: c.x, y: c.y - r))
        path.addLine(to: CGPoint(x: c.x + k, y: c.y - k))
        path.addLine(to: CGPoint(x: c.x + r, y: c.y))
        path.addLine(to: CGPoint(x: c.x + k, y: c.y + k))
        path.addLine(to: CGPoint(x: c.x, y: c.y + r))
        path.addLine(to: CGPoint(x: c.x - k, y: c.y + k))
        path.addLine(to: CGPoint(x: c.x - r, y: c.y))
        path.addLine(to: CGPoint(x: c.x - k, y: c.y - k))
        path.closeSubpath()
        return path
    }
}

/// The white button with the download arrow: "Uložit story do Fotek".
struct HofStoryButton: View {
    let title: String
    var height: CGFloat = 52
    var isSaving = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isSaving {
                    ProgressView().tint(Theme.brandPurple)
                } else {
                    Image(systemName: "arrow.down.to.line")
                        .font(.system(size: 17, weight: .bold))
                }
                Text(isSaving ? L10n.hofStorySaving : title)
                    .font(Theme.Typography.Manrope.extraBold(size: 16, relativeTo: .headline))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(Theme.brandPurple)
            .frame(maxWidth: .infinity, minHeight: height)
            .padding(.horizontal, 12)
            .background(Color.white, in: RoundedRectangle(cornerRadius: height > 48 ? 14 : 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isSaving)
    }
}
