//
//  DistanceFormatting.swift
//  AICoachCore
//
//  Distance formatting and conversion utilities used by the prompt builder.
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
    func formattedDistance(metric: Bool) -> String {
        let value = metric ? self * milesToKm : self
        let unit = metric ? "km" : "mi"
        return "\(value.formattedDistanceNumber) \(unit)"
    }

    /// This value (already in display units) as a distance number with up to
    /// two decimals, so quarter miles survive: "5.25", "3.1", and "5.0" —
    /// at least one decimal is always shown. Rounds to the nearest hundredth
    /// and always uses a period separator.
    var formattedDistanceNumber: String {
        let hundredths = (self * 100).rounded()
        let rounded = hundredths / 100
        return hundredths.truncatingRemainder(dividingBy: 10) == 0
            ? String(format: "%.1f", rounded)
            : String(format: "%.2f", rounded)
    }

    /// Converts a stored miles value to the display unit.
    /// - Parameter metric: If true, converts to kilometers.
    /// - Returns: The distance in the target unit.
    func toDisplayDistance(metric: Bool) -> Double {
        metric ? self * milesToKm : self
    }
}
