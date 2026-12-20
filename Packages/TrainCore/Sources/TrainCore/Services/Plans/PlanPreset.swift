//
//  PlanPreset.swift
//  TrainCore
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
public enum PlanCategory: String, Codable, CaseIterable, Identifiable {
    case endurance
    case strength
    case hybrid

    public var id: String { rawValue }

    /// Display name for filters.
    public var displayName: String {
        switch self {
        case .endurance: return "Endurance"
        case .strength: return "Strength"
        case .hybrid: return "Hybrid"
        }
    }
}

/// How demanding a preset is — in the words the exercise library uses for
/// movements (`ExerciseDifficulty`), so the label describes the plan, never
/// ranks the athlete: a seasoned athlete short on time may well pick a
/// foundational plan. Each preset is written for one level and never scaled.
public enum PlanLevel: String, Codable, CaseIterable, Identifiable, Comparable {
    case foundational
    case building
    case challenging

    public var id: String { rawValue }

    /// Display name, e.g. "Foundational".
    public var displayName: String { rawValue.capitalized }

    /// One line on what the level means for the plan.
    public var summary: String {
        switch self {
        case .foundational: "Simple structure and modest volume — easy to fit around a full life."
        case .building: "More volume or structure, built on a steady habit."
        case .challenging: "High volume and demanding sessions — worth working up to."
        }
    }

    /// Reads a level, including the legacy novice / intermediate / advanced
    /// that plans applied before the rename keep in their snapshot
    /// (`TrainingPlan.specData`).
    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let level = Self(label: raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown plan level '\(raw)'"))
        }
        self = level
    }

    /// A level from a current or legacy label, in any case; `nil` when
    /// unknown.
    /// - Parameter label: The stored label.
    public init?(label: String) {
        switch label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "foundational", "novice", "beginner": self = .foundational
        case "building", "intermediate": self = .building
        case "challenging", "advanced": self = .challenging
        default: return nil
        }
    }

    /// Foundational < building < challenging.
    public static func < (lhs: PlanLevel, rhs: PlanLevel) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }
}

/// What a program's dates hang from.
public enum PlanAnchor: String, Codable {
    /// The athlete picks a start date.
    case start
    /// The athlete picks a race date; the plan counts back from it.
    case race
}

/// The race a race-anchored preset builds to. A plain raw-value enum so
/// it decodes from preset JSON and snapshots alike.
public enum PlanEvent: String, Codable, CaseIterable, Identifiable, Comparable {
    case fiveK = "5k"
    case tenK = "10k"
    case halfMarathon = "half-marathon"
    case marathon

    public var id: String { rawValue }

    /// Display name, e.g. "Half Marathon".
    public var displayName: String {
        switch self {
        case .fiveK: "5K"
        case .tenK: "10K"
        case .halfMarathon: "Half Marathon"
        case .marathon: "Marathon"
        }
    }

    /// Short name for badges, e.g. "Half".
    public var shortName: String {
        self == .halfMarathon ? "Half" : displayName
    }

    /// The race's distance in miles.
    public var raceMiles: Double {
        switch self {
        case .fiveK: 5 / 1.609344
        case .tenK: 10 / 1.609344
        case .halfMarathon: 21.0975 / 1.609344
        case .marathon: 42.195 / 1.609344
        }
    }

    /// Shorter races sort first.
    public static func < (lhs: PlanEvent, rhs: PlanEvent) -> Bool {
        lhs.raceMiles < rhs.raceMiles
    }
}

/// A named stretch of a program.
public enum PlanPhaseName: String, Codable, CaseIterable {
    case base
    case build
    case peak
    case taper
    case race
    case steady

    /// Display name, e.g. "Build".
    public var displayName: String { rawValue.capitalized }
}

/// A phase over 1-based, inclusive weeks `[from, to]`.
public struct PlanPhase: Codable, Equatable {
    public var name: PlanPhaseName
    public var weeks: [Int]

    /// First week (1-based).
    public var from: Int { weeks.first ?? 0 }
    /// Last week (1-based, inclusive).
    public var to: Int { weeks.last ?? 0 }

    /// Whether the 0-based plan week `week` falls in this phase.
    public func contains(week: Int) -> Bool { (from...max(from, to)).contains(week + 1) }

    /// A phase's short label: its name, numbered when two phases share it
    /// ("Build 2"), or `nil` for an index out of range.
    public static func label(at index: Int, in phases: [PlanPhase]) -> String? {
        guard phases.indices.contains(index) else { return nil }
        let name = phases[index].name
        let same = phases.indices.filter { phases[$0].name == name }
        guard same.count > 1, let position = same.firstIndex(of: index) else { return name.displayName }
        return "\(name.displayName) \(position + 1)"
    }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        name: PlanPhaseName,
        weeks: [Int]
    ) {
        self.name = name
        self.weeks = weeks
    }
}

/// A source a preset builds on, linked from its page.
public struct PlanSource: Codable, Equatable {
    public var title: String
    public var url: String

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        title: String,
        url: String
    ) {
        self.title = title
        self.url = url
    }
}

/// One cardio session in a preset week.
public struct PresetCardioSession: Codable, Equatable {
    /// Day within the week, counted from the athlete's week start (0–6).
    public var day: Int
    /// `ExerciseType` raw value, e.g. "Easy Run".
    public var type: String
    /// Card name; defaults to the type's name.
    public var name: String?
    /// Planned distance in the preset's `unit`.
    public var distance: Double?
    /// Planned duration in minutes.
    public var duration: Double?
    /// Whether the preset marks it as a key session (the athlete can change it).
    public var key: Bool?
    /// What to do, e.g. "6 × 800 m at 5K effort, 400 m jog".
    public var notes: String?
    /// Whether the session is optional (#44): skipping it is never missing the plan.
    public var optional: Bool?

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        day: Int,
        type: String,
        name: String? = nil,
        distance: Double? = nil,
        duration: Double? = nil,
        key: Bool? = nil,
        notes: String? = nil,
        optional: Bool? = nil
    ) {
        self.day = day
        self.type = type
        self.name = name
        self.distance = distance
        self.duration = duration
        self.key = key
        self.notes = notes
        self.optional = optional
    }
}

/// One week of a preset's cardio track.
public struct PresetCardioWeek: Codable, Equatable {
    /// 1-based week number.
    public var week: Int
    public var sessions: [PresetCardioSession]

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        week: Int,
        sessions: [PresetCardioSession]
    ) {
        self.week = week
        self.sessions = sessions
    }
}

/// A preset's cardio track, written explicitly per week. A steady preset
/// repeats its weeks in order.
public struct PresetCardio: Codable, Equatable {
    public var weeks: [PresetCardioWeek]

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        weeks: [PresetCardioWeek]
    ) {
        self.weeks = weeks
    }
}

/// How a strength item changes from week to week.
public enum ProgressionKind: String, Codable {
    /// Same prescription every week.
    case hold
    /// Target goes up one stepper step every `weeks` weeks (default 1).
    case stepEvery
    /// Reps climb by one per week for `steps` weeks, then reset with a step up.
    case wave
}

/// A strength item's progression rule.
public struct ProgressionRule: Codable, Equatable {
    public var kind: ProgressionKind
    /// For `stepEvery`: weeks per step (default 1).
    public var weeks: Int?
    /// For `wave`: weeks per wave (default 3).
    public var steps: Int?

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        kind: ProgressionKind,
        weeks: Int? = nil,
        steps: Int? = nil
    ) {
        self.kind = kind
        self.weeks = weeks
        self.steps = steps
    }
}

/// What strength does during a phase (TRAINING_PLANS.md §7).
public enum PhaseStrengthRule: String, Codable {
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
public struct PresetStrengthItem: Codable, Equatable {
    /// Stable id within the preset (`StrengthExercise.planItemID`).
    public var id: String
    /// Day within the week, counted from the athlete's week start (0–6).
    public var day: Int
    /// Library id, for a single-lift card: bundled in a preset; in a
    /// custom plan, possibly the athlete's own exercise.
    public var lift: String?
    /// Movement-group id, for a group card.
    public var group: String?
    public var sets: Int?
    public var reps: Int?
    public var progression: ProgressionRule?
    /// Kept (light) in a race week's primer.
    public var primer: Bool?
    public var notes: String?
    /// Custom plans only: the card's name, for a lift or group the bundled
    /// catalog doesn't know (the athlete's own), or a lift with no library
    /// id at all (`lift` is then `nil`).
    public var name: String?
    /// Custom plans only: the lift's muscle group (`MuscleGroup` raw value).
    public var muscleGroup: String?
    /// Custom plans only: the lift's metric, when not the library's.
    public var metric: LiftMetric?
    /// Custom plans only: the athlete's own week-0 target, in the metric's
    /// internal unit. Bundled presets never carry one (presets never invent
    /// weights); a backup keeps the targets the athlete had set.
    public var target: Double?
    /// Custom plans only: the phases (0-based indices into
    /// `PlanPreset.phases`) the lift runs in; `nil` = every phase. Outside
    /// them its card waits in the offloaded section (`PlanPhaseBoard`).
    public var phases: [Int]?
    /// Custom plans only: different sets × reps in some phases. A phase
    /// never changes the target (presets never invent weights).
    public var phaseChanges: [PresetPhaseChange]?
    /// Whether the lift is optional (#44): skipping it is never missing the plan.
    public var optional: Bool?
    /// The superset it belongs to (#41): items on the same day sharing a
    /// key are done back to back, resting once per round.
    public var superset: String?

    /// Whether the lift runs in a phase (by index); `nil` phase = yes.
    public func runs(inPhase phase: Int?) -> Bool {
        guard let phase, let phases else { return true }
        return phases.contains(phase)
    }

    /// The lift's sets × reps change in a phase, if any.
    public func change(inPhase phase: Int?) -> PresetPhaseChange? {
        guard let phase else { return nil }
        return phaseChanges?.first { $0.phase == phase }
    }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        id: String,
        day: Int,
        lift: String? = nil,
        group: String? = nil,
        sets: Int? = nil,
        reps: Int? = nil,
        progression: ProgressionRule? = nil,
        primer: Bool? = nil,
        notes: String? = nil,
        name: String? = nil,
        muscleGroup: String? = nil,
        metric: LiftMetric? = nil,
        target: Double? = nil,
        phases: [Int]? = nil,
        phaseChanges: [PresetPhaseChange]? = nil,
        optional: Bool? = nil,
        superset: String? = nil
    ) {
        self.superset = superset
        self.optional = optional
        self.id = id
        self.day = day
        self.lift = lift
        self.group = group
        self.sets = sets
        self.reps = reps
        self.progression = progression
        self.primer = primer
        self.notes = notes
        self.name = name
        self.muscleGroup = muscleGroup
        self.metric = metric
        self.target = target
        self.phases = phases
        self.phaseChanges = phaseChanges
    }
}

/// A strength item's sets × reps in one phase of a custom plan.
public struct PresetPhaseChange: Codable, Equatable {
    /// The phase, as a 0-based index into `PlanPreset.phases` (two phases
    /// can share a name, so never by name).
    public var phase: Int
    public var sets: Int?
    public var reps: Int?

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(phase: Int, sets: Int? = nil, reps: Int? = nil) {
        self.phase = phase
        self.sets = sets
        self.reps = reps
    }
}

/// A preset's strength track.
public struct PresetStrength: Codable, Equatable {
    /// The base week.
    public var base: [PresetStrengthItem]
    /// Per phase name (`PlanPhaseName` raw value) rules; missing = full.
    public var phaseRules: [String: PhaseStrengthRule]?

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        base: [PresetStrengthItem],
        phaseRules: [String: PhaseStrengthRule]? = nil
    ) {
        self.base = base
        self.phaseRules = phaseRules
    }
}

// MARK: - Lifts a plan names

extension PlanPreset {
    /// Every library id the plan's strength names, in plan order and each
    /// once: each item's `lift`, then — where an item plans a group — every
    /// member of that group. Groups missing from `groups` add nothing.
    /// - Parameter groups: Every group by id (`StrengthSlotResolver.groups(in:)`
    ///   or the bundled catalog).
    public func liftIDs(groups: [String: MovementGroup]) -> [String] {
        var ids: [String] = []
        for item in strength?.base ?? [] {
            let named = item.lift.map { [$0] } ?? item.group.flatMap { groups[$0] }.map { $0.members.map(\.libraryID) } ?? []
            for id in named where !ids.contains(id) { ids.append(id) }
        }
        return ids
    }
}

/// A bundled training plan.
public struct PlanPreset: Codable, Equatable, Identifiable {
    /// The schema version this file is written in.
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var id: String
    /// Content version of this preset.
    public var version: Int
    public var name: String
    /// One plain-text sentence on who would want this plan, e.g. "Marathoners
    /// chasing a time who lift only to stay durable." It tells apart plans
    /// with the same disciplines but different priorities. Read it through
    /// `personaLine`.
    public var persona: String
    public var disciplines: [PlanDiscipline]
    public var level: PlanLevel
    /// What the athlete should already be able to do.
    public var prerequisites: [String]
    public var tagline: String
    public var summary: String
    public var goodFit: [String]
    public var notFor: [String]
    /// Sections of `docs/research/` this preset builds on.
    public var research: [String]?
    public var sources: [PlanSource]?
    public var anchor: PlanAnchor
    /// The race a race-anchored preset builds to. Required on bundled race
    /// presets; a custom race plan may leave it out (it reads as "Race").
    public var event: PlanEvent?
    /// Number of weeks, or 0 for a steady plan that repeats.
    public var lengthWeeks: Int
    /// Distance unit of cardio sessions: "mi" or "km".
    public var unit: String?
    public var phases: [PlanPhase]
    /// 1-based weeks that are planned light (cutback) weeks.
    public var lightWeeks: [Int]?
    public var cardio: PresetCardio?
    public var strength: PresetStrength?
    /// The longest a lift day may take, in minutes, for a plan written
    /// around a time budget (e.g. 30). `nil` = no cap. Checked by hallmark
    /// H13 against `SessionTimeEstimate`.
    public var sessionCapMinutes: Int?
    /// Settings the plan suggests (#46), offered on apply only where they
    /// differ from the athlete's. Importing a plan never applies them.
    public var preferences: PlanPreferences?
    /// Whether targets start fresh (#47): Apply seeds none from the
    /// athlete's history (stale after a break), and each lift's first full
    /// session in the plan sets its target.
    public var freshStart: Bool?
    /// What the plan is for (the library's goal picker). Required on bundled
    /// presets; `.race` exactly when race-anchored. `nil` on older snapshots
    /// and on custom plans that never chose one.
    public var goals: [PlanGoal]?
    /// Who the plan is written for, as audience tags ("womens-health",
    /// "womens-health.postpartum"). Optional: most plans suit anyone.
    /// Shown as a badge, never used to hide a plan.
    public var audience: [PlanAudience]?
    /// Equipment the plan needs beyond what its lifts and cardio types
    /// imply (`PlanFacets` derives the rest). Rarely needed.
    public var extraEquipment: [PlanEquipment]?

    /// Whether the plan repeats forever.
    public var isSteady: Bool { lengthWeeks <= 0 }

    /// The id prefix of an athlete's own plan (`CustomPlan`); bundled
    /// presets never use it.
    public static let customIDPrefix = "custom-"

    /// Whether this is the athlete's own plan rather than a bundled preset.
    public var isCustom: Bool { id.hasPrefix(Self.customIDPrefix) }

    /// Whether the plan prepares for a race on a date the athlete picks.
    public var isEventPlan: Bool { anchor == .race }


    /// The discipline mix: both disciplines are hybrid.
    public var category: PlanCategory {
        if disciplines.contains(.cardio) && disciplines.contains(.strength) { return .hybrid }
        return disciplines.contains(.strength) ? .strength : .endurance
    }

    /// The persona line to show, or `nil` when there is none. Snapshots of
    /// plans applied before the line existed hold the category word
    /// ("endurance") in `persona`; that isn't a persona, so it's hidden.
    public var personaLine: String? {
        let line = persona.trimmingCharacters(in: .whitespacesAndNewlines)
        return line.isEmpty || PlanCategory(rawValue: line) != nil ? nil : line
    }

    /// Miles per unit of the preset's distances.
    public var milesPerUnit: Double { unit == "km" ? 1 / 1.609344 : 1 }

    /// The phase for a 0-based plan week, if any. A steady plan is always
    /// in its first phase (or `.steady`).
    public func phase(forWeek week: Int) -> PlanPhase? {
        if isSteady { return phases.first }
        return phases.first { $0.contains(week: week) }
    }

    /// The index into `phases` of a 0-based plan week, if any (steady: 0).
    public func phaseIndex(forWeek week: Int) -> Int? {
        if isSteady { return phases.isEmpty ? nil : 0 }
        return phases.firstIndex { $0.contains(week: week) }
    }

    /// Whether any strength item is phase-scoped (`phases` or
    /// `phaseChanges`). Such a plan keeps its own phases: it never lines up
    /// with a cardio plan's.
    public var hasPhaseChanges: Bool {
        (strength?.base ?? []).contains { $0.phases != nil || !($0.phaseChanges ?? []).isEmpty }
    }

    /// Whether 0-based plan week `week` is a planned light week.
    public func isLightWeek(_ week: Int) -> Bool {
        (lightWeeks ?? []).contains(week + 1)
    }

    /// The cardio sessions of 0-based plan week `week`. Steady presets cycle
    /// through their weeks.
    public func cardioSessions(forWeek week: Int) -> [PresetCardioSession] {
        guard let weeks = cardio?.weeks, !weeks.isEmpty else { return [] }
        if isSteady { return weeks[week % weeks.count].sessions }
        return weeks.first { $0.week == week + 1 }?.sessions ?? []
    }

    /// Total planned cardio distance of a week, in miles.
    public func cardioMiles(forWeek week: Int) -> Double {
        cardioSessions(forWeek: week).reduce(0) { $0 + ($1.distance ?? 0) } * milesPerUnit
    }

    /// Total planned cardio duration of a week, in minutes (sessions given by time only).
    public func cardioMinutes(forWeek week: Int) -> Double {
        cardioSessions(forWeek: week).reduce(0) { $0 + ($1.distance == nil ? ($1.duration ?? 0) : 0) }
    }

    /// Required sessions per week, for library cards: the maximum across
    /// weeks. Optional ones (#44) are counted by `optionalPerWeek`.
    public var sessionsPerWeek: (cardio: Int, strengthDays: Int) {
        let cardioCount = (cardio?.weeks ?? []).map { $0.sessions.filter { $0.optional != true }.count }.max() ?? 0
        let strengthDays = Set((strength?.base ?? []).filter { $0.optional != true }.map(\.day)).count
        return (cardioCount, strengthDays)
    }

    /// Optional sessions per week (#44): the most optional cardio sessions
    /// in a week, plus lift days with only optional lifts.
    public var optionalPerWeek: Int {
        let cardioCount = (cardio?.weeks ?? []).map { $0.sessions.filter { $0.optional == true }.count }.max() ?? 0
        let base = strength?.base ?? []
        let requiredDays = Set(base.filter { $0.optional != true }.map(\.day))
        return cardioCount + Set(base.filter { $0.optional == true }.map(\.day)).subtracting(requiredDays).count
    }

    /// The strength rule for a phase. Missing means full, except that a
    /// plan with cardio too falls back on the hybrid coupling (#34).
    public func strengthRule(for phase: PlanPhaseName?) -> PhaseStrengthRule {
        guard let phase else { return .full }
        if let rule = strength?.phaseRules?[phase.rawValue] { return rule }
        return disciplines.contains(.cardio) ? HybridPlanCoupling.defaultRules[phase] ?? .full : .full
    }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        schemaVersion: Int,
        id: String,
        version: Int,
        name: String,
        persona: String,
        disciplines: [PlanDiscipline],
        level: PlanLevel,
        prerequisites: [String],
        tagline: String,
        summary: String,
        goodFit: [String],
        notFor: [String],
        research: [String]? = nil,
        sources: [PlanSource]? = nil,
        anchor: PlanAnchor,
        event: PlanEvent? = nil,
        lengthWeeks: Int,
        unit: String? = nil,
        phases: [PlanPhase],
        lightWeeks: [Int]? = nil,
        cardio: PresetCardio? = nil,
        strength: PresetStrength? = nil,
        sessionCapMinutes: Int? = nil,
        goals: [PlanGoal]? = nil,
        audience: [PlanAudience]? = nil,
        extraEquipment: [PlanEquipment]? = nil,
        preferences: PlanPreferences? = nil,
        freshStart: Bool? = nil
    ) {
        self.freshStart = freshStart
        self.preferences = preferences
        self.schemaVersion = schemaVersion
        self.id = id
        self.version = version
        self.name = name
        self.persona = persona
        self.disciplines = disciplines
        self.level = level
        self.prerequisites = prerequisites
        self.tagline = tagline
        self.summary = summary
        self.goodFit = goodFit
        self.notFor = notFor
        self.research = research
        self.sources = sources
        self.anchor = anchor
        self.event = event
        self.lengthWeeks = lengthWeeks
        self.unit = unit
        self.phases = phases
        self.lightWeeks = lightWeeks
        self.cardio = cardio
        self.strength = strength
        self.sessionCapMinutes = sessionCapMinutes
        self.goals = goals
        self.audience = audience
        self.extraEquipment = extraEquipment
    }
}
