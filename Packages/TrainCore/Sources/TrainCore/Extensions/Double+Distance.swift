//
//  Double+Distance.swift
//  TrainCore
//
//  Distance formatting and conversion utilities.
//  All distances are stored internally in miles.
//

import Foundation

/// Conversion factor from miles to kilometers.
private let milesToKm = 1.60934

extension Double {

    /// Formats this distance value for display with the appropriate unit label.
    /// - Parameter metric: If true, converts from miles to km before formatting.
    /// - Returns: A string like "5.0 mi", "5.25 mi" or "8.05 km" (see
    ///   `formattedDistanceNumber`).
    public func formattedDistance(metric: Bool) -> String {
        let value = metric ? self * milesToKm : self
        let unit = metric ? "km" : "mi"
        return "\(value.formattedDistanceNumber) \(unit)"
    }

    /// Formats a long-running total (the All Time stat) to one decimal, so a
    /// big number stays readable: 79.45 mi → "79.5 mi". Halves round up.
    /// - Parameter metric: If true, converts from miles to km before formatting.
    /// - Returns: A string like "79.5 mi" or "127.9 km".
    public func formattedDistanceTotal(metric: Bool) -> String {
        let value = metric ? self * milesToKm : self
        let unit = metric ? "km" : "mi"
        return String(format: "%.1f %@", (value * 10).rounded() / 10, unit)
    }

    /// This value (already in display units) as a distance number with up to
    /// two decimals, so quarter miles survive: "5.25", "3.1", and "5.0" —
    /// at least one decimal is always shown. Rounds to the nearest hundredth
    /// and always uses a period separator.
    public var formattedDistanceNumber: String {
        let hundredths = (self * 100).rounded()
        let rounded = hundredths / 100
        return hundredths.truncatingRemainder(dividingBy: 10) == 0
            ? String(format: "%.1f", rounded)
            : String(format: "%.2f", rounded)
    }

    /// Entry format for every distance text field: one or two decimals, so a
    /// quarter mile ("3.25") is shown as typed and a whole one as "3.0".
    public static let distanceEntryFormat = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(1...2))

    /// Converts a stored miles value to the display unit.
    /// - Parameter metric: If true, converts to kilometers.
    /// - Returns: The distance in the target unit.
    public func toDisplayDistance(metric: Bool) -> Double {
        metric ? self * milesToKm : self
    }

    /// Formats this value as a duration string from seconds.
    /// - Returns: A string like "45:00" or "1:30:00".
    public var formattedDuration: String {
        let totalSeconds = Int(self)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let seconds = totalSeconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }
}

extension Int {

    /// Formats this integer (seconds) as a duration string.
    /// - Returns: A string like "45:00" or "1:30:00".
    public var formattedDuration: String {
        Double(self).formattedDuration
    }

    /// Formats this value (seconds of duration) as an average pace given a
    /// distance in miles, in the user's preferred unit.
    /// - Parameters:
    ///   - distanceMiles: The distance the duration was covered over, in miles.
    ///   - metric: If `true`, returns pace as minutes per kilometer; otherwise minutes per mile.
    /// - Returns: A string like `"7:32 /mi"` or `"4:41 /km"`. Returns `"--"`
    ///   when `distanceMiles` is zero or negative (e.g. strength workouts) or
    ///   when the computation would be non-finite.
    public func formattedPace(distanceMiles: Double, metric: Bool) -> String {
        guard distanceMiles > 0 else { return "--" }
        let distance = metric ? distanceMiles * milesToKm : distanceMiles
        guard distance > 0 else { return "--" }
        let secondsPerUnit = Double(self) / distance
        guard secondsPerUnit.isFinite else { return "--" }
        let totalSeconds = Int(secondsPerUnit)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%d:%02d /%@", minutes, seconds, metric ? "km" : "mi")
    }
}
