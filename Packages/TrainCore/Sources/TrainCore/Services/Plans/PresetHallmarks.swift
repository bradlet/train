//
//  PresetHallmarks.swift
//  TrainCore
//
//  The research behind the plans (docs/research/TRAINING_PLAN_RESEARCH.md
//  §4) as checkable rules. Every bundled preset must pass them; thresholds
//  are per level because presets target one level and are never scaled.
//  Pure.
//

import Foundation

/// One broken hallmark.
public struct HallmarkViolation: Equatable, CustomStringConvertible {
    /// The rule id from the research doc, e.g. "H1".
    public let rule: String
    public let message: String
    /// Whether the rule only advises (its evidence is extrapolated), so a
    /// built-in may still ship with it; a hard rule blocks a built-in.
    public let isAdvisory: Bool

    public var description: String { "\(rule): \(message)" }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        rule: String,
        message: String,
        isAdvisory: Bool = false
    ) {
        self.rule = rule
        self.message = message
        self.isAdvisory = isAdvisory
    }
}

public enum PresetHallmarks {

    // MARK: Thresholds (research §4)

    /// H1: largest week-over-week volume increase vs the higher of the previous two weeks.
    public static func maxRamp(_ level: PlanLevel) -> Double {
        level == .foundational ? 0.20 : 0.25
    }

    /// H2: most consecutive building weeks before a light week or the taper.
    public static func maxBuildRun(_ level: PlanLevel) -> Int {
        switch level {
        case .foundational: return 3
        case .building: return 4
        case .challenging: return 5
        }
    }

    /// H3: a light week's volume as a share of the week before, at most.
    public static let lightWeekShare = 0.9

    /// H4: the taper's average volume as a share of the peak week (race week counted without the race).
    public static let taperShare = 0.30...0.75

    /// H5: the long run's largest share of its week's distance.
    public static func maxLongRunShare(_ level: PlanLevel) -> Double {
        switch level {
        case .foundational: return 0.50
        case .building: return 0.35
        case .challenging: return 0.30
        }
    }

    /// H6: most ⚡ key sessions in a week.
    public static func maxKeySessions(_ level: PlanLevel) -> Int {
        level == .foundational ? 2 : 3
    }

    /// H9: fewest lift days a week in a plan with strength.
    public static let minLiftDays = 2

    /// H11: fewest direct weekly sets per region (push, pull, quads,
    /// posterior) in a building or challenging plan with strength (§2.6).
    public static let minRegionSets = 4

    /// H11: the regions every building-or-harder strength week must load.
    public static let requiredRegions: [BodyRegion] = [.push, .pull, .legsFront, .legsBack]

    /// H12: weekly pressing sets at which a shoulder-health item is advised (§3.6).
    public static let pressingSetsForShoulderHealth = 6

    /// H12: library lifts that count as shoulder-health work (external
    /// rotation, scapular and rear-delt work).
    public static let shoulderHealthLifts: Set<String> = [
        "face-pull", "band-external-rotation", "rear-delt-fly", "y-t-w-raise", "band-pull-apart",
    ]

    /// Minutes of time-only sessions counted as one mile of volume (lint only).
    public static let minutesPerMile = 10.0

    // MARK: Checks

    /// Every hallmark a preset breaks; empty when it passes.
    /// - Parameters:
    ///   - preset: The preset.
    ///   - groups: Movement groups by id, for lower-body checks.
    ///   - library: Library entries by id, for lower-body checks.
    public static func violations(_ preset: PlanPreset, groups: [String: MovementGroup], library: [String: LibraryExercise]) -> [HallmarkViolation] {
        cardioViolations(preset) + strengthViolations(preset, groups: groups, library: library)
    }

    /// A week's lint volume: miles plus time-only minutes at a nominal pace.
    public static func volume(_ preset: PlanPreset, week: Int, excludingRace: Bool = false) -> Double {
        let sessions = preset.cardioSessions(forWeek: week).filter { !(excludingRace && $0.type == ExerciseType.race.rawValue) }
        return sessions.reduce(0) { total, session in
            if let distance = session.distance { return total + distance * preset.milesPerUnit }
            return total + (session.duration ?? 0) / minutesPerMile
        }
    }

    /// Whether a week is in the taper or race phase.
    public static func isTaper(_ preset: PlanPreset, week: Int) -> Bool {
        guard let phase = preset.phase(forWeek: week)?.name else { return false }
        return phase == .taper || phase == .race
    }

    private static func weekCount(_ preset: PlanPreset) -> Int {
        preset.isSteady ? (preset.cardio?.weeks.count ?? 1) : preset.lengthWeeks
    }

    private static func cardioViolations(_ preset: PlanPreset) -> [HallmarkViolation] {
        guard preset.cardio != nil else { return [] }
        var found: [HallmarkViolation] = []
        let weeks = weekCount(preset)
        let level = preset.level

        if !preset.isSteady {
            // H1: ramp.
            for week in 1..<max(1, weeks) where !isTaper(preset, week: week) {
                let previous = max(volume(preset, week: week - 1), week >= 2 ? volume(preset, week: week - 2) : 0)
                let current = volume(preset, week: week)
                guard previous > 0 else { continue }
                let ramp = current / previous - 1
                if ramp > maxRamp(level) + 1e-9 {
                    found.append(HallmarkViolation(rule: "H1", message: "week \(week + 1) grows \(Int((ramp * 100).rounded()))% (max \(Int(maxRamp(level) * 100))%)"))
                }
            }
            // H3: light weeks are lighter.
            for light in preset.lightWeeks ?? [] where light >= 2 {
                let week = light - 1
                if volume(preset, week: week) > lightWeekShare * volume(preset, week: week - 1) + 1e-9 {
                    found.append(HallmarkViolation(rule: "H3", message: "light week \(light) isn't lighter than week \(light - 1)"))
                }
            }
            // H4: taper.
            if preset.anchor == .race {
                found += taperViolations(preset)
            }
        }

        for week in 0..<weeks {
            let sessions = preset.cardioSessions(forWeek: week)
            // H5: long-run share.
            if !isTaper(preset, week: week) {
                let distance = sessions.compactMap(\.distance).reduce(0, +)
                if distance > 0, let long = sessions.filter({ $0.type == ExerciseType.longRun.rawValue }).compactMap(\.distance).max() {
                    let share = long / distance
                    if share > maxLongRunShare(level) + 1e-9 {
                        found.append(HallmarkViolation(rule: "H5", message: "week \(week + 1) long run is \(Int((share * 100).rounded()))% of the week (max \(Int(maxLongRunShare(level) * 100))%)"))
                    }
                }
            }
            // H6: key sessions.
            let keys = sessions.filter { $0.key == true }.count
            if keys > maxKeySessions(level) {
                found.append(HallmarkViolation(rule: "H6", message: "week \(week + 1) has \(keys) key sessions (max \(maxKeySessions(level)))"))
            }
            if sessions.count >= 3 && keys == sessions.count {
                found.append(HallmarkViolation(rule: "H6", message: "week \(week + 1) has no easy session"))
            }
        }
        // H2: cutbacks (cardio-led programs).
        found += buildRunViolations(preset)
        return found
    }

    private static func taperViolations(_ preset: PlanPreset) -> [HallmarkViolation] {
        let weeks = preset.lengthWeeks
        let taperWeeks = (0..<weeks).filter { isTaper(preset, week: $0) }
        guard let last = taperWeeks.last, last == weeks - 1 else {
            return [HallmarkViolation(rule: "H4", message: "race plan doesn't end in a taper")]
        }
        var found: [HallmarkViolation] = []
        let raceMiles = (preset.cardioSessions(forWeek: weeks - 1).last { $0.type == ExerciseType.race.rawValue }?.distance ?? 0) * preset.milesPerUnit
        let needed = raceMiles > 20 ? 2 : 1
        if taperWeeks.count < needed {
            found.append(HallmarkViolation(rule: "H4", message: "taper is \(taperWeeks.count) week(s); \(needed) needed for this distance"))
        }
        let peak = (0..<weeks).filter { !isTaper(preset, week: $0) }.map { volume(preset, week: $0) }.max() ?? 0
        if peak > 0 {
            let average = taperWeeks.map { volume(preset, week: $0, excludingRace: true) }.reduce(0, +) / Double(taperWeeks.count)
            let share = average / peak
            if !taperShare.contains(share) {
                found.append(HallmarkViolation(rule: "H4", message: "taper averages \(Int((share * 100).rounded()))% of the peak week (want \(Int(taperShare.lowerBound * 100))–\(Int(taperShare.upperBound * 100))%)"))
            }
        }
        return found
    }

    private static func buildRunViolations(_ preset: PlanPreset) -> [HallmarkViolation] {
        guard !preset.isSteady else { return [] }
        var run = 0
        var longest = 0
        for week in 0..<preset.lengthWeeks {
            if preset.isLightWeek(week) || isTaper(preset, week: week) {
                run = 0
            } else {
                run += 1
                longest = max(longest, run)
            }
        }
        guard longest > maxBuildRun(preset.level) else { return [] }
        return [HallmarkViolation(rule: "H2", message: "\(longest) building weeks in a row (max \(maxBuildRun(preset.level)) before a light week)")]
    }

    private static func strengthViolations(_ preset: PlanPreset, groups: [String: MovementGroup], library: [String: LibraryExercise]) -> [HallmarkViolation] {
        guard let strength = preset.strength else { return [] }
        var found: [HallmarkViolation] = []
        // H2 for strength-only programs (cardio ones were checked above).
        if preset.cardio == nil { found += buildRunViolations(preset) }
        // H7: maintenance at peak and after, when there's cardio too.
        if preset.cardio != nil {
            for phase in preset.phases where [.peak, .taper, .race].contains(phase.name) {
                if preset.strengthRule(for: phase.name) == .full {
                    found.append(HallmarkViolation(rule: "H7", message: "strength stays full in the \(phase.name.rawValue) phase"))
                }
            }
        }
        // H8: no lower-body lane the day before a key session.
        if preset.cardio != nil {
            let lowerDays = Set(strength.base.filter { item in
                PlacementRules.isLowerBody(StrengthExercise(name: item.id, libraryExerciseID: item.lift, groupID: item.group), groups: groups, library: library)
            }.map(\.day))
            for week in 0..<weekCount(preset) {
                let rule = preset.isSteady ? PhaseStrengthRule.full : preset.strengthRule(for: preset.phase(forWeek: week)?.name)
                guard rule == .full || rule == .maintain else { continue }
                for session in preset.cardioSessions(forWeek: week) where session.key == true {
                    let dayBefore = (session.day + 6) % 7
                    // The week repeats, so legs on the last day sit before a key first day.
                    if lowerDays.contains(dayBefore) {
                        found.append(HallmarkViolation(rule: "H8", message: "week \(week + 1): legs on day \(dayBefore) before a key session"))
                    }
                }
            }
        }
        // H9: at least two lift days.
        if Set(strength.base.map(\.day)).count < minLiftDays {
            found.append(HallmarkViolation(rule: "H9", message: "only \(Set(strength.base.map(\.day)).count) lift day(s) a week"))
        }
        // H10: sets × reps on every item planned in sets × reps. Time and
        // distance lifts plan a target instead, so they're exempt.
        for item in strength.base where usesSetsAndReps(item, groups: groups, library: library) {
            let valid = (item.sets ?? 0) >= 1 && (1...20).contains(item.reps ?? 0)
            if !valid {
                found.append(HallmarkViolation(rule: "H10", message: "\(item.id) needs sets × reps (reps 1–20)"))
            }
        }
        // H11: enough weekly sets per region in a building-or-harder plan.
        // Race-prep hybrids are exempt: there, lifting supports the race (§3.3–3.4).
        if preset.level >= .building && !(preset.isEventPlan && preset.cardio != nil) {
            let sets = regionSets(strength, groups: groups, library: library)
            for region in requiredRegions where sets[region, default: 0] < minRegionSets {
                found.append(HallmarkViolation(rule: "H11", message: "\(region.rawValue): \(sets[region, default: 0]) sets a week (min \(minRegionSets))"))
            }
        }
        // H12 (advisory): plenty of pressing and no shoulder-health work.
        let pressing = strength.base.reduce(0) { total, item in
            let pattern = item.group.flatMap { groups[$0]?.pattern } ?? item.lift.flatMap { library[$0]?.pattern }
            return [.horizontalPush, .verticalPush].contains(pattern) ? total + (item.sets ?? 0) : total
        }
        let hasShoulderHealth = strength.base.contains { item in
            item.lift.map(shoulderHealthLifts.contains) == true
                || item.group.flatMap { groups[$0] }?.members.contains { shoulderHealthLifts.contains($0.libraryID) } == true
        }
        if pressing >= pressingSetsForShoulderHealth && !hasShoulderHealth {
            found.append(HallmarkViolation(rule: "H12", message: "\(pressing) pressing sets a week and no shoulder-health item (face pull, external rotation, rear-delt fly…)", isAdvisory: true))
        }
        // H13: every lift day fits the plan's time budget.
        if let cap = preset.sessionCapMinutes {
            for (day, minutes) in SessionTimeEstimate.byDay(strength).sorted(by: { $0.key < $1.key }) where minutes > Double(cap) + 1e-9 {
                found.append(HallmarkViolation(rule: "H13", message: "day \(day): about \(Int(minutes.rounded())) min of lifting (cap \(cap))"))
            }
        }
        return found
    }

    /// Whether an item is planned in sets × reps: anything but a time or
    /// distance lift (for a group, unless every member is one).
    private static func usesSetsAndReps(_ item: PresetStrengthItem, groups: [String: MovementGroup], library: [String: LibraryExercise]) -> Bool {
        let targetOnly: Set<LiftMetric> = [.time, .distance]
        if let metric = item.metric { return !targetOnly.contains(metric) }
        if let lift = item.lift, let entry = library[lift] { return !targetOnly.contains(entry.primaryMetric) }
        if let group = item.group.flatMap({ groups[$0] }), !group.members.isEmpty {
            return !group.members.allSatisfy { targetOnly.contains($0.primaryMetric) }
        }
        return true
    }

    /// Direct weekly sets per region in the base week (H11). An item that
    /// loads two regions (single-leg work) counts toward both, and a power
    /// lift (a clean or snatch pull from the floor) also counts as pulling.
    /// - Parameters:
    ///   - strength: The strength track.
    ///   - groups: Movement groups by id.
    ///   - library: Library entries by id.
    public static func regionSets(_ strength: PresetStrength, groups: [String: MovementGroup], library: [String: LibraryExercise]) -> [BodyRegion: Int] {
        strength.base.reduce(into: [:]) { totals, item in
            let card = StrengthExercise(name: item.id, libraryExerciseID: item.lift, groupID: item.group)
            if let raw = item.muscleGroup, let muscle = MuscleGroup(rawValue: raw) { card.muscleGroup = muscle }
            var regions = MuscleBalance.regions(for: card, groups: groups, library: library)
            let pattern = item.group.flatMap { groups[$0]?.pattern } ?? item.lift.flatMap { library[$0]?.pattern }
            if pattern == .power { regions.insert(.pull) }
            for region in regions {
                totals[region, default: 0] += item.sets ?? 0
            }
        }
    }
}
