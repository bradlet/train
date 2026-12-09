//
//  PlanQuery.swift
//  TrainCore
//
//  What the athlete is looking for in the plan library, as one value: a
//  goal (and race distance) plus the Filters sheet's facets. Codable and
//  free of UI so a future onboarding profile can simply produce the
//  default query; matching (`PlanMatcher`) never changes for it.
//

import Foundation

/// Repeating or fixed-length plans.
public enum PlanLengthFilter: String, Codable, CaseIterable, Identifiable {
    /// Plans that repeat until stopped.
    case ongoing
    /// Plans with a set number of weeks.
    case fixed

    public var id: String { rawValue }

    /// Display name, e.g. "Ongoing".
    public var displayName: String { self == .ongoing ? "Ongoing" : "Fixed length" }
}

/// A plan-library search. Every empty or `nil` field means "any".
public struct PlanQuery: Codable, Hashable {
    /// What the plan is for; `nil` browses every goal (race prep collapses
    /// to its distances).
    public var goal: PlanGoal?
    /// A race distance; only meaningful with the race goal.
    public var event: PlanEvent?
    /// Discipline mixes to show.
    public var categories: Set<PlanCategory>
    /// Levels to show.
    public var levels: Set<PlanLevel>
    /// Audience tags looked for; a plan matches when one of its tags
    /// satisfies any of them (`PlanAudience.satisfies`).
    public var audience: Set<PlanAudience>
    /// The equipment the athlete has, or `nil` when not filtering by it.
    /// Equipment never hides a plan: it ranks and marks what's missing.
    public var ownedEquipment: Set<PlanEquipment>?
    /// The most training days a week the athlete can fit.
    public var maxDaysPerWeek: Int?
    /// Ongoing or fixed-length plans only.
    public var length: PlanLengthFilter?

    /// A query; every argument defaults to "any".
    public init(
        goal: PlanGoal? = nil,
        event: PlanEvent? = nil,
        categories: Set<PlanCategory> = [],
        levels: Set<PlanLevel> = [],
        audience: Set<PlanAudience> = [],
        ownedEquipment: Set<PlanEquipment>? = nil,
        maxDaysPerWeek: Int? = nil,
        length: PlanLengthFilter? = nil
    ) {
        self.goal = goal
        self.event = event
        self.categories = categories
        self.levels = levels
        self.audience = audience
        self.ownedEquipment = ownedEquipment
        self.maxDaysPerWeek = maxDaysPerWeek
        self.length = length
    }

    /// The range the days-per-week filter offers.
    public static let daysPerWeekRange = 1...7

    /// The query a Plan segment opens the library with: its own discipline
    /// plus hybrids (every plan for `nil`).
    /// - Parameter discipline: Cardio or strength, or `nil`.
    public static func opening(for discipline: PlanDiscipline?) -> PlanQuery {
        switch discipline {
        case .cardio: PlanQuery(categories: [.endurance, .hybrid])
        case .strength: PlanQuery(categories: [.strength, .hybrid])
        case nil: PlanQuery()
        }
    }

    /// Whether nothing narrows the library.
    public var isEmpty: Bool { self == PlanQuery() }

    /// How many Filters-sheet facets are set (the goal picker's goal and
    /// distance aren't counted), for the Filters button's badge.
    public var activeFilterCount: Int {
        [!categories.isEmpty, !levels.isEmpty, !audience.isEmpty, ownedEquipment != nil, maxDaysPerWeek != nil, length != nil]
            .filter { $0 }.count
    }

    /// This query with the Filters-sheet facets reset; goal and distance stay.
    public var withoutFilters: PlanQuery { PlanQuery(goal: goal, event: event) }

    /// This query with a goal picked: a distance only survives on race.
    /// - Parameter goal: The goal, or `nil` for every goal.
    public func choosing(_ goal: PlanGoal?) -> PlanQuery {
        var query = self
        query.goal = goal
        if goal != .race { query.event = nil }
        return query
    }

    /// This query narrowed to one race distance (which implies race prep);
    /// `nil` shows every distance.
    /// - Parameter event: The distance.
    public func choosing(event: PlanEvent?) -> PlanQuery {
        var query = self
        query.goal = .race
        query.event = event
        return query
    }

    /// Whether any tag of an audience group is being looked for.
    /// - Parameter group: The group.
    public func looksFor(_ group: AudienceGroup) -> Bool {
        audience.contains { $0.group == group }
    }

    /// This query with an audience group switched on (looking for the
    /// whole group) or off (dropping it and any of its focuses).
    /// - Parameter group: The group.
    public func togglingAudience(_ group: AudienceGroup) -> PlanQuery {
        var query = self
        if looksFor(group) {
            query.audience = audience.filter { $0.group != group }
        } else {
            query.audience.insert(PlanAudience(group))
        }
        return query
    }

    /// This query with a focus switched on or off. Picking a focus narrows
    /// its group (the bare group tag goes); dropping the last focus widens
    /// back to the whole group.
    /// - Parameter focus: The focus.
    public func togglingAudience(_ focus: AudienceFocus) -> PlanQuery {
        var query = self
        let tag = PlanAudience(focus)
        query.audience.remove(PlanAudience(focus.group))
        if query.audience.contains(tag) { query.audience.remove(tag) } else { query.audience.insert(tag) }
        if !query.looksFor(focus.group) { query.audience.insert(PlanAudience(focus.group)) }
        return query
    }

    /// Short labels for the facets set, for the summary line under the goal
    /// picker, e.g. ["Hybrid", "Foundational", "≤ 3 days"].
    public var filterSummary: [String] {
        var parts: [String] = []
        parts += PlanCategory.allCases.filter(categories.contains).map(\.displayName)
        parts += PlanLevel.allCases.filter(levels.contains).map(\.displayName)
        if let maxDaysPerWeek { parts.append("≤ \(maxDaysPerWeek) day\(maxDaysPerWeek == 1 ? "" : "s")") }
        if let length { parts.append(length.displayName) }
        if let owned = ownedEquipment {
            let items = owned.subtracting([.bodyweight]).sorted()
            parts.append(items.isEmpty ? "Bodyweight only" : items.map(\.displayName).joined(separator: ", "))
        }
        parts += audience.sorted { $0.rawValue < $1.rawValue }.map(\.displayName)
        return parts
    }
}
