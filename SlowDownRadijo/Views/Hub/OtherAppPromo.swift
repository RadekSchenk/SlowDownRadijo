import CoreImage.CIFilterBuiltins
import SwiftUI

/// The other app (1.6): a phone offers the Mac app, the Mac offers the
/// phone apps. Offered where it fits, never as a pop-up: on the phone a
/// Menu row that sends the Mac link to oneself (a phone can't install a
/// Mac app); on the Mac QR codes for the phone's camera, in Nastavení and
/// once as a card on Živě. Android's Menu has the same row
/// (`HubScreen.kt`); `cross_app_promo` counts all of it.
enum StoreLinks {
    /// The App Store page: on a Mac it opens the Mac App Store (one app,
    /// universal purchase).
    static let appStore = URL(string: "https://apps.apple.com/app/id6830666156")!
    static let googlePlay = URL(string: "https://play.google.com/store/apps/details?id=cz.slowdownradijo.app")!
}

// MARK: - Phone: the Mac app

/// The Menu's row: the share sheet with the Mac app's link (AirDrop to
/// the Mac, Messages, e-mail).
struct MacAppShareRow: View {
    var body: some View {
        ShareLink(
            item: StoreLinks.appStore,
            subject: Text(L10n.promoMacShareText),
            message: Text(L10n.promoMacShareText)
        ) {
            ListRow(title: L10n.promoMacRowTitle, subtitle: L10n.promoMacRowSubtitle) {
                ListRowIcon(systemName: "laptopcomputer")
            } trailing: {
                ListRowChevron()
            }
        }
        .buttonStyle(.plain)
        .simultaneousGesture(TapGesture().onEnded {
            Analytics.shared.track(.crossAppPromo(action: "shared", target: "mac", placement: "menu"))
        })
    }
}

// MARK: - Mac: the phone apps

/// A QR code, sharp at any size.
struct QRCodeImage: View {
    let url: URL

    var body: some View {
        if let image = Self.image(for: url.absoluteString) {
            Image(uiImage: image)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
        } else {
            Color.clear
        }
    }

    private static func image(for text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

/// Two QR codes, iPhone and Android, with a line on why.
struct PhoneAppsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(alignment: .top) {
                Text(L10n.promoPhoneSheetTitle)
                    .font(Theme.Typography.Manrope.extraBold(size: 26, relativeTo: .title))
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 0)
                HeaderIconButton(systemName: "xmark") { dismiss() }
                    .accessibilityLabel(L10n.close)
            }

            Text(L10n.promoPhoneSheetBody)
                .font(Theme.Typography.Manrope.regular(size: 14, relativeTo: .body))
                .foregroundStyle(Theme.textPrimary.opacity(0.75))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 20) {
                code(StoreLinks.appStore, label: "iPhone", symbol: "apple.logo")
                code(StoreLinks.googlePlay, label: "Android", symbol: "smartphone")
            }
        }
        .padding(32)
        .frame(width: 520)
        .background(Theme.background)
    }

    private func code(_ url: URL, label: String, symbol: String) -> some View {
        VStack(spacing: 14) {
            QRCodeImage(url: url)
                .padding(14)
                .background(Color.white, in: RoundedRectangle(cornerRadius: Theme.Radius.option, style: .continuous))
                .frame(width: 200, height: 200)
                .accessibilityLabel("\(label) QR")
            Label(label, systemImage: symbol)
                .font(Theme.Typography.Manrope.bold(size: 14, relativeTo: .subheadline))
                .foregroundStyle(Theme.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
    }
}

/// Živě's card, once: until it's closed or its codes were opened.
struct PhoneAppsCard: View {
    let onOpen: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 20) {
            Image(systemName: "iphone")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Theme.lavender)
                .frame(width: 48, height: 48)
                .background(Theme.hairline(0.08), in: RoundedRectangle(cornerRadius: Theme.Radius.toast, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.promoPhoneCardTitle)
                    .font(Theme.Typography.Manrope.extraBold(size: 15, relativeTo: .headline))
                    .foregroundStyle(Theme.textPrimary)
                Text(L10n.promoPhoneCardBody)
                    .font(Theme.Typography.Manrope.regular(size: 13, relativeTo: .subheadline))
                    .foregroundStyle(Theme.textPrimary.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: onOpen) {
                Text(L10n.promoPhoneCardButton)
                    .font(Theme.Typography.Manrope.extraBold(size: 13, relativeTo: .subheadline))
                    .foregroundStyle(Theme.background)
                    .padding(.horizontal, 16)
                    .frame(height: 34)
                    .background(Color.white, in: Capsule())
                    .fixedSize()
            }
            .buttonStyle(MacHoverStyle())

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.lavender)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.close)
        }
        .padding(20)
        .background(Theme.statsCard, in: RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
                .strokeBorder(Theme.hairline(0.06))
        }
    }
}
