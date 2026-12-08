import SwiftUI

/// The last seven days as bars on a hairline baseline: listened days in a
/// violet gradient that fades towards the baseline, today in red, the value
/// over the best day and today. The full version (Statistiky) adds a quiet
/// line at the week's daily average; the compact one (Živě) leaves it out.
struct MacWeekChart: View {
    let bars: [ListeningStatsSummary.DayBar]
    /// nil: as tall as the parent allows.
    var height: CGFloat? = 170
    var compact = false

    private var barWidth: CGFloat { compact ? 22 : 28 }

    private var average: Double {
        guard !bars.isEmpty else { return 0 }
        return Double(bars.map(\.seconds).reduce(0, +)) / Double(bars.count)
    }

    private var maxSeconds: Double {
        max(Double(bars.map(\.seconds).max() ?? 0), average, 3600)
    }

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { proxy in
                let labelSpace: CGFloat = 20
                let plotHeight = max(0, proxy.size.height - labelSpace)
                ZStack(alignment: .bottomLeading) {
                    Rectangle()
                        .fill(Theme.hairline(0.1))
                        .frame(height: 1)
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(Array(bars.enumerated()), id: \.element.id) { index, bar in
                            column(bar, isToday: index == bars.count - 1, plotHeight: plotHeight)
                        }
                    }

                    if !compact, average >= 60 {
                        averageLine(
                            y: labelSpace + plotHeight * (1 - average / maxSeconds),
                            width: proxy.size.width
                        )
                    }
                }
            }
            .frame(height: height)
            .frame(maxHeight: height == nil ? .infinity : nil)

            HStack(spacing: 0) {
                ForEach(Array(bars.enumerated()), id: \.element.id) { index, bar in
                    let isToday = index == bars.count - 1
                    Text(isToday ? L10n.today : bar.label)
                        .font(Theme.Typography.Manrope.bold(size: compact ? 10 : 11, relativeTo: .caption))
                        .foregroundStyle(isToday ? Theme.textPrimary : Theme.lavender)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private func column(_ bar: ListeningStatsSummary.DayBar, isToday: Bool, plotHeight: CGFloat) -> some View {
        let filled = bar.seconds > 0
            ? max(barWidth, plotHeight * Double(bar.seconds) / maxSeconds)
            : 0
        // Compact sits under the day's own number, so only the best day says its value.
        let showsValue = (bar.isPeak || (isToday && !compact)) && bar.seconds >= 60
        return VStack(spacing: 6) {
            Spacer(minLength: 0)
            if showsValue {
                Text(StatsFormat.compactDuration(seconds: bar.seconds))
                    .font(Theme.Typography.Manrope.extraBold(size: 11, relativeTo: .caption).monospacedDigit())
                    .foregroundStyle(isToday ? Theme.textPrimary : Theme.lavender)
                    .lineLimit(1)
                    .fixedSize()
            }
            UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8, style: .continuous)
                .fill(fill(isToday: isToday))
                .frame(height: max(filled, 2))
                .opacity(filled > 0 ? 1 : 0.0)
                .shadow(color: isToday ? Theme.liveRed.opacity(0.35) : .clear, radius: 10, y: 0)
            .frame(width: barWidth)
        }
        .frame(maxWidth: .infinity)
        .help(StatsFormat.duration(seconds: bar.seconds))
    }

    private func fill(isToday: Bool) -> LinearGradient {
        let top = isToday ? Theme.liveRed : Theme.purpleAccent
        return LinearGradient(
            colors: [top.opacity(isToday ? 1 : 0.75), top.opacity(isToday ? 0.6 : 0.14)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func averageLine(y: CGFloat, width: CGFloat) -> some View {
        ZStack(alignment: .topTrailing) {
            Path { path in
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
            }
            .stroke(Theme.hairline(0.18), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))

            Text(L10n.macAverage(StatsFormat.compactDuration(seconds: Int(average))))
                .font(Theme.Typography.Manrope.semibold(size: 10, relativeTo: .caption2))
                .foregroundStyle(Theme.lavender)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Theme.background.opacity(0.9), in: Capsule())
                .offset(y: y - 9)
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
