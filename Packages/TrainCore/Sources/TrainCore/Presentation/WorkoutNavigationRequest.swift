//
//  WorkoutNavigationRequest.swift
//  TrainCore
//
//  A request to show one workout in the Cardio → Progress list.
//

import Foundation

/// A request to focus a specific recorded exercise inside the list. A fresh
/// `id` is generated per tap so repeat taps of the same day still fire
/// `.onChange`. `workoutID` carries the `Exercise.id` of the target.
public struct WorkoutNavigationRequest: Equatable, Identifiable {
    public let id: UUID
    public let workoutID: UUID

    public init(workoutID: UUID) {
        self.id = UUID()
        self.workoutID = workoutID
    }
}
