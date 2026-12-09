//
//  PlanFacets.swift
//  TrainCore
//
//  Everything plan discovery filters, ranks or badges on, worked out once
//  per plan: goals, audience, discipline mix, level, race, length, weekly
//  shape and the equipment it needs. `PlanMatcher` reads only facets, so a
//  new facet is added here and in `PlanQuery`, and nowhere else.
//

import Foundation

/// A plan's discovery facets.
public struct PlanFacets: Equatable {
    public let goals: Set<PlanGoal>
    public let audience: [PlanAudience]
    public let category: PlanCategory
    public let level: PlanLevel
    public let event: PlanEvent?
    public let isEventPlan: Bool
    public let isSteady: Bool
    public let lengthWeeks: Int
    /// Distinct training days in the plan's busiest week (cardio and lift
    /// days can share a day).
    public let daysPerWeek: Int
    /// What the plan needs, sorted; empty when bodyweight is enough.
    public let equipment: [EquipmentRequirement]

    /// The facets of a plan.
    /// - Parameters:
    ///   - preset: The plan.
    ///   - library: Library entries by id, for each lift's equipment.
    ///   - groups: Movement groups by id, for each group card's members.
    public init(
        _ preset: PlanPreset,
        library: [String: LibraryExercise] = MuscleBalance.bundledLibraryByID,
        groups: [String: MovementGroup] = PlanFacets.bundledGroupsByID
    ) {
        goals = Set(preset.goals ?? [])
        audience = preset.audience ?? []
        category = preset.category
        level = preset.level
        event = preset.event
        isEventPlan = preset.isEventPlan
        isSteady = preset.isSteady
        lengthWeeks = preset.lengthWeeks
        daysPerWeek = Self.daysPerWeek(preset)
        equipment = Self.equipment(preset, library: library, groups: groups)
    }

    /// The bundled movement groups by id.
    public static let bundledGroupsByID: [String: MovementGroup] = Dictionary(
        MovementGroupCatalog.bundled.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }
    )

    /// The requirements `owned` (plus bodyweight) doesn't cover.
    /// - Parameter owned: What the athlete has.
    public func unmetEquipment(owned: Set<PlanEquipment>) -> [EquipmentRequirement] {
        equipment.filter { !$0.isCovered(by: owned) }
    }

    /// The most distinct days any one week trains: its cardio days plus
    /// lift days. A steady plan's weeks cycle; a fixed plan's are each
    /// counted.
    static func daysPerWeek(_ preset: PlanPreset) -> Int {
        let liftDays = Set((preset.strength?.base ?? []).map(\.day))
        let weeks = preset.cardio?.weeks ?? []
        guard !weeks.isEmpty else { return liftDays.count }
        return weeks.map { liftDays.union($0.sessions.map(\.day)).count }.max() ?? liftDays.count
    }

    /// Every requirement a plan's lifts, groups, cardio and extras imply,
    /// deduplicated and sorted. A requirement bodyweight covers is dropped,
    /// so is one another requirement already implies (a superset of it),
    /// and so is a lift or member the library doesn't know (an athlete's
    /// custom lift says nothing about its gear).
    static func equipment(_ preset: PlanPreset, library: [String: LibraryExercise], groups: [String: MovementGroup]) -> [EquipmentRequirement] {
        func item(_ libraryID: String) -> PlanEquipment? {
            library[libraryID].flatMap { PlanEquipment(libraryEquipment: $0.equipment) }
        }
        var requirements = Set<EquipmentRequirement>()
        for strength in preset.strength?.base ?? [] {
            var options = Set<PlanEquipment>()
            if let lift = strength.lift, let gear = item(lift) {
                options = [gear]
            } else if let id = strength.group, let group = groups[id] {
                options = Set(group.members.compactMap { item($0.libraryID) })
            }
            if !options.isEmpty { requirements.insert(EquipmentRequirement(options)) }
        }
        for week in preset.cardio?.weeks ?? [] {
            for session in week.sessions {
                if let type = ExerciseType(rawValue: session.type), let gear = PlanEquipment(cardioType: type) {
                    requirements.insert(EquipmentRequirement([gear]))
                }
            }
        }
        for gear in preset.extraEquipment ?? [] {
            requirements.insert(EquipmentRequirement([gear]))
        }
        let needed = requirements.filter { !$0.options.contains(.bodyweight) }
        // "Dumbbells or machines" is implied when dumbbells are needed anyway.
        return needed.filter { requirement in
            !needed.contains { $0 != requirement && $0.options.isSubset(of: requirement.options) }
        }.sorted()
    }
}
