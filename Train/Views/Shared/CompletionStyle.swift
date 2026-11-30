//
//  CompletionStyle.swift
//  Train
//
//  The one look for "how much of the plan is done". Train never pressures:
//  falling short is never red, orange or yellow. Done (or more) is green;
//  partway is a dulled green with hatching, so it reads as "on its way",
//  not "failed". Used by exercise cards, the week rings and the editor.
//

import SwiftUI

/// Done vs partway, and how each is drawn.
enum CompletionStyle: Hashable {
    /// The plan was met (or exceeded).
    case complete
    /// Some, but not all, of the plan was done.
    case partial

    /// Classifies completed against planned miles, using the same tolerance
    /// as `PlanPerformance` (within 0.005 mi of plan counts as done).
    /// - Parameters:
    ///   - completed: Completed miles.
    ///   - planned: Planned miles.
    init(completed: Double, planned: Double) {
        self = completed >= planned - PlanPerformance.defaultToleranceMiles ? .complete : .partial
    }

    /// Full green when done, dulled green when partway.
    var color: Color {
        switch self {
        case .complete: .green
        case .partial: .partialGreen
        }
    }

    /// Whether the fill gets diagonal hatching (partway only), so partial
    /// reads differently from done without relying on colour alone.
    var showsHatch: Bool { self == .partial }
}

extension Color {
    /// A desaturated sage green for work that's partway done — calm, never a
    /// warning. Slightly lighter in dark mode so it stays readable.
    static let partialGreen = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.52, green: 0.68, blue: 0.55, alpha: 1)
            : UIColor(red: 0.42, green: 0.60, blue: 0.46, alpha: 1)
    })
}

/// Parallel 45° lines filling a rect, for stroking as a hatch pattern.
/// Clip it to the shape it should fill.
struct HatchFill: Shape {
    /// Gap between neighbouring lines, in points.
    var spacing: CGFloat = 5

    /// Builds diagonal lines (bottom-left → top-right) covering `rect`.
    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard spacing > 0 else { return path }
        var x = rect.minX - rect.height
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            x += spacing
        }
        return path
    }
}
