//
//  PlanPreset.swift
//  Train
//
//  The bundled training-plan format (#10, #33): one schema-versioned JSON
//  file per preset in `Train/Resources/`, named `plan-<id>.json`. A preset
//  targets ONE experience level and is never scaled to another — rules that
//  hold at one level can't hold at another. Cardio is written explicitly per
//  week (the plan you read is the plan you get); strength is a base week
//  plus per-item progression rules and phase coupling.
//

import Foundation

/// A preset's discipline mix, for the library's sections and filters.
/// Derived from `PlanPreset.disciplines`, never stored.
enum PlanCategory: String, Codable, CaseIterable, Identifiable {
    case endurance
    case strength
    case hybrid

    var id: String { rawValue }

    /// Display name for filters.
    var displayName: String {
        switch self {
        case .endurance: return "Endurance"
        case .strength: return "Strength"
        case .hybrid: return "Hybrid"
        }
    }
}

/// The experience level a preset targets. Never scaled across levels.
enum PlanLevel: String, Codable, CaseIterable, Identifiable, Comparable {
    case novice
    case intermediate
    case advanced

    var id: String { rawValue }

    /// Display name, e.g. "Novice".
    var displayName: String { rawValue.capitalized }

    /// Novice < intermediate < advanced.
    static func < (lhs: PlanLevel, rhs: PlanLevel) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }
}

/// What a program's dates hang from.
enum PlanAnchor: String, Codable {
    /// The athlete picks a start date.
    case start
    /// The athlete picks a race date; the plan counts back from it.
    case race
}

/// A named stretch of a program.
enum PlanPhaseName: String, Codable, CaseIterable {
    case base
    case build
    case peak
    case taper
    case race
    case steady

    /// Display name, e.g. "Build".
    var displayName: String { rawValue.capitalized }
}

/// A phase over 1-based, inclusive weeks `[from, to]`.
struct PlanPhase: Codable, Equatable {
    var name: PlanPhaseName
    var weeks: [Int]

    /// First week (1-based).
    var from: Int { weeks.first ?? 0 }
    /// Last week (1-based, inclusive).
    var to: Int { weeks.last ?? 0 }

    /// Whether the 0-based plan week `week` falls in this phase.
    func contains(week: Int) -> Bool { (from...max(from, to)).contains(week + 1) }
}

/// A source a preset builds on, linked from its page.
struct PlanSource: Codable, Equatable {
    var title: String
    var url: String
}

/// One cardio session in a preset week.
struct PresetCardioSession: Codable, Equatable {
    /// Day within the week, counted from the athlete's week start (0–6).
    var day: Int
    /// `ExerciseType` raw value, e.g. "Easy Run".
    var type: String
    /// Card name; defaults to the type's name.
    var name: String?
    /// Planned distance in the preset's `unit`.
    var distance: Double?
    /// Planned duration in minutes.
    var duration: Double?
    /// Whether the preset marks it as a key session (the athlete can change it).
    var key: Bool?
    /// What to do, e.g. "6 × 800 m at 5K effort, 400 m jog".
    var notes: String?
}

/// One week of a preset's cardio track.
struct PresetCardioWeek: Codable, Equatable {
    /// 1-based week number.
    var week: Int
    var sessions: [PresetCardioSession]
}

/// A preset's cardio track, written explicitly per week. A steady preset
/// repeats its weeks in order.
struct PresetCardio: Codable, Equatable {
    var weeks: [PresetCardioWeek]
}

/// How a strength item changes from week to week.
enum ProgressionKind: String, Codable {
    /// Same prescription every week.
    case hold
    /// Target goes up one stepper step every `weeks` weeks (default 1).
    case stepEvery
    /// Reps climb by one per week for `steps` weeks, then reset with a step up.
    case wave
}

/// A strength item's progression rule.
struct ProgressionRule: Codable, Equatable {
    var kind: ProgressionKind
    /// For `stepEvery`: weeks per step (default 1).
    var weeks: Int?
    /// For `wave`: weeks per wave (default 3).
    var steps: Int?
}

/// What strength does during a phase (TRAINING_PLANS.md §7).
enum PhaseStrengthRule: String, Codable {
    /// Full prescription and progression.
    case full
    /// Heavy, low volume, no new progression: one fewer set, target held.
    case maintain
    /// One light session that week (the first lane's items only, ×0.9).
    case lightOnce
    /// Only items marked `primer`, light.
    case primerOnly
    /// No strength.
    case off
}

/// One strength item in a preset's base week.
struct PresetStrengthItem: Codable, Equatable {
    /// Stable id within the preset (`StrengthExercise.planItemID`).
    var id: String
    /// Day within the week, counted from the athlete's week start (0–6).
    var day: Int
    /// Bundled library id, for a single-lift card.
    var lift: String?
    /// Bundled movement-group id, for a group card.
    var group: String?
    var sets: Int?
    var reps: Int?
    var progression: ProgressionRule?
    /// Kept (light) in a race week's primer.
    var primer: Bool?
    var notes: String?
}

/// A preset's strength track.
struct PresetStrength: Codable, Equatable {
    /// The base week.
    var base: [PresetStrengthItem]
    /// Per phase name (`PlanPhaseName` raw value) rules; missing = full.
    var phaseRules: [String: PhaseStrengthRule]?
}

/// A bundled training plan.
struct PlanPreset: Codable, Equatable, Identifiable {
    /// The schema version this file is written in.
    static let currentSchemaVersion = 1

    var schemaVersion: Int
    var id: String
    /// Content version of this preset.
    var version: Int
    var name: String
    /// One plain-text sentence on who would want this plan, e.g. "Marathoners
    /// chasing a time who lift only to stay durable." It tells apart plans
    /// with the same disciplines but different priorities. Read it through
    /// `personaLine`.
    var persona: String
    var disciplines: [PlanDiscipline]
    var level: PlanLevel
    /// What the athlete should already be able to do.
    var prerequisites: [String]
    var tagline: String
    var summary: String
    var goodFit: [String]
    var notFor: [String]
    /// Sections of `docs/research/` this preset builds on.
    var research: [String]?
    var sources: [PlanSource]?
    var anchor: PlanAnchor
    /// Number of weeks, or 0 for a steady plan that repeats.
    var lengthWeeks: Int
    /// Distance unit of cardio sessions: "mi" or "km".
    var unit: String?
    var phases: [PlanPhase]
    /// 1-based weeks that are planned light (cutback) weeks.
    var lightWeeks: [Int]?
    var cardio: PresetCardio?
    var strength: PresetStrength?

    /// Whether the plan repeats forever.
    var isSteady: Bool { lengthWeeks <= 0 }

    /// The discipline mix: both disciplines are hybrid.
    var category: PlanCategory {
        if disciplines.contains(.cardio) && disciplines.contains(.strength) { return .hybrid }
        return disciplines.contains(.strength) ? .strength : .endurance
    }

    /// The persona line to show, or `nil` when there is none. Snapshots of
    /// plans applied before the line existed hold the category word
    /// ("endurance") in `persona`; that isn't a persona, so it's hidden.
    var personaLine: String? {
        let line = persona.trimmingCharacters(in: .whitespacesAndNewlines)
        return line.isEmpty || PlanCategory(rawValue: line) != nil ? nil : line
    }

    /// Miles per unit of the preset's distances.
    var milesPerUnit: Double { unit == "km" ? 1 / 1.609344 : 1 }

    /// The phase for a 0-based plan week, if any. A steady plan is always
    /// in its first phase (or `.steady`).
    func phase(forWeek week: Int) -> PlanPhase? {
        if isSteady { return phases.first }
        return phases.first { $0.contains(week: week) }
    }

    /// Whether 0-based plan week `week` is a planned light week.
    func isLightWeek(_ week: Int) -> Bool {
        (lightWeeks ?? []).contains(week + 1)
    }

    /// The cardio sessions of 0-based plan week `week`. Steady presets cycle
    /// through their weeks.
    func cardioSessions(forWeek week: Int) -> [PresetCardioSession] {
        guard let weeks = cardio?.weeks, !weeks.isEmpty else { return [] }
        if isSteady { return weeks[week % weeks.count].sessions }
        return weeks.first { $0.week == week + 1 }?.sessions ?? []
    }

    /// Total planned cardio distance of a week, in miles.
    func cardioMiles(forWeek week: Int) -> Double {
        cardioSessions(forWeek: week).reduce(0) { $0 + ($1.distance ?? 0) } * milesPerUnit
    }

    /// Total planned cardio duration of a week, in minutes (sessions given by time only).
    func cardioMinutes(forWeek week: Int) -> Double {
        cardioSessions(forWeek: week).reduce(0) { $0 + ($1.distance == nil ? ($1.duration ?? 0) : 0) }
    }

    /// Sessions per week, for library cards: the maximum across weeks.
    var sessionsPerWeek: (cardio: Int, strengthDays: Int) {
        let cardioCount = (cardio?.weeks ?? []).map(\.sessions.count).max() ?? 0
        let strengthDays = Set((strength?.base ?? []).map(\.day)).count
        return (cardioCount, strengthDays)
    }

    /// The strength rule for a phase. Missing means full, except that a
    /// plan with cardio too falls back on the hybrid coupling (#34).
    func strengthRule(for phase: PlanPhaseName?) -> PhaseStrengthRule {
        guard let phase else { return .full }
        if let rule = strength?.phaseRules?[phase.rawValue] { return rule }
        return disciplines.contains(.cardio) ? HybridPlanCoupling.defaultRules[phase] ?? .full : .full
    }
}
