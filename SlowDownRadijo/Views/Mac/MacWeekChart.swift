import SwiftUI

/// The last seven days as solid bars on a quiet hour grid.
///
/// Read like a training log's week: the scale is in whole hours on the
/// right ("2 h", "4 h"), the week's daily average is a dashed line, today
/// is red. Values sit over the best day and today; hovering a day shows
/// its own value and dims the rest. A day without listening keeps a small
/// stub on the baseline, so it reads as zero, not as missing.
struct MacWeekChart: View {
    let bars: [ListeningStatsSummary.DayBar]
    /// nil: as tall as the parent allows.
    var height: CGFloat? = 170
    var compact = false

    @State private var hovered: String?

    /// Room on the right for the hour labels.
    private let gutter: CGFloat = 64
    /// Room over the tallest bar for its value.
    private let headroom: CGFloat = 22

    private var average: Double {
        guard !bars.isEmpty else { return 0 }
        return Double(bars.map(\.seconds).reduce(0, +)) / Double(bars.count)
    }

    /// Grid step in seconds: about three or four lines, on whole hours
    /// once there's more than an hour or two.
    private var step: Double {
        let top = max(Double(bars.map(\.seconds).max() ?? 0), average)
        switch top {
        case ..<(2 * 3600): return 1800
        case ..<(4 * 3600): return 3600
        case ..<(8 * 3600): return 2 * 3600
        case ..<(16 * 3600): return 4 * 3600
        default: return 6 * 3600
        }
    }

    private var scaleMax: Double {
        let top = max(Double(bars.map(\.seconds).max() ?? 0), average, step)
        return (top / step).rounded(.up) * step
    }

    var body: some View {
        VStack(spacing: 10) {
            GeometryReader { proxy in
                let plotWidth = max(0, proxy.size.width - gutter)
                let plotHeight = max(0, proxy.size.height - headroom)
                let slot = bars.isEmpty ? 0 : plotWidth / CGFloat(bars.count)
                let barWidth = min(compact ? 40 : 46, max(12, slot * 0.56))

                ZStack(alignment: .topLeading) {
                    grid(plotWidth: plotWidth, plotHeight: plotHeight)

                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(Array(bars.enumerated()), id: \.element.id) { index, bar in
                            column(bar, isToday: index == bars.count - 1, barWidth: barWidth, plotHeight: plotHeight)
                                .frame(width: slot)
                        }
                    }
                    .frame(width: plotWidth, height: proxy.size.height, alignment: .bottom)

                    if average >= 60 {
                        averageLine(plotWidth: plotWidth, plotHeight: plotHeight)
                    }
                }
            }
            .frame(height: height)
            .frame(maxHeight: height == nil ? .infinity : nil)

            HStack(spacing: 0) {
                ForEach(Array(bars.enumerated()), id: \.element.id) { index, bar in
                    let isToday = index == bars.count - 1
                    let isLit = hovered == nil ? isToday : hovered == bar.id
                    Text(isToday ? L10n.today : bar.label)
                        .font(Theme.Typography.Manrope.bold(size: 11, relativeTo: .caption))
                        .foregroundStyle(isLit ? Theme.textPrimary : Theme.lavender)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(maxWidth: .infinity)
                }
                Color.clear.frame(width: gutter, height: 1)
            }
        }
        .animation(.easeOut(duration: 0.15), value: hovered)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    // MARK: Grid

    private func y(_ seconds: Double, plotHeight: CGFloat) -> CGFloat {
        headroom + plotHeight * (1 - seconds / scaleMax)
    }

    /// Hairlines at each step, the baseline a little stronger, the hours
    /// in the gutter.
    private func grid(plotWidth: CGFloat, plotHeight: CGFloat) -> some View {
        let ticks = Array(stride(from: 0, through: scaleMax, by: step))
        return ZStack(alignment: .topLeading) {
            ForEach(ticks, id: \.self) { tick in
                let lineY = y(tick, plotHeight: plotHeight)
                Rectangle()
                    .fill(Theme.hairline(tick == 0 ? 0.16 : 0.06))
                    .frame(width: plotWidth, height: 1)
                    .offset(y: lineY)
                // The average's label takes the gutter where they'd meet.
                let nearAverage = average >= 60 && abs(lineY - y(average, plotHeight: plotHeight)) < 14
                if tick > 0, !nearAverage {
                    Text(Self.tickLabel(seconds: Int(tick)))
                        .font(Theme.Typography.Manrope.semibold(size: 10, relativeTo: .caption2).monospacedDigit())
                        .foregroundStyle(Theme.lavender.opacity(0.7))
                        .fixedSize()
                        .frame(width: gutter - 8, alignment: .trailing)
                        .offset(x: plotWidth + 8, y: lineY - 7)
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// "30 m", "1 h", "2 h".
    private static func tickLabel(seconds: Int) -> String {
        seconds % 3600 == 0 ? "\(seconds / 3600) h" : "\(seconds / 60) m"
    }

    // MARK: Bars

    private func column(_ bar: ListeningStatsSummary.DayBar, isToday: Bool, barWidth: CGFloat, plotHeight: CGFloat) -> some View {
        let listened = bar.seconds >= 60
        let filled = listened ? max(6, plotHeight * Double(bar.seconds) / scaleMax) : 3
        let isHovered = hovered == bar.id
        let dimmed = hovered != nil && !isHovered
        // The last bar's value would run into the average's label in the
        // gutter when they're at the same height: then only on hover.
        let valueY = headroom + plotHeight - filled - 14
        let clashesWithAverage = isToday && average >= 60
            && abs(valueY - y(average, plotHeight: plotHeight)) < 16
        let showsValue = listened && (hovered == nil ? ((bar.isPeak || isToday) && !clashesWithAverage) : isHovered)
        let color = isToday ? Theme.liveRed : Theme.purpleAccent

        return VStack(spacing: 6) {
            Spacer(minLength: 0)
            Text(StatsFormat.duration(seconds: bar.seconds))
                .font(Theme.Typography.Manrope.extraBold(size: 11, relativeTo: .caption).monospacedDigit())
                .foregroundStyle(isToday || isHovered ? Theme.textPrimary : Theme.lavender)
                .lineLimit(1)
                .fixedSize()
                .opacity(showsValue ? 1 : 0)
            UnevenRoundedRectangle(topLeadingRadius: 6, topTrailingRadius: 6, style: .continuous)
                .fill(listened ? AnyShapeStyle(color.opacity(isToday ? 1 : 0.85)) : AnyShapeStyle(Theme.hairline(0.14)))
                .frame(width: barWidth, height: filled)
                .brightness(isHovered ? 0.08 : 0)
        }
        .opacity(dimmed ? 0.4 : 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .contentShape(Rectangle())
        .onHover { inside in
            if inside {
                hovered = bar.id
            } else if hovered == bar.id {
                hovered = nil
            }
        }
    }

    // MARK: Average

    private func averageLine(plotWidth: CGFloat, plotHeight: CGFloat) -> some View {
        let lineY = y(average, plotHeight: plotHeight)
        return ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: CGPoint(x: 0, y: lineY))
                path.addLine(to: CGPoint(x: plotWidth, y: lineY))
            }
            .stroke(Theme.textPrimary.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

            // In the gutter, where the hours are: "⌀ 3 h 24 m", clear of the bars.
            Text("⌀ \(StatsFormat.duration(seconds: Int(average)))")
                .font(Theme.Typography.Manrope.extraBold(size: 10, relativeTo: .caption2).monospacedDigit())
                .foregroundStyle(Theme.textPrimary.opacity(0.85))
                .fixedSize()
                .frame(width: gutter - 6, alignment: .trailing)
                .offset(x: plotWidth + 6, y: lineY - 7)
                .help(L10n.macAverage(StatsFormat.duration(seconds: Int(average))))
        }
        .frame(width: plotWidth + gutter, alignment: .topLeading)
        .opacity(hovered == nil ? 1 : 0.35)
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
