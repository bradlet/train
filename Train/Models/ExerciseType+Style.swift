//
//  ExerciseType+Style.swift
//  Train
//
//  SwiftUI styling for `ExerciseType`. The enum itself lives in TrainCore,
//  which stays UI-free; its colours live here, beside the views that use them.
//

import SwiftUI

extension ExerciseType {

    /// Accent color for cards and calendar indicators.
    var color: Color {
        switch self {
        case .run, .longRun:
            return .blue
        case .tempoRun, .intervalRun:
            return .orange
        case .easyRun, .recoveryRun:
            return .green
        case .walk:
            return .mint
        case .bike:
            return .purple
        case .swim:
            return .cyan
        case .hike:
            return .brown
        case .elliptical:
            return .indigo
        case .race:
            return .red
        case .other:
            return .gray
        }
    }
}
