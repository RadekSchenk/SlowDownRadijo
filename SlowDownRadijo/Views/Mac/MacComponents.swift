import SwiftUI
import UIKit

/// Small pieces the Mac's pages share (docs/mac.md, Figma "Mac app ·
/// komponenty"). Sizes are given before the Mac's 1.15 font scale
/// (`Theme.Typography.Manrope.scale`), so a 48 here is Figma's 55.

/// A show's photo filling whatever frame it is given (wide on the Živě
/// hero and cards), unlike `ShowArtworkView`, which is square.
struct MacShowImage: View {
    let show: Show
    var cornerRadius: CGFloat = 12

    var body: some View {
        Color.clear
            .overlay { artwork }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var artwork: some View {
        if let name = show.artworkName, UIImage(named: name) != nil {
            Image(name).resizable().scaledToFill()
        } else if let url = show.imageURL {
            AsyncImage(url: url, transaction: Transaction(animation: Motion.smoothOut(Motion.fast))) { phase in
                if case .success(let image) = phase {
                    image.resizable().scaledToFill().transition(.opacity)
                } else {
                    ShowArtworkPlaceholder(cornerRadius: 0)
                }
            }
        } else {
            ShowArtworkPlaceholder(cornerRadius: 0)
        }
    }
}

/// A page's title on the Mac: big, with an optional line under it.
struct MacPageTitle: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(Theme.Typography.Manrope.extraBold(size: 34, relativeTo: .largeTitle))
                .foregroundStyle(Theme.textPrimary)
            if let subtitle {
                Text(subtitle)
                    .font(Theme.Typography.Manrope.semibold(size: 14, relativeTo: .subheadline))
                    .foregroundStyle(Theme.mutedText)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A section's heading with a link on the right ("Dál dnes … Celý program ›").
struct MacSectionHeader: View {
    let title: String
    var link: String?
    var action: () -> Void = {}

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Theme.Typography.Manrope.extraBold(size: 20, relativeTo: .title3))
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 16)
            if let link {
                Button(action: action) {
                    HStack(spacing: 4) {
                        Text(link)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .font(Theme.Typography.Manrope.bold(size: 13, relativeTo: .subheadline))
                    .foregroundStyle(Theme.mutedText)
                    .contentShape(Rectangle())
                }
                .buttonStyle(MacHoverStyle())
            }
        }
    }
}

/// Small caps label, lavender: "PŘIPOMENU TI", "PRÁVĚ VYSÍLÁME".
struct MacKicker: View {
    let text: String
    var color: Color = Theme.lavender

    var body: some View {
        Text(text.uppercased())
            .font(Theme.Typography.Manrope.extraBold(size: 11, relativeTo: .caption))
            .tracking(1.1)
            .foregroundStyle(color)
    }
}

/// The red "ŽIVĚ" pill (player bar, Program's row on air).
struct MacLivePill: View {
    var text: String = L10n.macLive

    var body: some View {
        Text(text.uppercased())
            .font(Theme.Typography.Manrope.extraBold(size: 10, relativeTo: .caption2))
            .tracking(0.8)
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Theme.liveRed, in: Capsule())
            .lineLimit(1)
            // Never squeezed into two lines by a long name beside it.
            .fixedSize()
    }
}

/// A pointer over a button lights it up a little (no finger on the Mac).
struct MacHoverStyle: ButtonStyle {
    var cornerRadius: CGFloat = 8

    func makeBody(configuration: Configuration) -> some View {
        Hover(label: configuration.label, isPressed: configuration.isPressed)
    }

    private struct Hover: View {
        let label: Configuration.Label
        let isPressed: Bool
        @State private var isHovered = false

        var body: some View {
            label
                .opacity(isPressed ? 0.6 : (isHovered ? 1 : 0.92))
                .brightness(isHovered ? 0.08 : 0)
                .onHover { isHovered = $0 }
                .animation(Motion.smoothOut(Motion.fast), value: isHovered)
        }
    }
}

/// A card that lifts its background on hover (show cards, list rows).
struct MacCardButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 14
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        Card(label: configuration.label, isPressed: configuration.isPressed, cornerRadius: cornerRadius, isSelected: isSelected)
    }

    private struct Card: View {
        let label: Configuration.Label
        let isPressed: Bool
        let cornerRadius: CGFloat
        let isSelected: Bool
        @State private var isHovered = false

        var body: some View {
            label
                .background {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(isSelected ? Theme.statsCardRaised : Theme.hairline(isPressed ? 0.08 : (isHovered ? 0.05 : 0)))
                }
                .onHover { isHovered = $0 }
        }
    }
}

enum MacFormat {
    /// "Dnes 13:00", "Zítra 9:00", "Út 15:00" for a start in Prague time.
    static func dayAndTime(_ date: Date, now: Date = Date()) -> String {
        let calendar = ScheduleStore.stationCalendar
        let day: String
        if calendar.isDate(date, inSameDayAs: now) {
            day = L10n.today
        } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now),
                  calendar.isDate(date, inSameDayAs: tomorrow) {
            day = L10n.tomorrow.prefix(1).uppercased() + L10n.tomorrow.dropFirst()
        } else {
            day = L10n.shortDayName(weekday: calendar.component(.weekday, from: date))
        }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "H:mm"
        return "\(day) \(formatter.string(from: date))"
    }

    /// "1 h 20 min" from minutes.
    static func minutes(_ total: Int) -> String {
        L10n.remaining(hours: total / 60, minutes: total % 60)
    }
}
