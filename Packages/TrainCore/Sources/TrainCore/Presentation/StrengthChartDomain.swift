//
//  StrengthChartDomain.swift
//  TrainCore
//
//  Axis domains and labels for a lift's chart (Strength → Progress), so a
//  lift with one session — or a flat run of equal numbers — still draws a
//  visible, centred mark instead of collapsing onto a zero-width axis.
//  Pure and unit-tested; `LiftDetailView` applies it.
//

import Foundation

/// Domains and axis labels for one lift's chart.
public enum StrengthChartDomain {

    /// The shortest x span a lift chart shows, so a lone session sits on a
    /// readable fortnight rather than a degenerate axis.
    public static let minimumSpan: TimeInterval = 14 * 86_400

    /// The chart's date range: from the window's start (or the first
    /// session) to today, never shorter than `minimumSpan`, with a little
    /// room at each end so edge points aren't clipped.
    /// - Parameters:
    ///   - dates: The plotted dates, in any order.
    ///   - since: The selected window's start, or `nil` for all time.
    ///   - now: Today.
    public static func xDomain(dates: [Date], since: Date?, now: Date) -> ClosedRange<Date> {
        let latest = max(dates.max() ?? now, now)
        var earliest = since ?? dates.min() ?? latest
        if latest.timeIntervalSince(earliest) < minimumSpan {
            earliest = latest.addingTimeInterval(-minimumSpan)
        }
        let pad = latest.timeIntervalSince(earliest) * 0.04
        return earliest.addingTimeInterval(-pad)...latest.addingTimeInterval(pad)
    }

    /// The chart's value range in display units: the plotted values (and
    /// any target), padded by 15% of their spread — at least one stepper
    /// increment — and never below zero. Strength moves a few percent at a
    /// time, so the range hugs the data instead of starting at zero.
    /// - Parameters:
    ///   - values: Plotted values, display units.
    ///   - step: The metric's stepper increment in display units.
    public static func yDomain(values: [Double], step: Double) -> ClosedRange<Double> {
        guard let low = values.min(), let high = values.max() else { return 0...max(step, 1) }
        let pad = max((high - low) * 0.15, step)
        return max(low - pad, 0)...(high + pad)
    }

    /// The unit caption shown above the chart: "lb · Max", "reps · Avg",
    /// "min:sec", "yd".
    /// - Parameters:
    ///   - metric: The lift's metric.
    ///   - measurement: The plotted measurement when there is a single one.
    ///   - useMetricUnits: Whether the athlete uses metric units.
    public static func unitCaption(metric: LiftMetric, measurement: LiftMeasurement?, useMetricUnits: Bool) -> String {
        let unit = metric == .time ? "min:sec" : metric.unitLabel(metric: useMetricUnits)
        guard let measurement else { return unit }
        return "\(unit) · \(measurement.displayName)"
    }
}

extension LiftMetric {
    /// A y-axis label for a display-unit value: "135", "12.5", "1:30" for
    /// time; the unit lives in the chart's caption.
    /// - Parameter display: The value in display units.
    public func axisLabel(_ display: Double) -> String {
        switch self {
        case .time:
            return Self.formattedClock(seconds: Int(display.rounded()))
        case .reps:
            return String(Int(display.rounded()))
        case .weight, .distance:
            let rounded = (display * 10).rounded() / 10
            return rounded.truncatingRemainder(dividingBy: 1) == 0
                ? String(format: "%.0f", rounded)
                : String(format: "%.1f", rounded)
        }
    }
}
