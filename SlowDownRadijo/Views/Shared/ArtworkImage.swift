import SwiftUI
import UIKit

/// A picture filling the frame it is given, and the placeholder until there
/// is one. Every show, host and cover photo goes through here.
///
/// On the Mac it is first made exactly as big as it is drawn. The photos are
/// up to 1600 px and a list draws them at 48 pt: the system shrinks them by
/// skipping pixels, which on the Mac's screens (one or two pixels to a point,
/// not three) left them grainy.
struct ArtworkImage<Placeholder: View>: View {
    enum Source: Hashable {
        case asset(String)
        case url(URL)
        case image(UIImage)
    }

    let source: Source?
    @ViewBuilder var placeholder: Placeholder

    var body: some View {
        if Platform.isMac {
            FittedArtwork(source: source) { placeholder }
        } else {
            switch source {
            case .asset(let name):
                Image(name).resizable().scaledToFill()
            case .image(let image):
                Image(uiImage: image).resizable().scaledToFill()
            case .url(let url):
                AsyncImage(url: url, transaction: Transaction(animation: Motion.smoothOut(Motion.fast))) { phase in
                    if case .success(let image) = phase {
                        image.resizable().scaledToFill().transition(.opacity)
                    } else {
                        placeholder
                    }
                }
            case nil:
                placeholder
            }
        }
    }
}

/// The Mac's side of `ArtworkImage`.
private struct FittedArtwork<Placeholder: View>: View {
    typealias Source = ArtworkImage<Placeholder>.Source

    let source: Source?
    @ViewBuilder var placeholder: Placeholder

    @Environment(\.displayScale) private var displayScale
    @State private var fitted: UIImage?
    /// What `fitted` was made from.
    @State private var fittedSource: Source?

    private struct Request: Hashable {
        let source: Source?
        let pixels: CGSize
    }

    var body: some View {
        GeometryReader { proxy in
            let request = Request(source: source, pixels: pixels(proxy.size))
            ZStack {
                if let fitted, fittedSource == source {
                    Image(uiImage: fitted).resizable().scaledToFill()
                } else if case .asset(let name) = source {
                    // Bundled: there at once, sharpened a moment later.
                    Image(name).resizable().scaledToFill()
                } else {
                    placeholder
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
            .task(id: request) { await fit(request) }
        }
    }

    /// Whole pixels; a big picture in steps, so a window being resized
    /// doesn't make a new one with every point.
    private func pixels(_ size: CGSize) -> CGSize {
        func round(_ points: CGFloat) -> CGFloat {
            let pixels = (points * displayScale).rounded(.up)
            return pixels > 400 ? (pixels / 64).rounded(.up) * 64 : pixels
        }
        return CGSize(width: round(size.width), height: round(size.height))
    }

    private func fit(_ request: Request) async {
        guard let source = request.source, request.pixels.width > 0, request.pixels.height > 0 else { return }
        let key: NSString? = switch source {
        case .asset(let name): "\(name) \(request.pixels)" as NSString
        case .url(let url): "\(url.absoluteString) \(request.pixels)" as NSString
        case .image: nil
        }
        if let key, let cached = ArtworkFitting.cache.object(forKey: key) {
            fitted = cached
            fittedSource = source
            return
        }
        let original: UIImage? = switch source {
        case .asset(let name): UIImage(named: name)
        case .image(let image): image
        case .url(let url): await ArtworkFitting.load(url)
        }
        guard let original, !Task.isCancelled else { return }
        let result = await ArtworkFitting.fill(original, pixels: request.pixels)
        guard !Task.isCancelled else { return }
        if let key { ArtworkFitting.cache.setObject(result, forKey: key) }
        fitted = result
        fittedSource = source
    }
}

private enum ArtworkFitting {
    nonisolated(unsafe) static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 200
        return cache
    }()

    /// Through the shared URL cache, as `AsyncImage`.
    static func load(_ url: URL) async -> UIImage? {
        guard let (data, _) = try? await URLSession.shared.data(from: url) else { return nil }
        return UIImage(data: data)
    }

    /// The picture covering `pixels`, never larger than it is.
    static func fill(_ image: UIImage, pixels: CGSize) async -> UIImage {
        await Task.detached(priority: .userInitiated) {
            let width = image.size.width * image.scale, height = image.size.height * image.scale
            guard width > 0, height > 0 else { return image }
            let ratio = max(pixels.width / width, pixels.height / height)
            guard ratio < 1 else { return image }
            let size = CGSize(width: (width * ratio).rounded(.up), height: (height * ratio).rounded(.up))
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.preferredRange = .standard
            return UIGraphicsImageRenderer(size: size, format: format).image { context in
                context.cgContext.interpolationQuality = .high
                image.draw(in: CGRect(origin: .zero, size: size))
            }
        }.value
    }
}

extension ArtworkImage {
    /// A show's photo: the bundled one, else the web's.
    static func source(asset: String?, url: URL?) -> Source? {
        if let asset, UIImage(named: asset) != nil { return .asset(asset) }
        return url.map(Source.url)
    }
}
