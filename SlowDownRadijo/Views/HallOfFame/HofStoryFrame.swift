import SwiftUI
import UIKit

/// What a story shows: whose award, for what, how much.
struct HofStoryContent: Equatable, Hashable {
    let kind: HofKind
    let period: HofPeriod
    let name: String
    let value: Int
}

/// The story (canvas "Story", 9:16), laid out at 360 × 640 points and
/// drawn at 3× (1080 × 1920).
///
/// The still parts are drawn once by SwiftUI (`ImageRenderer`): the purple
/// background with the logo and the web address, the headline, the medal,
/// the name. `draw(at:in:)` then puts each frame together with Core
/// Graphics: the headline rises in, the medal pops, the band of light
/// sweeps the logo's sun and then the medal, the name rises in, and it
/// holds. Rendering every frame with SwiftUI took close to a minute.
///
/// Fixed fonts and sizes: a picture, not a screen (no Dynamic Type, no
/// Mac scale).
@MainActor
final class HofStoryFrame {
    static let size = CGSize(width: 360, height: 640)
    static let scale: CGFloat = 3
    static let duration: Double = 6

    private static let padding = (top: CGFloat(64), bottom: CGFloat(92), side: CGFloat(28))
    private static let logoSize = CGSize(width: 84, height: 70)
    private static let medalWidth: CGFloat = 112

    private let background: CGImage
    private let headline: CGImage
    private let medal: CGImage
    private let name: CGImage
    private let logoMask: CGImage?
    private let headlineRect: CGRect
    private let medalRect: CGRect
    private let nameRect: CGRect
    private let logoRect: CGRect

    init?(_ content: HofStoryContent) {
        let palette = content.kind.palette
        let width = Self.size.width - 2 * Self.padding.side
        guard
            let background = Self.render(Background(), opaque: true),
            let domain = Self.render(DomainRow(), opaque: false),
            let headline = Self.render(Headline(lines: Self.headline(content)).frame(width: width), opaque: false),
            let medal = Self.render(
                HofMedalFace(
                    kicker: content.kind.medalKicker,
                    number: HofFormat.medalNumber(content.kind, content.period, showYear: true),
                    palette: palette, width: Self.medalWidth, thirdRing: true, kickerSize: 12, numberSize: 26
                ),
                opaque: false
            ),
            let name = Self.render(NameLines(content: content).frame(width: width), opaque: false)
        else { return nil }
        self.background = background
        self.headline = headline
        self.medal = medal
        self.name = name

        // The layout of the design: the logo on top, the web address at the
        // bottom, the headline, the medal and the name centred between them
        // (at least 48 pt under the logo, the air the story asked for).
        func size(_ image: CGImage) -> CGSize {
            CGSize(width: CGFloat(image.width) / Self.scale, height: CGFloat(image.height) / Self.scale)
        }
        let headlineSize = size(headline), medalSize = size(medal), nameSize = size(name)
        let domainHeight = size(domain).height
        let middleHeight = headlineSize.height + 14 + medalSize.height + 18 + nameSize.height
        let logoBottom = Self.padding.top + Self.logoSize.height
        let free = Self.size.height - Self.padding.bottom - domainHeight - logoBottom - middleHeight
        let top = logoBottom + max(48, free / 2)
        let centerX = Self.size.width / 2
        headlineRect = CGRect(x: centerX - headlineSize.width / 2, y: top, width: headlineSize.width, height: headlineSize.height)
        medalRect = CGRect(x: centerX - medalSize.width / 2, y: headlineRect.maxY + 14, width: medalSize.width, height: medalSize.height)
        nameRect = CGRect(x: centerX - nameSize.width / 2, y: medalRect.maxY + 18, width: nameSize.width, height: nameSize.height)

        // `BrandLogo` fitted into its 84 × 70 box, as SwiftUI places it.
        let logo = UIImage(named: "BrandLogo")
        let aspect = logo.map { $0.size.width / max($0.size.height, 1) } ?? 1.2
        let fitted = aspect > Self.logoSize.width / Self.logoSize.height
            ? CGSize(width: Self.logoSize.width, height: Self.logoSize.width / aspect)
            : CGSize(width: Self.logoSize.height * aspect, height: Self.logoSize.height)
        logoRect = CGRect(x: centerX - fitted.width / 2, y: Self.padding.top + (Self.logoSize.height - fitted.height) / 2,
                          width: fitted.width, height: fitted.height)
        logoMask = logo?.cgImage.flatMap(Self.alphaMask)
    }

    /// One frame at `time` seconds into `context` (1080 × 1920 pixels, Core
    /// Graphics' own coordinates).
    func draw(at time: Double, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        // Points, y down, like the layout.
        context.translateBy(x: 0, y: Self.size.height * Self.scale)
        context.scaleBy(x: Self.scale, y: -Self.scale)
        context.interpolationQuality = .high

        Self.draw(background, in: CGRect(origin: .zero, size: Self.size), context: context)

        // The band of light over the logo's sun.
        let logoShine = Self.sweep(time, start: 0.8, length: 1.5)
        if logoShine > 0, let logoMask {
            context.saveGState()
            context.translateBy(x: logoRect.minX, y: logoRect.maxY)
            context.scaleBy(x: 1, y: -1)
            let local = CGRect(origin: .zero, size: logoRect.size)
            context.clip(to: local, mask: logoMask)
            // The sun in `BrandLogo.png`, as fractions (here y goes up).
            let sun = CGRect(x: 0.378 * local.width, y: local.height * (1 - 0.069 - 0.315),
                             width: 0.258 * local.width, height: 0.315 * local.height)
            context.clip(to: sun)
            Self.drawBand(across: sun, at: logoShine, context: context)
            context.restoreGState()
        }

        // The headline rises in, slanted −4°.
        let rise = Self.ease(time, start: 0.1, length: 0.7)
        if rise > 0 {
            context.saveGState()
            context.setAlpha(rise)
            context.translateBy(x: headlineRect.midX, y: headlineRect.midY + 24 * (1 - rise))
            context.rotate(by: -4 * .pi / 180)
            Self.draw(headline, in: CGRect(x: -headlineRect.width / 2, y: -headlineRect.height / 2,
                                           width: headlineRect.width, height: headlineRect.height), context: context)
            context.restoreGState()
        }

        // The medal pops in (scale .5 → 1.07 → 1, −8° → 2° → 0°), then the
        // band of light sweeps it.
        let popOpacity = min(1, max(0, (time - 0.4) / 0.4))
        if popOpacity > 0 {
            context.saveGState()
            context.setAlpha(popOpacity)
            context.translateBy(x: medalRect.midX, y: medalRect.midY)
            context.rotate(by: Self.popRotation(time, start: 0.4) * .pi / 180)
            let scale = Self.popScale(time, start: 0.4)
            context.scaleBy(x: scale, y: scale)
            let local = CGRect(x: -medalRect.width / 2, y: -medalRect.height / 2, width: medalRect.width, height: medalRect.height)
            Self.draw(medal, in: local, context: context)
            let medalShine = Self.sweep(time, start: 1.6, length: 1.5)
            if medalShine > 0 {
                context.addPath(HofHexagon().path(in: local).cgPath)
                context.clip()
                context.setAlpha(popOpacity * 0.55)
                Self.drawBand(across: local, at: medalShine, context: context)
            }
            context.restoreGState()
        }

        // The name and the value rise in.
        let nameRise = Self.ease(time, start: 0.9, length: 0.7)
        if nameRise > 0 {
            context.saveGState()
            context.setAlpha(nameRise)
            Self.draw(name, in: nameRect.offsetBy(dx: 0, dy: 24 * (1 - nameRise)), context: context)
            context.restoreGState()
        }
    }

    /// One whole frame as an image (tests, previews).
    func image(at time: Double) -> CGImage? {
        let pixels = CGSize(width: Self.size.width * Self.scale, height: Self.size.height * Self.scale)
        guard let context = CGContext(data: nil, width: Int(pixels.width), height: Int(pixels.height), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return nil }
        draw(at: time, in: context)
        return context.makeImage()
    }

    // MARK: - Drawing helpers

    /// Draws `image` upright into `rect` of a y-down context.
    private static func draw(_ image: CGImage, in rect: CGRect, context: CGContext) {
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(image, in: CGRect(origin: .zero, size: rect.size))
        context.restoreGState()
    }

    /// The band of light (70 % of `rect`'s width) at `progress` across it.
    private static func drawBand(across rect: CGRect, at progress: CGFloat, context: CGContext) {
        let band = rect.width * 0.7
        let x = rect.minX - band + progress * (rect.width + band)
        let yellow = UIColor(red: 1, green: 0xD6 / 255, blue: 0x6B / 255, alpha: 1)
        let cream = UIColor(red: 1, green: 0xF6 / 255, blue: 0xDC / 255, alpha: 0.95)
        let colors = [yellow.withAlphaComponent(0), yellow.withAlphaComponent(0.85), cream,
                      yellow.withAlphaComponent(0.85), yellow.withAlphaComponent(0)].map(\.cgColor) as CFArray
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors,
                                        locations: [0, 0.3, 0.5, 0.7, 1]) else { return }
        context.drawLinearGradient(gradient, start: CGPoint(x: x, y: rect.midY), end: CGPoint(x: x + band, y: rect.midY), options: [])
    }

    /// The logo's shape as a grey mask (white where the logo is).
    private static func alphaMask(_ image: CGImage) -> CGImage? {
        let width = image.width, height = image.height
        guard let alpha = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue),
              let data = alpha.data else { return nil }
        alpha.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let provider = CGDataProvider(data: Data(bytes: data, count: width * height) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    private static func render(_ view: some View, opaque: Bool) -> CGImage? {
        let renderer = ImageRenderer(content: view.environment(\.dynamicTypeSize, .large))
        renderer.scale = scale
        renderer.isOpaque = opaque
        return renderer.cgImage
    }

    // MARK: - The still parts

    private struct Background: View {
        var body: some View {
            ZStack {
                Theme.brandPurple
                // The design's diagonal band and two yellow strokes.
                Canvas { context, _ in
                    var band = Path()
                    band.move(to: CGPoint(x: -20, y: 560))
                    band.addLine(to: CGPoint(x: 380, y: 470))
                    context.stroke(band, with: .color(Color(hex: 0x3A2F75)), lineWidth: 90)
                    var strokes = Path()
                    strokes.move(to: CGPoint(x: 0, y: 120))
                    strokes.addLine(to: CGPoint(x: 70, y: 110))
                    strokes.move(to: CGPoint(x: 290, y: 600))
                    strokes.addLine(to: CGPoint(x: 360, y: 590))
                    context.stroke(strokes, with: .color(Theme.sunYellow), lineWidth: 4)
                }
                VStack(spacing: 0) {
                    BrandLogoShine(sweep: 0)
                        .frame(width: HofStoryFrame.logoSize.width, height: HofStoryFrame.logoSize.height)
                    Spacer(minLength: 0)
                    DomainRow()
                }
                .padding(.top, HofStoryFrame.padding.top)
                .padding(.bottom, HofStoryFrame.padding.bottom)
            }
            .frame(width: HofStoryFrame.size.width, height: HofStoryFrame.size.height)
        }
    }

    private struct DomainRow: View {
        var body: some View {
            HStack(spacing: 10) {
                Rectangle().fill(Theme.sunYellow).frame(width: 30, height: 3)
                Text(L10n.hofStoryDomain)
                    .font(.custom("ManropeExtraLight-ExtraBold", fixedSize: 14))
                    .tracking(1.5)
                    .foregroundStyle(.white)
                Rectangle().fill(Theme.sunYellow).frame(width: 30, height: 3)
            }
        }
    }

    private struct Headline: View {
        let lines: [String]

        var body: some View {
            VStack(spacing: -2) {
                Text(L10n.hofTitle.uppercased())
                    .font(.custom("ManropeExtraLight-ExtraBold", fixedSize: 13))
                    .tracking(2.5)
                    .foregroundStyle(Theme.sunYellow)
                    .padding(.bottom, 6)
                ForEach(lines, id: \.self) { line in
                    Text(line.uppercased())
                        .font(.custom("ManropeExtraLight-ExtraBold", fixedSize: 25))
                        .tracking(-0.3)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .multilineTextAlignment(.center)
            // Room for the −4° slant.
            .padding(.vertical, 6)
        }
    }

    private struct NameLines: View {
        let content: HofStoryContent

        var body: some View {
            VStack(spacing: 6) {
                Text(content.name)
                    .font(.custom("ManropeExtraLight-ExtraBold", fixedSize: 30))
                    .tracking(-0.4)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("\(HofFormat.periodTitle(content.period, year: content.kind.isYear)) · \(HofFormat.valueLine(content.kind, content.value))")
                    .font(.custom("ManropeExtraLight-Bold", fixedSize: 15))
                    .foregroundStyle(Color(hex: 0xDCD3F5))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .multilineTextAlignment(.center)
        }
    }

    /// "Posluchač" / "měsíce" on two lines (the kind's title split at its
    /// first space).
    static func headline(_ content: HofStoryContent) -> [String] {
        let title = content.kind.title
        guard let space = title.firstIndex(of: " ") else { return [title] }
        return [String(title[..<space]), String(title[title.index(after: space)...])]
    }

    // MARK: - Timing

    /// 0 → 1 with ease-out over `length` seconds from `start`.
    static func ease(_ t: Double, start: Double, length: Double) -> Double {
        let x = min(1, max(0, (t - start) / length))
        return 1 - pow(1 - x, 3)
    }

    /// The band of light: ease-in-out across, 0 outside.
    static func sweep(_ t: Double, start: Double, length: Double) -> CGFloat {
        let x = (t - start) / length
        guard x > 0, x < 1 else { return 0 }
        return CGFloat(x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2)
    }

    /// .5 → 1.07 → 1 over 0.8 s.
    static func popScale(_ t: Double, start: Double) -> CGFloat {
        let x = (t - start) / 0.8
        if x <= 0 { return 0.5 }
        if x < 0.7 { return 0.5 + 0.57 * CGFloat(ease(x, start: 0, length: 0.7)) }
        if x < 1 { return 1.07 - 0.07 * CGFloat((x - 0.7) / 0.3) }
        return 1
    }

    /// −8° → 2° → 0° with the pop.
    static func popRotation(_ t: Double, start: Double) -> Double {
        let x = (t - start) / 0.8
        if x <= 0 { return -8 }
        if x < 0.7 { return -8 + 10 * ease(x, start: 0, length: 0.7) }
        if x < 1 { return 2 - 2 * (x - 0.7) / 0.3 }
        return 0
    }
}
