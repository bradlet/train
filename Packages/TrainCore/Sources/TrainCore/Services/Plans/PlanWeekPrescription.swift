//
//  PlanWeekPrescription.swift
//  TrainCore
//
//  A strength plan's week, computed, never copied (#33). A plan card's sets,
//  reps and target for week n come from the preset's base week, the item's
//  progression rule, the phase's strength rule (TRAINING_PLANS.md §7) and
//  any one-week override. The card's stored `targetValue` is the plan's
//  week-0 target (seeded from the athlete's own records), so editing it
//  moves every week. A light week (planned, or the taper's light day) cuts
//  one set and keeps the target: coaches deload by volume, not load
//  (TRAINING_PLAN_RESEARCH.md §2.5). Progression only counts full,
//  non-light weeks, so it freezes through maintenance and light weeks. Steady plans never
//  progress on their own: their nudges do that.
//

import Foundation

/// One plan card's prescription for a week.
public struct PlanPrescription: Equatable {
    public var sets: Int?
    public var reps: Int?
    /// Target in the lift's internal unit, or `nil` for a trend-only lift.
    public var target: Double?
    /// Whether the week is light for this card (one fewer set, same target).
    public var isLight: Bool
    /// Whether the card rests this week.
    public var skipped: Bool
    /// Sets the light week took off (0 when it isn't light, or when the
    /// card was already down to one set).
    public var setsCut: Int = 0
    /// Whether the lift isn't in this week's phase (a custom plan's
    /// phase-scoped lift). Its card waits in the offloaded section
    /// (`PlanPhaseBoard`); pulled in early, it keeps the base sets × reps.
    public var isOutOfPhase: Bool = false

    /// Plan badge text, e.g. "2×5", or `nil` with no sets and reps. A light
    /// week that cut a set says so: "2×5 · −1 set".
    public var summary: String? {
        guard let sets, let reps else { return nil }
        let base = "\(sets)×\(reps)"
        guard isLight, setsCut > 0 else { return base }
        return "\(base) · −\(setsCut) set\(setsCut == 1 ? "" : "s")"
    }

    /// A plan light week's explanation for one card, for recording sheets:
    /// "Your plan's light week: 2 sets instead of 3, same target." `nil`
    /// when the week isn't light.
    public var lightNote: String? {
        guard isLight else { return nil }
        guard setsCut > 0, let sets else { return "Your plan's light week: same target, keep it easy." }
        return "Your plan's light week: \(sets) set\(sets == 1 ? "" : "s") instead of \(sets + setsCut), same target."
    }

    /// A plan light week's explanation for a whole day or the board.
    public static let lightWeekNote = "Your plan's light week: one fewer set on every lift, same targets."

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        sets: Int? = nil,
        reps: Int? = nil,
        target: Double? = nil,
        isLight: Bool,
        skipped: Bool,
        setsCut: Int = 0,
        isOutOfPhase: Bool = false
    ) {
        self.sets = sets
        self.reps = reps
        self.target = target
        self.isLight = isLight
        self.skipped = skipped
        self.setsCut = setsCut
        self.isOutOfPhase = isOutOfPhase
    }
}

/// A one-week override's values, detached from SwiftData.
public struct PlanOverrideValues: Equatable {
    public var sets: Int?
    public var reps: Int?
    public var target: Double?
    public var skipped: Bool

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        sets: Int? = nil,
        reps: Int? = nil,
        target: Double? = nil,
        skipped: Bool
    ) {
        self.sets = sets
        self.reps = reps
        self.target = target
        self.skipped = skipped
    }
}

/// The active strength plan's current week: what every plan card prescribes.
/// Injected as `@Environment(\.strengthPlanWeek)`; `nil` when no strength
/// plan is running this week.
public struct StrengthPlanWeek: Equatable {
    public let planID: UUID
    public let preset: PlanPreset
    /// 0-based plan week.
    public let week: Int
    public let lengthWeeks: Int
    /// Overrides keyed by `"<itemID>#<week>"`.
    public let overrides: [String: PlanOverrideValues]
    /// Whether the plan isn't in one of its weeks (past its end, or in a
    /// gap a nudge left) and is holding the last full week it reached, so
    /// the board stays as the plan left it until the athlete chooses what
    /// comes next. A held week never stamps records.
    public let isHeld: Bool
    /// The plan's start, when it hasn't started yet: the implied "pre"
    /// phase, set only by `phaseWeek`. Until then the plan's new cards wait
    /// in Offloaded and the athlete's own cards stay (`PlanPhaseBoard`).
    public let startsOn: Date?

    /// Builds what a plan prescribes now: its current week; past its end
    /// or in a nudge gap, the last full week it reached (held); `nil`
    /// before it starts or when it has no strength track.
    /// - Parameters:
    ///   - plan: The active plan.
    ///   - overrides: Every override row (filtered to this plan here).
    ///   - now: The current moment.
    public init?(plan: TrainingPlan, overrides: [PlanWeekOverride], now: Date) {
        guard plan.status == .active, plan.disciplines.contains(.strength),
              let preset = plan.preset, preset.strength != nil else { return nil }
        let calendar = plan.calendar
        // A repeated week (#48) prescribes the week it repeats.
        if let replay = calendar.replayedWeek(at: now) {
            self.init(planID: plan.id, preset: preset, week: replay, lengthWeeks: plan.lengthWeeks,
                      overrides: Self.values(overrides.filter { $0.planID == plan.id }))
            return
        }
        switch calendar.position(of: now) {
        case .week(let week):
            self.init(planID: plan.id, preset: preset, week: week, lengthWeeks: plan.lengthWeeks,
                      overrides: Self.values(overrides.filter { $0.planID == plan.id }))
        case .before:
            return nil
        case .gap, .after:
            guard let reached = calendar.lastWeekReached(now: now) else { return nil }
            // A one-week override belongs to its week, never to the hold.
            self.init(planID: plan.id, preset: preset, week: Self.lastFullWeek(atOrBefore: reached, in: preset),
                      lengthWeeks: plan.lengthWeeks, isHeld: true)
        }
    }

    /// The week that places a plan's phase-scoped lifts on the board: this
    /// week; the first week of a plan that hasn't started yet (its
    /// later-phase lifts already wait offloaded, badged with when they
    /// join); or, past its end or in a gap, the last week it reached, so
    /// nothing moves until the athlete chooses. That last case is marked
    /// `isHeld`, so the board stops inviting lifts in for a phase that's over.
    public static func phaseWeek(plan: TrainingPlan, overrides: [PlanWeekOverride], now: Date) -> StrengthPlanWeek? {
        guard plan.status == .active, plan.disciplines.contains(.strength),
              let preset = plan.preset, preset.strength != nil else { return nil }
        let calendar = plan.calendar
        let week: Int
        var held = false
        var startsOn: Date?
        switch calendar.position(of: now) {
        case .week(let current): week = calendar.replayedWeek(inSlot: current) ?? current
        case .gap where calendar.replayedWeek(at: now) != nil: week = calendar.replayedWeek(at: now)!
        case .before:
            week = plan.joinedWeek
            startsOn = calendar.weekStart(calendar.firstWeek)
        case .gap, .after:
            guard let reached = calendar.lastWeekReached(now: now) else { return nil }
            week = reached
            held = true
        }
        return StrengthPlanWeek(planID: plan.id, preset: preset, week: week, lengthWeeks: plan.lengthWeeks,
                                isHeld: held, startsOn: startsOn)
    }

    /// The last full week (not light, full strength rule) at or before a
    /// week: what a finished or stopped plan leaves on the board.
    public static func lastFullWeek(atOrBefore week: Int, in preset: PlanPreset) -> Int {
        (0...max(0, week)).last { w in
            !preset.isLightWeek(w) && preset.strengthRule(for: preset.phase(forWeek: w)?.name) == .full
        } ?? 0
    }

    /// Memberwise, for tests and previews.
    public init(planID: UUID, preset: PlanPreset, week: Int, lengthWeeks: Int,
                overrides: [String: PlanOverrideValues] = [:], isHeld: Bool = false, startsOn: Date? = nil) {
        self.planID = planID
        self.preset = preset
        self.week = week
        self.lengthWeeks = lengthWeeks
        self.overrides = overrides
        self.isHeld = isHeld
        self.startsOn = startsOn
    }

    /// Override rows → values keyed by item and week.
    public static func values(_ rows: [PlanWeekOverride]) -> [String: PlanOverrideValues] {
        Dictionary(rows.map { ("\($0.itemID)#\($0.weekIndex)", PlanOverrideValues(sets: $0.sets, reps: $0.reps, target: $0.target, skipped: $0.skipped)) },
                   uniquingKeysWith: { _, last in last })
    }

    /// Whether the plan progresses on its own (a program, not a steady plan).
    public var isProgram: Bool { !preset.isSteady }

    /// Whether the plan hasn't started yet (the implied "pre" phase).
    public var isBeforeStart: Bool { startsOn != nil }

    /// This week's phase.
    public var phase: PlanPhase? { preset.phase(forWeek: week) }

    /// This week's phase as an index into `preset.phases` (how
    /// phase-scoped lifts name it).
    public var phaseIndex: Int? { preset.phaseIndex(forWeek: week) }

    /// This week's strength rule.
    public var rule: PhaseStrengthRule { preset.strengthRule(for: phase?.name) }

    /// Whether the plan makes this whole week light (a planned cutback week).
    public var isLightWeek: Bool { isProgram && !isHeld && preset.isLightWeek(week) }

    /// Header text, e.g. "Week 3 of 8 · Build" (steady: "Base Season").
    public var headline: String {
        guard isProgram else { return preset.name }
        let phaseName = phase.map { " · \($0.name.displayName)" } ?? ""
        return "Week \(week + 1) of \(lengthWeeks)\(phaseName)"
    }

    /// Whether a card belongs to this plan.
    public func owns(_ card: StrengthExercise) -> Bool {
        card.planID == planID && card.planItemID != nil
    }

    /// A plan card's prescription this week, or `nil` for a card outside the plan.
    /// - Parameters:
    ///   - card: The board card.
    ///   - metric: Its lift's metric.
    ///   - lowerBody: Whether the lift loads the legs (bigger steps).
    ///   - useMetricUnits: Whether the athlete uses kg.
    public func prescription(for card: StrengthExercise, metric: LiftMetric, lowerBody: Bool, useMetricUnits: Bool) -> PlanPrescription? {
        guard owns(card), let item = preset.strength?.base.first(where: { $0.id == card.planItemID }) else { return nil }
        let step = StrengthTargets.step(metric: metric, lowerBody: lowerBody, useMetricUnits: useMetricUnits)
        return Self.prescription(
            item: item, preset: preset, week: week, base: card.targetValue,
            sets: card.plannedSets ?? item.sets, reps: card.plannedReps ?? item.reps,
            step: step, metric: metric, useMetricUnits: useMetricUnits,
            override: overrides["\(item.id)#\(week)"]
        )
    }

    /// When a plan card that isn't in this week's phase joins: "Joins wk 5 ·
    /// Build" (the next phase it runs in), "Not in the rest of the plan",
    /// or `nil` for a card in this phase or outside the plan.
    /// Before the plan starts, a waiting card in its first phase says
    /// when: "Starts Jan 11".
    public func joinsLabel(for card: StrengthExercise) -> String? {
        guard owns(card), let item = preset.strength?.base.first(where: { $0.id == card.planItemID }),
              let current = phaseIndex else { return nil }
        if let startsOn, item.runs(inPhase: current) {
            return card.isOffloaded ? "Starts \(Self.dayFormatter.string(from: startsOn))" : nil
        }
        guard !item.runs(inPhase: current) else { return nil }
        guard let next = preset.phases.indices.first(where: { $0 > current && item.runs(inPhase: $0) }) else {
            return "Not in the rest of the plan"
        }
        let phase = preset.phases[next]
        return "Joins wk \(phase.from) · \(phase.name.displayName)"
    }

    /// The athlete's own card that this plan replaces once it starts:
    /// "Until Jan 11", or `nil` for any other card.
    public func retiresLabel(for card: StrengthExercise) -> String? {
        guard let startsOn, card.retiresWithPlanID == planID else { return nil }
        return "Until \(Self.dayFormatter.string(from: startsOn))"
    }

    /// Cached formatter for start dates, e.g. "Jan 11".
    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMM d")
        return f
    }()

    /// The pure rule: base (or the phase's sets × reps) + progression +
    /// phase rule + light week (one fewer set) + override.
    /// - Parameters:
    ///   - item: The preset item.
    ///   - preset: Its preset.
    ///   - week: 0-based plan week.
    ///   - base: The week-0 target, or `nil` for trend-only.
    ///   - sets: Base sets (the card's, which the athlete may have edited).
    ///   - reps: Base reps.
    ///   - step: One stepper step in the lift's internal unit.
    ///   - metric: The lift's metric.
    ///   - useMetricUnits: Whether the athlete uses kg.
    ///   - override: A one-week override, if any.
    public static func prescription(
        item: PresetStrengthItem,
        preset: PlanPreset,
        week: Int,
        base: Double?,
        sets: Int?,
        reps: Int?,
        step: Double,
        metric: LiftMetric,
        useMetricUnits: Bool,
        override: PlanOverrideValues?
    ) -> PlanPrescription {
        let rule = preset.isSteady ? .full : preset.strengthRule(for: preset.phase(forWeek: week)?.name)
        let progressed = preset.isSteady ? 0 : progressedWeeks(before: week, in: preset)
        // A phase's sets × reps beat the base (the card's copy of it).
        let phaseIndex = preset.isSteady ? nil : preset.phaseIndex(forWeek: week)
        let change = item.change(inPhase: phaseIndex)
        let baseReps = change?.reps ?? reps
        var result = PlanPrescription(sets: change?.sets ?? sets, reps: baseReps, target: base, isLight: false, skipped: false)
        result.isOutOfPhase = !item.runs(inPhase: phaseIndex)

        if item.progression?.kind == .wave {
            let length = max(1, item.progression?.steps ?? 3)
            result.reps = baseReps.map { $0 + progressed % length }
        }
        let offset = progressionOffset(item: item, preset: preset, week: week, step: step)
        result.target = base.map { $0 + offset }

        switch rule {
        case .full:
            break
        case .maintain:
            result.sets = result.sets.map { max(1, $0 - 1) }
        case .lightOnce:
            let firstDay = preset.strength?.base.map(\.day).min()
            if item.day == firstDay { result.isLight = true } else { result.skipped = true }
        case .primerOnly:
            if item.primer == true { result.isLight = true } else { result.skipped = true }
        case .off:
            result.skipped = true
        }
        if !preset.isSteady && preset.isLightWeek(week) { result.isLight = true }
        if result.isLight, let planned = result.sets {
            // Deload by volume: one fewer set, same target (§2.5).
            let cut = max(1, planned - 1)
            result.setsCut = planned - cut
            result.sets = cut
        }

        if let override {
            if override.sets != nil { result.setsCut = 0 }
            result.sets = override.sets ?? result.sets
            result.reps = override.reps ?? result.reps
            result.target = override.target ?? result.target
            // An override only ever adds a skip: a this-week sets × reps edit
            // must not bring back a lift its phase rests.
            if override.skipped { result.skipped = true }
        }
        return result
    }

    /// How far a week's target sits above the week-0 base, before any light
    /// or phase adjustment: whole steps earned by the item's progression.
    /// Replacing a lift solves `base = value − offset` with this same rule.
    /// - Parameters:
    ///   - item: The preset item.
    ///   - preset: Its preset.
    ///   - week: 0-based plan week.
    ///   - step: One stepper step in the lift's internal unit.
    public static func progressionOffset(item: PresetStrengthItem, preset: PlanPreset, week: Int, step: Double) -> Double {
        let progressed = preset.isSteady ? 0 : progressedWeeks(before: week, in: preset)
        switch item.progression?.kind ?? .hold {
        case .hold:
            return 0
        case .stepEvery:
            return step * Double(progressed / max(1, item.progression?.weeks ?? 1))
        case .wave:
            return step * Double(progressed / max(1, item.progression?.steps ?? 3))
        }
    }

    /// The week-0 target that makes plan week `week` ask for `value`
    /// (before any light-week trim): `value` less the progression earned
    /// by then, never below zero. Joining a plan mid-way and replacing a
    /// lift both start the athlete on their own last value this way.
    /// - Parameters:
    ///   - value: What the week should ask for, in the lift's internal unit.
    ///   - card: The plan card.
    ///   - preset: The applied preset.
    ///   - week: 0-based plan week.
    ///   - metric: The lift's metric.
    ///   - useMetricUnits: Whether the athlete uses kg.
    /// - Returns: The base, or `value` unchanged for a card the preset doesn't list.
    public static func baseTarget(
        asking value: Double,
        for card: StrengthExercise,
        preset: PlanPreset,
        week: Int,
        metric: LiftMetric,
        useMetricUnits: Bool
    ) -> Double {
        guard let item = preset.strength?.base.first(where: { $0.id == card.planItemID }) else { return value }
        let lowerBody = PlacementRules.isLowerBody(card, groups: [:], library: MuscleBalance.bundledLibraryByID)
        let step = StrengthTargets.step(metric: metric, lowerBody: lowerBody, useMetricUnits: useMetricUnits)
        return max(0, value - progressionOffset(item: item, preset: preset, week: week, step: step))
    }

    /// How many weeks before `week` count toward progression: full-rule,
    /// non-light weeks.
    public static func progressedWeeks(before week: Int, in preset: PlanPreset) -> Int {
        (0..<max(0, week)).filter { w in
            !preset.isLightWeek(w) && preset.strengthRule(for: preset.phase(forWeek: w)?.name) == .full
        }.count
    }

    /// Stamps a record with this plan week when it was logged from a plan card.
    public func stamp(_ record: StrengthRecord, slot: StrengthExercise?) {
        guard !isHeld, let slot, owns(slot) else { return }
        record.planID = planID
        record.planWeekIndex = week
    }
}

extension StrengthPlanWeek {
    /// A plan card's prescription with the lift resolved from the bundled
    /// library (lower body by pattern, then muscle).
    public func prescription(for card: StrengthExercise, metric: LiftMetric, useMetricUnits: Bool) -> PlanPrescription? {
        let lowerBody = PlacementRules.isLowerBody(card, groups: [:], library: MuscleBalance.bundledLibraryByID)
        return prescription(for: card, metric: metric, lowerBody: lowerBody, useMetricUnits: useMetricUnits)
    }
}

extension StrengthExercise {
    /// The card's plan badge this week: the plan's computed sets × reps for
    /// a plan card ("Off this week" when it rests), else its own plan.
    /// A lift tracked by time or distance never shows sets × reps (its
    /// target pill is its plan), so it gets only "Off this week".
    /// - Parameters:
    ///   - planWeek: The active strength plan's week, if any.
    ///   - metric: What the card records (a group card's up-next member).
    public func weekSummary(_ planWeek: StrengthPlanWeek?, metric: LiftMetric = .weight) -> String? {
        let usesSetsAndReps = StrengthPlanDraft.usesSetsAndReps(metric)
        guard let planned = planWeek?.prescription(for: self, metric: .weight, lowerBody: false, useMetricUnits: false) else {
            return usesSetsAndReps ? plannedSummary : nil
        }
        if planned.skipped { return "Off this week" }
        return usesSetsAndReps ? planned.summary : nil
    }

    /// Whether the active plan makes this card light this week (a light
    /// week, or the taper's light day): its badges turn teal with a leaf.
    /// - Parameter planWeek: The active strength plan's week, if any.
    public func isLight(in planWeek: StrengthPlanWeek?) -> Bool {
        guard let planned = planWeek?.prescription(for: self, metric: .weight, lowerBody: false, useMetricUnits: false) else { return false }
        return planned.isLight && !planned.skipped
    }
}
