//
//  PlanGoal.swift
//  TrainCore
//
//  What a plan is for, in the athlete's words: the library's first
//  question ("What are you training for?"). A preset names one or more
//  goals; `.race` belongs to race-anchored plans alone, so browsing any
//  other goal never shows race prep.
//

import Foundation

/// What a plan helps the athlete do. Stored in preset JSON as its raw
/// value; unknown values are dropped on decode (`LenientRawValue`).
public enum PlanGoal: String, Codable, CaseIterable, Identifiable, LenientRawValue {
    /// Prepare for a race on a date (race-anchored plans only).
    case race
    /// Build aerobic fitness and endurance.
    case endurance
    /// Get stronger.
    case strength
    /// Build muscle.
    case muscle
    /// Stay durable and resilient for a main sport.
    case durability
    /// The health benefits of training, for a full life.
    case health

    public var id: String { rawValue }

    /// The goals every plan but race prep can choose from.
    public static let nonRace: [PlanGoal] = allCases.filter { $0 != .race }

    /// A plan's goals made consistent with its anchor: `.race` first for a
    /// race plan, never for any other; duplicates dropped. `nil` stays
    /// `nil` for a plan that never chose goals, unless it is a race plan.
    /// - Parameters:
    ///   - goals: The goals as stored.
    ///   - isEventPlan: Whether the plan is race-anchored.
    public static func normalized(_ goals: [PlanGoal]?, isEventPlan: Bool) -> [PlanGoal]? {
        guard goals != nil || isEventPlan else { return nil }
        var seen = Set<PlanGoal>()
        let others = (goals ?? []).filter { $0 != .race && seen.insert($0).inserted }
        let result = isEventPlan ? [.race] + others : others
        return result.isEmpty ? nil : result
    }

    /// Display name for the goal picker, e.g. "Build muscle".
    public var displayName: String {
        switch self {
        case .race: "Race"
        case .endurance: "Endurance"
        case .strength: "Strength"
        case .muscle: "Muscle"
        case .durability: "Durability"
        case .health: "Health"
        }
    }

    /// Section heading in the library, e.g. "Build endurance".
    public var heading: String {
        switch self {
        case .race: "Race prep"
        case .endurance: "Build endurance"
        case .strength: "Get stronger"
        case .muscle: "Build muscle"
        case .durability: "Stay durable"
        case .health: "Train for health"
        }
    }

    /// SF Symbol name for the goal.
    public var systemImage: String {
        switch self {
        case .race: "flag.checkered"
        case .endurance: "heart"
        case .strength: "dumbbell"
        case .muscle: "figure.strengthtraining.traditional"
        case .durability: "shield"
        case .health: "leaf"
        }
    }
}
