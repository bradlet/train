//
//  CustomPlanDraft.swift
//  TrainCore
//
//  The custom-plan editor's state: name, repeating or fixed, the phases a
//  fixed plan's weeks fall into (their sum is its length), light weeks,
//  each week's cardio sessions and the strength week. Progression rules
//  and phase strength rules aren't authored here — a duplicated preset
//  keeps its own. `makePreset()` is what `CustomPlanStore.save` writes.
//  Pure and unit-tested.
//

import Foundation

/// Editable state for one of the athlete's own plans.
public struct CustomPlanDraft: Equatable {
    /// Longest plan the editor offers, in weeks.
    public static let maxWeeks = 52
    /// The phase kinds a fixed plan can use (steady is a repeating plan's).
    public static let phaseKinds: [PlanPhaseName] = [.base, .build, .peak, .taper, .race]
    /// A fixed plan's length when it stops repeating, at least.
    public static let startingFixedWeeks = 4

    public var name: String
    /// Whether the plan repeats until stopped.
    public private(set) var isRepeating: Bool
    /// The phases, contiguous from week 1. A fixed plan's length is their
    /// sum; a repeating plan has one.
    public private(set) var phases: [PlanPhase]
    /// 1-based planned light weeks (fixed plans only).
    public private(set) var lightWeeks: Set<Int>
    /// Cardio sessions per week (index 0 is week 1). A repeating plan
    /// cycles through these weeks.
    public private(set) var cardioWeeks: [[PresetCardioSession]]
    /// The strength week.
    public private(set) var strengthItems: [PresetStrengthItem]
    /// What the plan is for, apart from race prep (which follows the race
    /// anchor), in the order chosen; the first is its library section.
    public private(set) var goals: [PlanGoal]
    /// The plan being edited, for everything the editor doesn't touch.
    private let source: PlanPreset

    /// A draft of an existing plan.
    /// - Parameter preset: The plan to edit.
    public init(preset: PlanPreset) {
        source = preset
        name = preset.name
        goals = (preset.goals ?? []).filter { $0 != .race }
        isRepeating = preset.isSteady
        let weekCount = preset.isSteady ? max(1, preset.cardio?.weeks.count ?? 1) : preset.lengthWeeks
        cardioWeeks = (0..<weekCount).map { index in
            preset.cardio?.weeks.first { $0.week == index + 1 }?.sessions ?? []
        }
        strengthItems = preset.strength?.base ?? []
        if preset.isSteady {
            phases = preset.phases.count == 1 ? preset.phases : [PlanPhase(name: .steady, weeks: [1, 1])]
            lightWeeks = []
        } else {
            let valid = PresetValidator.phasesCover(preset.phases, lengthWeeks: preset.lengthWeeks)
            phases = valid ? preset.phases : [PlanPhase(name: .base, weeks: [1, max(1, preset.lengthWeeks)])]
            lightWeeks = Set((preset.lightWeeks ?? []).filter { (1...max(1, preset.lengthWeeks)).contains($0) })
        }
    }

    /// A blank plan: one repeating week, nothing in it yet.
    /// - Parameter name: Its name.
    public static func blank(name: String = "My plan") -> CustomPlanDraft {
        CustomPlanDraft(preset: PlanPreset(
            schemaVersion: PlanPreset.currentSchemaVersion,
            id: PlanPreset.customIDPrefix + UUID().uuidString,
            version: 1, name: name, persona: "", disciplines: [], level: .foundational,
            prerequisites: [], tagline: "", summary: "", goodFit: [], notFor: [],
            anchor: .start, lengthWeeks: 0, unit: "mi",
            phases: [PlanPhase(name: .steady, weeks: [1, 1])]
        ))
    }

    /// Weeks, or 0 for a plan that repeats.
    public var lengthWeeks: Int { isRepeating ? 0 : cardioWeeks.count }

    /// Weeks shown in the cardio editor.
    public var weekCount: Int { cardioWeeks.count }

    // MARK: Goals

    /// Adds or removes a goal. Race prep isn't chosen here: it follows the
    /// plan's race anchor.
    /// - Parameter goal: The goal.
    public mutating func toggleGoal(_ goal: PlanGoal) {
        guard goal != .race else { return }
        if let index = goals.firstIndex(of: goal) { goals.remove(at: index) } else { goals.append(goal) }
    }

    // MARK: Length

    /// Switches between a repeating plan and a fixed one. Repeating keeps
    /// the cardio cycle but drops phases, light weeks and every lift's
    /// phase changes; fixed starts as one Base phase of at least
    /// `startingFixedWeeks` weeks.
    public mutating func setRepeating(_ repeating: Bool) {
        guard repeating != isRepeating else { return }
        isRepeating = repeating
        lightWeeks = []
        if repeating {
            phases = [PlanPhase(name: .steady, weeks: [1, 1])]
            strengthItems = strengthItems.map { item in
                var item = item
                item.phases = nil
                item.phaseChanges = nil
                return item
            }
        } else {
            let weeks = min(max(Self.startingFixedWeeks, cardioWeeks.count), Self.maxWeeks)
            cardioWeeks += Array(repeating: [], count: weeks - cardioWeeks.count)
            phases = [PlanPhase(name: .base, weeks: [1, weeks])]
        }
    }

    /// Adds a week to a repeating plan's cycle (no effect on a fixed plan,
    /// whose weeks follow its phases).
    public mutating func addCycleWeek() {
        guard isRepeating, cardioWeeks.count < Self.maxWeeks else { return }
        cardioWeeks.append([])
    }

    /// Drops the last week of a repeating plan's cycle, keeping at least one.
    public mutating func removeCycleWeek() {
        guard isRepeating, cardioWeeks.count > 1 else { return }
        cardioWeeks.removeLast()
    }

    // MARK: Phases

    /// How many weeks a phase spans.
    public func weeks(ofPhase index: Int) -> Int {
        guard phases.indices.contains(index) else { return 0 }
        return phases[index].to - phases[index].from + 1
    }

    /// The phase index of a 0-based week, if any.
    public func phaseIndex(forWeek week: Int) -> Int? {
        isRepeating ? 0 : phases.firstIndex { $0.contains(week: week) }
    }

    /// Appends a phase of up to two weeks. Lifts scoped to the last phase
    /// carry on into it, as a new phase continues the one before.
    public mutating func addPhase(_ kind: PlanPhaseName) {
        guard !isRepeating, lengthWeeks < Self.maxWeeks else { return }
        let weeks = min(2, Self.maxWeeks - lengthWeeks)
        let last = phases.count - 1
        splice(atWeek: lengthWeeks, removing: 0, inserting: weeks)
        phases.append(PlanPhase(name: kind, weeks: [0, 0]))
        rebuildPhases(counts: phases.indices.map { $0 == phases.count - 1 ? weeks : self.weeks(ofPhase: $0) })
        let added = phases.count - 1
        strengthItems = strengthItems.map { item in
            var item = item
            if let scoped = item.phases, scoped.contains(last) { item.phases = scoped + [added] }
            return item
        }
    }

    /// Removes a phase (never the only one) with its weeks' sessions and
    /// light weeks. Lifts that ran only in it go with it; other lifts'
    /// phase changes are re-indexed.
    public mutating func removePhase(at index: Int) {
        guard !isRepeating, phases.count > 1, phases.indices.contains(index) else { return }
        let counts = phases.indices.filter { $0 != index }.map { weeks(ofPhase: $0) }
        splice(atWeek: phases[index].from - 1, removing: weeks(ofPhase: index), inserting: 0)
        phases.remove(at: index)
        rebuildPhases(counts: counts)
        let shift: (Int) -> Int? = { $0 == index ? nil : ($0 > index ? $0 - 1 : $0) }
        strengthItems = strengthItems.compactMap { item in
            var item = item
            if let scoped = item.phases {
                let kept = scoped.compactMap(shift)
                if kept.isEmpty { return nil }
                item.phases = kept.count == phases.count ? nil : kept
            }
            let changes = (item.phaseChanges ?? []).compactMap { change -> PresetPhaseChange? in
                shift(change.phase).map { PresetPhaseChange(phase: $0, sets: change.sets, reps: change.reps) }
            }
            item.phaseChanges = changes.isEmpty ? nil : changes
            return item
        }
    }

    /// Changes a phase's kind.
    public mutating func setPhaseKind(_ kind: PlanPhaseName, at index: Int) {
        guard !isRepeating, phases.indices.contains(index) else { return }
        phases[index].name = kind
    }

    /// Sets a phase's length (at least one week, the plan at most
    /// `maxWeeks`). Weeks are added or removed at the phase's end, so
    /// later phases keep their sessions and light weeks.
    public mutating func setWeeks(_ weeks: Int, ofPhase index: Int) {
        guard !isRepeating, phases.indices.contains(index) else { return }
        let current = self.weeks(ofPhase: index)
        let target = min(max(1, weeks), Self.maxWeeks - (lengthWeeks - current))
        guard target != current else { return }
        let end = phases[index].to
        if target > current {
            splice(atWeek: end, removing: 0, inserting: target - current)
        } else {
            splice(atWeek: end - (current - target), removing: current - target, inserting: 0)
        }
        rebuildPhases(counts: phases.indices.map { $0 == index ? target : self.weeks(ofPhase: $0) })
    }

    /// Marks or unmarks a 1-based week as a planned light week (one fewer
    /// set on every lift, research §2.5).
    public mutating func toggleLightWeek(_ week: Int) {
        guard !isRepeating, (1...max(1, lengthWeeks)).contains(week) else { return }
        if lightWeeks.contains(week) { lightWeeks.remove(week) } else { lightWeeks.insert(week) }
    }

    /// Lays phases out contiguously from week 1 with these lengths.
    private mutating func rebuildPhases(counts: [Int]) {
        var next = 1
        for index in phases.indices {
            let count = counts.indices.contains(index) ? counts[index] : 1
            phases[index].weeks = [next, next + count - 1]
            next += count
        }
    }

    /// Removes and inserts empty weeks at a 0-based week, keeping later
    /// weeks' sessions and light weeks with them.
    private mutating func splice(atWeek start: Int, removing: Int, inserting: Int) {
        let start = min(max(0, start), cardioWeeks.count)
        let removing = min(removing, cardioWeeks.count - start)
        cardioWeeks.replaceSubrange(start..<(start + removing), with: Array(repeating: [], count: inserting))
        lightWeeks = Set(lightWeeks.compactMap { week in
            let index = week - 1
            if index < start { return week }
            if index < start + removing { return nil }
            return week - removing + inserting
        })
    }

    // MARK: Cardio

    /// Adds a session to a week (0-based), kept in day order.
    public mutating func addSession(_ session: PresetCardioSession, week: Int) {
        guard cardioWeeks.indices.contains(week) else { return }
        cardioWeeks[week].append(session)
        cardioWeeks[week].sort { $0.day < $1.day }
    }

    /// Replaces a week's session at an index.
    public mutating func updateSession(_ session: PresetCardioSession, week: Int, at index: Int) {
        guard cardioWeeks.indices.contains(week), cardioWeeks[week].indices.contains(index) else { return }
        cardioWeeks[week][index] = session
        cardioWeeks[week].sort { $0.day < $1.day }
    }

    /// Removes a week's session at an index.
    public mutating func removeSession(week: Int, at index: Int) {
        guard cardioWeeks.indices.contains(week), cardioWeeks[week].indices.contains(index) else { return }
        cardioWeeks[week].remove(at: index)
    }

    /// Copies one week's sessions over another (handy for building weeks
    /// that repeat with small changes).
    public mutating func copyWeek(_ from: Int, to: Int) {
        guard cardioWeeks.indices.contains(from), cardioWeeks.indices.contains(to), from != to else { return }
        cardioWeeks[to] = cardioWeeks[from]
    }

    // MARK: Strength

    /// Adds a strength item with a fresh id, optionally running only in one
    /// phase of a fixed plan.
    /// - Returns: The new item's id.
    @discardableResult
    public mutating func addItem(_ item: PresetStrengthItem, onlyInPhase phase: Int? = nil) -> String {
        var added = item
        let used = Set(strengthItems.map(\.id))
        var index = strengthItems.count + 1
        while used.contains("item-\(index)") { index += 1 }
        added.id = "item-\(index)"
        added.phases = nil
        added.phaseChanges = nil
        if let phase, !isRepeating, phases.count > 1, phases.indices.contains(phase) { added.phases = [phase] }
        strengthItems.append(added)
        return added.id
    }

    // MARK: Strength by phase

    /// Whether a lift runs in a phase, or in every phase. Switching it off
    /// drops its change there; a lift always keeps at least one phase.
    public mutating func setRuns(_ runs: Bool, itemID: String, inPhase phase: Int) {
        guard !isRepeating, phases.indices.contains(phase),
              let index = strengthItems.firstIndex(where: { $0.id == itemID }) else { return }
        var item = strengthItems[index]
        var scoped = Set(item.phases ?? Array(phases.indices))
        if runs { scoped.insert(phase) } else { scoped.remove(phase) }
        guard !scoped.isEmpty else { return }
        item.phases = scoped.count == phases.count ? nil : scoped.sorted()
        if !runs { item.phaseChanges = item.phaseChanges?.filter { $0.phase != phase }.nilIfEmpty }
        strengthItems[index] = item
    }

    /// A lift's sets × reps in one phase; `nil`s, or the base values, clear
    /// the change.
    public mutating func setChange(sets: Int?, reps: Int?, itemID: String, inPhase phase: Int) {
        guard !isRepeating, phases.indices.contains(phase),
              let index = strengthItems.firstIndex(where: { $0.id == itemID }) else { return }
        var item = strengthItems[index]
        var changes = (item.phaseChanges ?? []).filter { $0.phase != phase }
        if let sets, let reps, sets != item.sets || reps != item.reps {
            changes.append(PresetPhaseChange(phase: phase, sets: sets, reps: reps))
        }
        item.phaseChanges = changes.sorted { $0.phase < $1.phase }.nilIfEmpty
        strengthItems[index] = item
    }

    /// A lift's sets × reps in a phase: its change there, else its base.
    public func plan(of item: PresetStrengthItem, inPhase phase: Int?) -> (sets: Int?, reps: Int?) {
        if let change = item.change(inPhase: phase) { return (change.sets, change.reps) }
        return (item.sets, item.reps)
    }

    /// How a lift differs across phases, for the every-phase view: "Base,
    /// Build only" and "Build 5×5", or empty when it never does.
    public func phaseNotes(for item: PresetStrengthItem) -> [String] {
        guard !isRepeating, phases.count > 1 else { return [] }
        var notes: [String] = []
        if let scoped = item.phases {
            notes.append(scoped.compactMap { phaseLabel($0) }.joined(separator: ", ") + " only")
        }
        for change in item.phaseChanges ?? [] {
            guard let label = phaseLabel(change.phase), let sets = change.sets, let reps = change.reps else { continue }
            notes.append("\(label) \(sets)×\(reps)")
        }
        return notes
    }

    /// A phase's short label: its kind, numbered when two share it ("Build 2").
    public func phaseLabel(_ index: Int) -> String? {
        PlanPhase.label(at: index, in: phases)
    }

    /// Replaces the item with the same id.
    public mutating func updateItem(_ item: PresetStrengthItem) {
        guard let index = strengthItems.firstIndex(where: { $0.id == item.id }) else { return }
        strengthItems[index] = item
    }

    /// Removes an item.
    public mutating func removeItem(id: String) {
        strengthItems.removeAll { $0.id == id }
    }

    /// The strength items on one day (0–6 from the week start), in order.
    public func items(onDay day: Int) -> [PresetStrengthItem] {
        strengthItems.filter { $0.day == day }
    }

    // MARK: Output

    /// The plan the draft describes. Tracks with nothing in them are
    /// dropped.
    public func makePreset() -> PlanPreset {
        var preset = source
        preset.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        preset.lengthWeeks = lengthWeeks
        preset.phases = phases
        preset.lightWeeks = isRepeating || lightWeeks.isEmpty ? nil : lightWeeks.sorted()
        let hasCardio = cardioWeeks.contains { !$0.isEmpty }
        preset.cardio = hasCardio
            ? PresetCardio(weeks: cardioWeeks.enumerated().map { PresetCardioWeek(week: $0.offset + 1, sessions: $0.element) })
            : nil
        preset.strength = strengthItems.isEmpty ? nil : PresetStrength(base: strengthItems, phaseRules: source.strength?.phaseRules)
        preset.disciplines = [PlanDiscipline.cardio, .strength].filter { $0 == .cardio ? hasCardio : !strengthItems.isEmpty }
        // Only a fixed plan can count back from a race.
        if isRepeating {
            preset.anchor = .start
            preset.event = nil
        }
        preset.goals = PlanGoal.normalized(goals.isEmpty && source.goals == nil ? nil : goals, isEventPlan: preset.isEventPlan)
        return preset
    }

    /// What stops the draft from saving, in plain words; empty when it can.
    /// - Parameters:
    ///   - libraryIDs: Known library ids.
    ///   - groupIDs: Known group ids.
    public func problems(libraryIDs: Set<String>, groupIDs: Set<String>) -> [String] {
        let preset = makePreset()
        if preset.disciplines.isEmpty { return ["Add at least one session or lift."] }
        return PresetValidator.problems(preset, libraryIDs: libraryIDs, groupIDs: groupIDs, mode: .custom)
    }
}

private extension Array {
    /// `nil` for an empty array, so optional lists stay absent in JSON.
    var nilIfEmpty: [Element]? { isEmpty ? nil : self }
}
