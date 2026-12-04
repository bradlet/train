//
//  CustomPlanDraft.swift
//  TrainCore
//
//  The lightweight custom-plan editor's state: name, length, each week's
//  cardio sessions and the strength week. Phases, progression and light
//  weeks aren't authored here — a duplicated preset keeps its own, and a
//  length change falls back to one plain phase. `makePreset()` is what
//  `CustomPlanStore.save` writes. Pure and unit-tested.
//

import Foundation

/// Editable state for one of the athlete's own plans.
public struct CustomPlanDraft: Equatable {
    /// Longest plan the editor offers, in weeks.
    public static let maxWeeks = 52

    public var name: String
    /// Weeks, or 0 for a plan that repeats.
    public private(set) var lengthWeeks: Int
    /// Cardio sessions per week (index 0 is week 1). A repeating plan
    /// cycles through these weeks.
    public private(set) var cardioWeeks: [[PresetCardioSession]]
    /// The strength week.
    public private(set) var strengthItems: [PresetStrengthItem]
    /// The plan being edited, for everything the editor doesn't touch.
    private let source: PlanPreset

    /// A draft of an existing plan.
    /// - Parameter preset: The plan to edit.
    public init(preset: PlanPreset) {
        source = preset
        name = preset.name
        lengthWeeks = max(0, preset.lengthWeeks)
        let weekCount = preset.isSteady ? max(1, preset.cardio?.weeks.count ?? 1) : preset.lengthWeeks
        cardioWeeks = (0..<weekCount).map { index in
            preset.cardio?.weeks.first { $0.week == index + 1 }?.sessions ?? []
        }
        strengthItems = preset.strength?.base ?? []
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

    /// Whether the plan repeats forever.
    public var isRepeating: Bool { lengthWeeks == 0 }

    /// Weeks shown in the cardio editor.
    public var weekCount: Int { cardioWeeks.count }

    // MARK: Length

    /// Sets the length (0 = repeats), keeping each remaining week's sessions.
    /// A repeating plan keeps its cycle of weeks; a fixed plan has exactly
    /// `weeks` weeks.
    /// - Parameter weeks: The new length, clamped to 0…`maxWeeks`.
    public mutating func setLength(_ weeks: Int) {
        lengthWeeks = min(max(weeks, 0), Self.maxWeeks)
        let target = isRepeating ? max(1, cardioWeeks.count) : lengthWeeks
        if cardioWeeks.count > target {
            cardioWeeks.removeLast(cardioWeeks.count - target)
        } else {
            cardioWeeks += Array(repeating: [], count: target - cardioWeeks.count)
        }
    }

    /// Adds a week to a repeating plan's cycle (no effect on a fixed plan,
    /// whose weeks follow its length).
    public mutating func addCycleWeek() {
        guard isRepeating, cardioWeeks.count < Self.maxWeeks else { return }
        cardioWeeks.append([])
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

    /// Adds a strength item with a fresh id.
    public mutating func addItem(_ item: PresetStrengthItem) {
        var added = item
        let used = Set(strengthItems.map(\.id))
        var index = strengthItems.count + 1
        while used.contains("item-\(index)") { index += 1 }
        added.id = "item-\(index)"
        strengthItems.append(added)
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
    /// dropped; the source's phases and light weeks are kept while the
    /// length is unchanged, and become one plain phase otherwise.
    public func makePreset() -> PlanPreset {
        var preset = source
        preset.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        preset.lengthWeeks = lengthWeeks
        let hasCardio = cardioWeeks.contains { !$0.isEmpty }
        preset.cardio = hasCardio
            ? PresetCardio(weeks: cardioWeeks.enumerated().map { PresetCardioWeek(week: $0.offset + 1, sessions: $0.element) })
            : nil
        preset.strength = strengthItems.isEmpty ? nil : PresetStrength(base: strengthItems, phaseRules: source.strength?.phaseRules)
        preset.disciplines = [PlanDiscipline.cardio, .strength].filter { $0 == .cardio ? hasCardio : !strengthItems.isEmpty }
        if lengthWeeks != source.lengthWeeks {
            preset.phases = [PlanPhase(name: isRepeating ? .steady : .base, weeks: [1, max(1, lengthWeeks)])]
            preset.lightWeeks = isRepeating ? nil : source.lightWeeks?.filter { $0 <= lengthWeeks }
        }
        // Only a fixed plan can count back from a race.
        if isRepeating {
            preset.anchor = .start
            preset.event = nil
        }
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
