//
//  PhaseTimeline.swift
//  Train
//
//  A thin bar of a program's phases (base ▮▮ build ▮▮▮ peak ▮ taper ▮) with
//  the current week marked. Phase tints are calm hues — never the red,
//  orange or yellow of pressure.
//

import SwiftUI

extension PlanPhaseName {
    /// The phase's tint on timelines and charts.
    var tint: Color {
        switch self {
        case .base: return .blue
        case .build: return .indigo
        case .peak: return .purple
        case .taper: return .teal
        case .race: return .green
        case .steady: return .gray
        }
    }
}

struct PhaseTimeline: View {
    let segments: [PlanTimelineSegment]
    let lengthWeeks: Int
    /// The current plan week, if inside one.
    let currentWeek: Int?
    /// 0-based weeks that are planned light.
    var lightWeeks: Set<Int> = []

    var body: some View {
        GeometryReader { geometry in
            let weekWidth = geometry.size.width / CGFloat(max(1, lengthWeeks))
            HStack(spacing: 1) {
                ForEach(0..<max(1, lengthWeeks), id: \.self) { week in
                    let phase = segments.first { $0.weeks.contains(week) }?.phase ?? .steady
                    RoundedRectangle(cornerRadius: 2)
                        .fill(phase.tint.opacity(week == currentWeek ? 1 : (lightWeeks.contains(week) ? 0.25 : 0.5)))
                        .frame(width: max(1, weekWidth - 1), height: week == currentWeek ? 8 : 5)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let phases = segments.map { "\($0.phase.displayName) \($0.weeks.count) weeks" }.joined(separator: ", ")
        return currentWeek.map { "Week \($0 + 1) of \(lengthWeeks). \(phases)" } ?? phases
    }
}
