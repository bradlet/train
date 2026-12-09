//
//  PlanMatcher.swift
//  TrainCore
//
//  Applies a `PlanQuery` to plans: which match, in what order, how they're
//  sectioned and how many each goal and race distance would show. Reads
//  only `PlanFacets`.
//
//  Two rules shape the library:
//  - Race prep shows only when asked for. Browsing every goal leaves race
//    plans out of the list (the library shows their distances as chips
//    with counts instead), and any other goal never includes them.
//  - Equipment never hides a plan. With the athlete's equipment set, plans
//    they can do come first and the rest carry what they're missing.
//

import Foundation

/// A plan that matched, with what the athlete is missing for it.
public struct PlanMatch: Identifiable {
    public let preset: PlanPreset
    public let facets: PlanFacets
    /// Requirements the query's equipment doesn't cover; empty when it
    /// does, or when the query doesn't filter by equipment.
    public let unmetEquipment: [EquipmentRequirement]

    public var id: String { preset.id }
}

/// A titled run of matches in the library list.
public struct PlanSection: Identifiable {
    /// Stable id, e.g. "goal.strength" or "event.marathon".
    public let id: String
    public let title: String
    public let matches: [PlanMatch]
}

/// Matches plans against queries. Facets are worked out once, when the
/// matcher is made.
public struct PlanMatcher {
    private let entries: [(preset: PlanPreset, facets: PlanFacets)]

    /// A matcher over plans, in the order given (library order for the
    /// bundled catalog).
    /// - Parameters:
    ///   - presets: The plans.
    ///   - library: Library entries by id, for equipment.
    ///   - groups: Movement groups by id, for group cards' equipment.
    public init(
        _ presets: [PlanPreset],
        library: [String: LibraryExercise] = MuscleBalance.bundledLibraryByID,
        groups: [String: MovementGroup] = PlanFacets.bundledGroupsByID
    ) {
        entries = presets.map { ($0, PlanFacets($0, library: library, groups: groups)) }
    }

    /// The plans a query shows, plans the athlete can equip first (when the
    /// query has equipment), otherwise in the order given.
    /// - Parameter query: The search.
    public func matches(_ query: PlanQuery) -> [PlanMatch] {
        let found = entries.compactMap { entry -> PlanMatch? in
            guard Self.matches(entry.facets, query) else { return nil }
            let unmet = query.ownedEquipment.map(entry.facets.unmetEquipment(owned:)) ?? []
            return PlanMatch(preset: entry.preset, facets: entry.facets, unmetEquipment: unmet)
        }
        guard query.ownedEquipment != nil else { return found }
        // Stable: sort by unmet count, keeping the given order within.
        return found.enumerated()
            .sorted { ($0.element.unmetEquipment.count, $0.offset) < ($1.element.unmetEquipment.count, $1.offset) }
            .map(\.element)
    }

    /// The query's matches in sections. Every goal: one section per goal,
    /// each plan under its first (primary) goal so none repeats. Race
    /// prep: one section per distance, shorter first. Any other goal: one
    /// section per discipline mix.
    /// - Parameter query: The search.
    public func sections(_ query: PlanQuery) -> [PlanSection] {
        let found = matches(query)
        switch query.goal {
        case nil:
            return PlanGoal.nonRace.compactMap { goal in
                let inGoal = found.filter { $0.preset.goals?.first == goal }
                return inGoal.isEmpty ? nil : PlanSection(id: "goal.\(goal.rawValue)", title: goal.heading, matches: inGoal)
            } + ungrouped(found)
        case .race:
            let events: [PlanEvent?] = PlanEvent.allCases.sorted() + [nil]
            return events.compactMap { event in
                let inEvent = found.filter { $0.facets.event == event }
                guard !inEvent.isEmpty else { return nil }
                return PlanSection(id: "event.\(event?.rawValue ?? "other")", title: event?.displayName ?? "Other races", matches: inEvent)
            }
        case .some:
            return PlanCategory.allCases.compactMap { category in
                let inCategory = found.filter { $0.facets.category == category }
                return inCategory.isEmpty ? nil : PlanSection(id: "category.\(category.rawValue)", title: category.displayName, matches: inCategory)
            }
        }
    }

    /// Plans with no goals at all (only reachable when browsing every
    /// goal), so they aren't lost from the list.
    private func ungrouped(_ found: [PlanMatch]) -> [PlanSection] {
        let rest = found.filter { ($0.preset.goals ?? []).isEmpty }
        return rest.isEmpty ? [] : [PlanSection(id: "goal.none", title: "More plans", matches: rest)]
    }

    /// How many plans each goal would show with the query's filters.
    /// - Parameter query: The search (its goal and distance are ignored).
    public func goalCounts(_ query: PlanQuery) -> [PlanGoal: Int] {
        Dictionary(uniqueKeysWithValues: PlanGoal.allCases.map { goal in
            (goal, matches(query.choosing(goal)).count)
        })
    }

    /// How many race plans each distance would show with the query's
    /// filters; distances with none are left out.
    /// - Parameter query: The search (its goal and distance are ignored).
    public func raceCounts(_ query: PlanQuery) -> [PlanEvent: Int] {
        let races = matches(query.choosing(event: nil))
        var counts: [PlanEvent: Int] = [:]
        for match in races { if let event = match.facets.event { counts[event, default: 0] += 1 } }
        return counts
    }

    /// Whether a plan's facets pass a query's filters (equipment aside).
    /// - Parameters:
    ///   - facets: The plan's facets.
    ///   - query: The search.
    public static func matches(_ facets: PlanFacets, _ query: PlanQuery) -> Bool {
        switch query.goal {
        case nil: if facets.isEventPlan { return false }
        case .race:
            if !facets.isEventPlan { return false }
            if let event = query.event, facets.event != event { return false }
        case .some(let goal):
            if facets.isEventPlan || !facets.goals.contains(goal) { return false }
        }
        return passesFilters(facets, query)
    }

    /// Whether one of the athlete's own plans (or backups) shows in My
    /// Plans: the same filters, except that race plans aren't collapsed,
    /// level is ignored (a backup has none to speak of), and a plan that
    /// never chose a goal shows only when browsing every goal.
    /// - Parameters:
    ///   - preset: The athlete's plan.
    ///   - query: The search.
    public static func matchesOwn(_ preset: PlanPreset, _ query: PlanQuery) -> Bool {
        let facets = PlanFacets(preset)
        if let goal = query.goal {
            if goal == .race {
                if !facets.isEventPlan { return false }
                if let event = query.event, facets.event != event { return false }
            } else if !facets.goals.contains(goal) {
                return false
            }
        }
        var ignoringLevel = query
        ignoringLevel.levels = []
        return passesFilters(facets, ignoringLevel)
    }

    /// The Filters-sheet facets: discipline, level, audience, days, length.
    private static func passesFilters(_ facets: PlanFacets, _ query: PlanQuery) -> Bool {
        if !query.categories.isEmpty && !query.categories.contains(facets.category) { return false }
        if !query.levels.isEmpty && !query.levels.contains(facets.level) { return false }
        if !query.audience.isEmpty && !facets.audience.contains(where: { tag in query.audience.contains(where: tag.satisfies) }) {
            return false
        }
        if let days = query.maxDaysPerWeek, facets.daysPerWeek > days { return false }
        switch query.length {
        case .ongoing?: if !facets.isSteady { return false }
        case .fixed?: if facets.isSteady { return false }
        case nil: break
        }
        return true
    }
}
