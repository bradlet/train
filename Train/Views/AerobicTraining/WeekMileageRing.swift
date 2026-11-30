//
//  WeekMileageRing.swift
//  Train
//
//  One labelled ring in the Cardio → Plan week header: how much of the
//  week's planned mileage is done, with the "3.0 / 10.0 mi" ratio beside it.
//  The header shows two — Training and All mileage.
//

import SwiftUI

/// A small progress ring plus its label and completed / planned ratio.
struct WeekMileageRing: View {
    /// Header naming what the ring counts ("Training", "All mileage").
    let label: String
    let completedMiles: Double
    let plannedMiles: Double
    let metric: Bool

    /// Ring diameter; small enough to keep the week header compact.
    private static let diameter: CGFloat = 34
    private static let lineWidth: CGFloat = 5

    var body: some View {
        HStack(spacing: 8) {
            ring
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(ratio)
                    .font(.caption.bold())
                    .foregroundStyle(ratioColor)
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(completedMiles.formattedDistance(metric: metric)) of \(plannedMiles.formattedDistance(metric: metric))")
    }

    /// Share of the plan done; `nil` when nothing is planned.
    private var fraction: Double? {
        WeekMileage.fraction(completed: completedMiles, planned: plannedMiles)
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.2), lineWidth: Self.lineWidth)
            if let fraction, fraction > 0 {
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(completion.color, style: arcStyle)
                    .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: Self.diameter, height: Self.diameter)
        .animation(.easeInOut(duration: 0.3), value: fraction)
    }

    /// Done (full green, solid) or partway (dulled green, dashed — the
    /// ring's version of the card's hatching).
    private var completion: CompletionStyle {
        fraction == 1 ? .complete : .partial
    }

    private var arcStyle: StrokeStyle {
        completion.showsHatch
            ? StrokeStyle(lineWidth: Self.lineWidth, lineCap: .butt, dash: [3, 2])
            : StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round)
    }

    /// "3.0 / 10.0 mi" in the athlete's units.
    private var ratio: String {
        let completed = completedMiles.toDisplayDistance(metric: metric)
        let planned = plannedMiles.toDisplayDistance(metric: metric)
        return "\(completed.formattedDistanceNumber) / \(planned.formattedDistanceNumber) \(metric ? "km" : "mi")"
    }

    /// Green once the week's plan is done; plain until then.
    private var ratioColor: Color {
        fraction == 1 ? .green : .primary
    }
}

#Preview {
    VStack(spacing: 16) {
        WeekMileageRing(label: "Training", completedMiles: 3, plannedMiles: 10, metric: false)
        WeekMileageRing(label: "All mileage", completedMiles: 12, plannedMiles: 12, metric: false)
        WeekMileageRing(label: "Training", completedMiles: 0, plannedMiles: 0, metric: true)
    }
    .padding()
}
