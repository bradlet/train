//
//  MuscleGroup+Style.swift
//  Train
//
//  SwiftUI styling for `MuscleGroup`. The enum itself lives in TrainCore,
//  which stays UI-free; its colours live here, beside the views that use them.
//

import SwiftUI

extension MuscleGroup {

    /// Accent color for cards and library grouping.
    var color: Color {
        switch self {
        case .chest, .back: return .red
        case .shoulders, .biceps, .triceps, .forearms: return .orange
        case .core: return .yellow
        case .quads, .hamstrings, .glutes, .calves: return .purple
        case .fullBody: return .teal
        case .other: return .gray
        }
    }
}
