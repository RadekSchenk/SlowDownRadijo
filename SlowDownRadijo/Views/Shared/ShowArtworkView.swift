import SwiftUI
import UIKit

/// A show's square photo at a given size: the bundled one
/// (`Show.artworkName`) where the show has it, else the web's
/// (`Show.imageURL`, cropped to the square from its centre), else — and
/// while that loads — `ShowArtworkPlaceholder`. The same picture the home
/// screen's cover shows for the show on air.
struct ShowArtworkView: View {
    let show: Show
    let size: CGFloat
    var cornerRadius: CGFloat = Theme.Radius.tile

    var body: some View {
        ArtworkImage(source: ArtworkImage<ShowArtworkPlaceholder>.source(asset: show.artworkName, url: show.imageURL)) { ShowArtworkPlaceholder(cornerRadius: 0) }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityHidden(true)
    }
}
