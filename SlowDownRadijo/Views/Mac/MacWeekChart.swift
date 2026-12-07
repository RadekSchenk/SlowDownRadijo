import SwiftUI

/// The last seven days as bars (Figma "Mac/Graf týdne", 12637:542): plain
/// muted bars with rounded tops, today in red, a value only over the best
/// day and today, a dashed line at the week's daily average.
struct MacWeekChart: View {
    let bars: [ListeningStatsSummary.DayBar]
    var height: CGFloat = 170

    private var average: Double {
        guard !bars.isEmpty else { return 0 }
        return Double(bars.map(\.seconds).reduce(0, +)) / Double(bars.count)
    }

    private var maxSeconds: Double {
        // Headroom over the tallest bar for its value label.
        max(Double(bars.map(\.seconds).max() ?? 0), average, 3600) * 1.18
    }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { proxy in
                let plotHeight = proxy.size.height
                ZStack(alignment: .bottomLeading) {
                    HStack(alignment: .bottom, spacing: 14) {
                        ForEach(Array(bars.enumerated()), id: \.element.id) { index, bar in
                            column(bar, isToday: index == bars.count - 1, plotHeight: plotHeight)
                        }
                    }

                    if average >= 60 {
                        averageLine(y: plotHeight * (1 - average / maxSeconds), width: proxy.size.width)
                    }
                }
            }
            .frame(height: height)

            HStack(spacing: 14) {
                ForEach(Array(bars.enumerated()), id: \.element.id) { index, bar in
                    let isToday = index == bars.count - 1
                    Text(isToday ? L10n.today : bar.label)
                        .font(Theme.Typography.Manrope.bold(size: 11, relativeTo: .caption))
                        .foregroundStyle(isToday ? Theme.textPrimary : Theme.lavender)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func column(_ bar: ListeningStatsSummary.DayBar, isToday: Bool, plotHeight: CGFloat) -> some View {
        let barHeight = bar.seconds > 0 ? max(6, plotHeight * Double(bar.seconds) / maxSeconds) : 3
        return VStack(spacing: 6) {
            Spacer(minLength: 0)
            if (bar.isPeak || isToday), bar.seconds >= 60 {
                Text(StatsFormat.compactDuration(seconds: bar.seconds))
                    .font(Theme.Typography.Manrope.extraBold(size: 11, relativeTo: .caption).monospacedDigit())
                    .foregroundStyle(isToday ? Theme.textPrimary : Theme.mutedText)
                    .lineLimit(1)
                    .fixedSize()
            }
            UnevenRoundedRectangle(topLeadingRadius: 6, topTrailingRadius: 6, style: .continuous)
                .fill(isToday ? Theme.liveRed : (bar.seconds > 0 ? Theme.statsBarMuted : Theme.hairline(0.08)))
                .frame(height: barHeight)
        }
        .frame(maxWidth: .infinity)
    }

    private func averageLine(y: CGFloat, width: CGFloat) -> some View {
        ZStack(alignment: .topTrailing) {
            Path { path in
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
            }
            .stroke(Theme.hairline(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))

            Text(L10n.macAverage(StatsFormat.compactDuration(seconds: Int(average))))
                .font(Theme.Typography.Manrope.semibold(size: 10, relativeTo: .caption2))
                .foregroundStyle(Theme.lavender)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Theme.background.opacity(0.85), in: Capsule())
                .offset(y: y - 20)
        }
        .frame(width: width, alignment: .topTrailing)
        .allowsHitTesting(false)
    }

    private var accessibilityText: String {
        bars.enumerated().map { index, bar in
            let label = index == bars.count - 1 ? L10n.today : bar.label
            return "\(label) \(StatsFormat.duration(seconds: bar.seconds))"
        }
        .joined(separator: ", ")
    }
}
