//
//  PlanCopy.swift
//  TrainCore
//
//  Short descriptions of a preset for the plan library.
//

import Foundation

/// Short descriptions of a preset for the library.
public enum PlanCopy {

    /// A library row's note on equipment the athlete is missing, e.g.
    /// "Needs barbell & plates, dumbbells or kettlebell"; `nil` when
    /// nothing is missing. Plain information, never a warning.
    /// - Parameter unmet: The requirements not covered.
    public static func equipmentNeeds(_ unmet: [EquipmentRequirement]) -> String? {
        guard !unmet.isEmpty else { return nil }
        return "Needs " + unmet.map { $0.sortedOptions.map(\.phrase).joined(separator: " or ") }.joined(separator: ", ")
    }

    /// A plan page's equipment line, e.g. "Barbell & plates · Dumbbells or
    /// kettlebell"; "Bodyweight only" for a strength plan that needs
    /// nothing; `nil` for a cardio plan that needs nothing.
    /// - Parameters:
    ///   - requirements: The plan's requirements (`PlanFacets.equipment`).
    ///   - hasStrength: Whether the plan lifts.
    public static func equipmentSummary(_ requirements: [EquipmentRequirement], hasStrength: Bool) -> String? {
        guard !requirements.isEmpty else { return hasStrength ? "Bodyweight only" : nil }
        return requirements.map(\.displayName).joined(separator: " · ")
    }

    /// "12 weeks · 4 runs + 2 lift days a week", "Ongoing · 3 lift days a week",
    /// "24 weeks · 5 cardio + 4 lift days + 1 optional a week".
    public static func facts(_ preset: PlanPreset) -> String {
        let length = preset.isSteady ? "Ongoing" : "\(preset.lengthWeeks) weeks"
        let shape = preset.sessionsPerWeek
        var parts: [String] = []
        if shape.cardio > 0 { parts.append("\(shape.cardio) cardio") }
        if shape.strengthDays > 0 { parts.append("\(shape.strengthDays) lift day\(shape.strengthDays == 1 ? "" : "s")") }
        if preset.optionalPerWeek > 0 { parts.append("\(preset.optionalPerWeek) optional") }
        return parts.isEmpty ? length : "\(length) · \(parts.joined(separator: " + ")) a week"
    }

    /// A custom plan's per-phase strength, one line per phase that differs
    /// from the strength week: "Build: Back Squat 5×5 · Deadlift off".
    /// - Parameters:
    ///   - preset: The plan.
    ///   - name: Each item's display name.
    public static func phaseStrengthLines(_ preset: PlanPreset, name: (PresetStrengthItem) -> String) -> [String] {
        guard preset.hasPhaseChanges, !preset.isSteady else { return [] }
        let items = preset.strength?.base ?? []
        return preset.phases.indices.compactMap { phase in
            let parts = items.compactMap { item -> String? in
                if !item.runs(inPhase: phase) { return "\(name(item)) off" }
                guard let change = item.change(inPhase: phase), let sets = change.sets, let reps = change.reps else { return nil }
                return "\(name(item)) \(sets)×\(reps)"
            }
            guard !parts.isEmpty, let label = PlanPhase.label(at: phase, in: preset.phases) else { return nil }
            return "\(label): " + parts.joined(separator: " · ")
        }
    }

    /// A race plan's badge, e.g. "Marathon", "Half"; "Race" for a race
    /// plan with no named event; `nil` for a plan that isn't race prep.
    public static func eventBadge(_ preset: PlanPreset) -> String? {
        guard preset.isEventPlan else { return nil }
        return preset.event?.shortName ?? "Race"
    }

    /// The plan page's note for a plan joined mid-way: where the athlete
    /// joins, what is skipped, and what the joined week asks for. Plain
    /// information, never a warning.
    /// e.g. "With 11 weeks to go, you'll join at week 8 of 18 (Build),
    /// skipping 7 weeks of base and build. That week asks for about 28 mi
    /// with a long run of 13 mi, so it's worth being close to that already."
    /// A chosen start week (#40) reads "You'll start at week 5 of 12
    /// (Build), skipping 4 weeks of base. That week asks for about 28 mi
    /// with a long run of 10 mi." (the athlete picked it to match).
    /// - Parameters:
    ///   - join: The join.
    ///   - metric: Whether to show kilometres.
    public static func joinNote(_ join: PlanJoin, metric: Bool) -> String {
        let phase = join.joinedPhase.map { " (\($0.displayName))" } ?? ""
        let skippedPhases = join.skippedPhases.map(\.rawValue)
        let what = skippedPhases.isEmpty ? "" : " of " + listed(skippedPhases)
        var note = join.isRace
            ? "With \(weeks(join.weeksLeft)) to go, you'll join at week \(join.firstWeek + 1) of \(join.lengthWeeks)\(phase), "
            : "You'll start at week \(join.firstWeek + 1) of \(join.lengthWeeks)\(phase), "
        note += "skipping \(weeks(join.skippedWeeks))\(what)."
        let close = join.isRace ? ", so it's worth being close to that already." : "."
        if join.joinedWeekMiles > 0 {
            let unit = metric ? "km" : "mi"
            let scale = metric ? 1.609344 : 1
            note += " That week asks for about \(Int((join.joinedWeekMiles * scale).rounded())) \(unit)"
            if let long = join.joinedLongRunMiles {
                note += " with a long run of \(Int((long * scale).rounded())) \(unit)"
            }
            note += close
        } else if join.joinedWeekMinutes > 0 {
            note += " That week asks for about \(Int(join.joinedWeekMinutes.rounded())) minutes" + close
        }
        return note
    }

    /// A start-week choice (#40): the week, its phase and what it asks for.
    /// e.g. "Week 5 · Build · 28 mi · long 10 mi · 14 sets", "Week 3 · Base
    /// · light · 20 mi · long 8 mi · 10 sets", "Week 2 · Base · 12 sets".
    /// - Parameters:
    ///   - option: The week.
    ///   - metric: Whether to show kilometres.
    public static func startWeekLabel(_ option: PlanStartWeekOption, metric: Bool) -> String {
        var parts = ["Week \(option.week + 1)"]
        if let phase = option.phase { parts.append(phase.displayName) }
        if option.isLight { parts.append("light") }
        let unit = metric ? "km" : "mi"
        let scale = metric ? 1.609344 : 1
        if option.miles > 0 {
            parts.append("\(Int((option.miles * scale).rounded())) \(unit)")
            if let long = option.longRunMiles { parts.append("long \(Int((long * scale).rounded())) \(unit)") }
        } else if option.minutes > 0 {
            parts.append("\(Int(option.minutes.rounded())) min")
        }
        if let sets = option.liftSets, sets > 0 { parts.append(count(sets, "set")) }
        return parts.joined(separator: " · ")
    }

    /// "1 week", "7 weeks".
    private static func weeks(_ count: Int) -> String {
        "\(count) week\(count == 1 ? "" : "s")"
    }

    /// "base", "base and build", "base, build and peak".
    public static func listed(_ items: [String]) -> String {
        guard items.count > 1 else { return items.first ?? "" }
        return items.dropLast().joined(separator: ", ") + " and " + items.last!
    }

    /// "1 lift", "3 lifts".
    public static func count(_ n: Int, _ noun: String) -> String {
        "\(n) \(noun)\(n == 1 ? "" : "s")"
    }

    /// "Mon, Dec 14".
    public static func dayText(_ date: Date) -> String { dayFormatter.string(from: date) }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("EEE MMM d")
        return f
    }()
}
