//
//  PlanCatalog.swift
//  TrainCore
//
//  Loads the bundled training-plan presets (`plan-*.json` in the app
//  bundle) and filters them for the library, and validates their structure
//  (`PresetValidator`). Decoding is split from bundle access so tests can
//  feed fixtures.
//

import Foundation

/// The bundled preset library.
public enum PlanCatalog {

    /// Every bundled preset, sorted by category, level and name. Files that
    /// fail to decode are skipped (and caught by the validator tests).
    public static let bundled: [PlanPreset] = load(from: .module)

    /// Loads every `plan-*.json` preset from a bundle.
    /// - Parameter bundle: The bundle to search.
    public static func load(from bundle: Bundle) -> [PlanPreset] {
        let urls = (bundle.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("plan-") }
        return sorted(urls.compactMap { url in
            (try? Data(contentsOf: url)).flatMap { try? decode($0) }
        })
    }

    /// Decodes one preset file.
    /// - Parameter data: The JSON.
    public static func decode(_ data: Data) throws -> PlanPreset {
        try JSONDecoder().decode(PlanPreset.self, from: data)
    }

    /// Presets in library order: category, then level, then name.
    public static func sorted(_ presets: [PlanPreset]) -> [PlanPreset] {
        presets.sorted {
            let categories = PlanCategory.allCases
            if $0.category != $1.category { return categories.firstIndex(of: $0.category)! < categories.firstIndex(of: $1.category)! }
            if $0.level != $1.level { return $0.level < $1.level }
            return $0.name < $1.name
        }
    }

    /// The presets a library filter shows.
    /// - Parameters:
    ///   - presets: All presets.
    ///   - categories: Categories to show; empty shows all.
    ///   - level: A level to show, or `nil` for all.
    ///   - raceOnly: Show only race-prep plans (`isEventPlan`).
    public static func filter(_ presets: [PlanPreset], categories: Set<PlanCategory>, level: PlanLevel?, raceOnly: Bool = false) -> [PlanPreset] {
        presets.filter {
            (categories.isEmpty || categories.contains($0.category)) && (level == nil || $0.level == level)
                && (!raceOnly || $0.isEventPlan)
        }
    }

    /// The categories a Plan segment opens the library on: its own
    /// discipline plus hybrids.
    public static func categories(for discipline: PlanDiscipline) -> Set<PlanCategory> {
        discipline == .cardio ? [.endurance, .hybrid] : [.strength, .hybrid]
    }

    /// The preset with an id.
    public static func preset(id: String, in presets: [PlanPreset] = bundled) -> PlanPreset? {
        presets.first { $0.id == id }
    }
}

/// Structural checks for a preset. Content quality (volume ramps, taper,
/// easy share) is `PresetHallmarks`' job.
public enum PresetValidator {

    /// What a preset is checked as.
    public enum Mode {
        /// A bundled preset: promo copy, persona and prerequisites required,
        /// lifts and groups from the bundled catalog.
        case bundled
        /// The athlete's own plan: only the structure has to hold, and a
        /// lift or group the catalog doesn't know is fine when it is named.
        case custom
    }

    /// Every problem found in a preset; empty when it's valid.
    /// - Parameters:
    ///   - preset: The preset to check.
    ///   - libraryIDs: Bundled library ids.
    ///   - groupIDs: Bundled movement-group ids.
    ///   - mode: Bundled (the default) or the athlete's own.
    public static func problems(_ preset: PlanPreset, libraryIDs: Set<String>, groupIDs: Set<String>, mode: Mode = .bundled) -> [String] {
        var problems: [String] = []
        if preset.schemaVersion != PlanPreset.currentSchemaVersion { problems.append("unsupported schemaVersion \(preset.schemaVersion)") }
        if preset.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { problems.append("no name") }
        problems += structureProblems(preset, libraryIDs: libraryIDs, groupIDs: groupIDs, mode: mode)
        guard mode == .bundled else { return problems }
        if preset.prerequisites.isEmpty { problems.append("no prerequisites") }
        if preset.tagline.isEmpty || preset.summary.isEmpty { problems.append("missing promo copy") }
        if preset.personaLine == nil { problems.append("no persona line") }
        return problems
    }

    /// The structural checks shared by bundled and custom plans.
    private static func structureProblems(_ preset: PlanPreset, libraryIDs: Set<String>, groupIDs: Set<String>, mode: Mode) -> [String] {
        var problems: [String] = []
        if preset.disciplines.isEmpty { problems.append("no disciplines") }
        if preset.disciplines.contains(.cardio) != (preset.cardio != nil) { problems.append("cardio track doesn't match disciplines") }
        if preset.disciplines.contains(.strength) != (preset.strength != nil) { problems.append("strength track doesn't match disciplines") }
        if let unit = preset.unit, unit != "mi", unit != "km" { problems.append("unknown unit \(unit)") }
        if preset.anchor == .race && preset.isSteady { problems.append("a steady plan can't be race-anchored") }
        problems += eventProblems(preset, mode: mode)
        problems += goalProblems(preset, mode: mode)
        problems += audienceProblems(preset)

        problems += phaseProblems(preset)
        problems += cardioProblems(preset)
        problems += strengthProblems(preset, libraryIDs: libraryIDs, groupIDs: groupIDs, mode: mode)
        return problems
    }

    /// A bundled preset names at least one goal; `.race` is a goal exactly
    /// when the plan is race-anchored, for bundled and custom plans alike.
    static func goalProblems(_ preset: PlanPreset, mode: Mode) -> [String] {
        guard let goals = preset.goals, !goals.isEmpty else {
            return mode == .bundled ? ["no goals"] : []
        }
        var problems: [String] = []
        if goals.contains(.race) && !preset.isEventPlan { problems.append("only a race-anchored plan has the race goal") }
        if preset.isEventPlan && !goals.contains(.race) { problems.append("a race plan needs the race goal") }
        if Set(goals).count != goals.count { problems.append("a goal is listed twice") }
        return problems
    }

    /// Audience tags are listed once each. (A focus outside its group can't
    /// decode, so it never gets this far.)
    static func audienceProblems(_ preset: PlanPreset) -> [String] {
        let tags = preset.audience ?? []
        return Set(tags).count == tags.count ? [] : ["an audience is listed twice"]
    }

    /// How far a race session's distance may sit from its event's.
    static let eventDistanceTolerance = 0.02

    /// A bundled race plan names its event; an event needs a race anchor;
    /// the final week's race is the event's distance.
    private static func eventProblems(_ preset: PlanPreset, mode: Mode) -> [String] {
        guard let event = preset.event else {
            return mode == .bundled && preset.isEventPlan ? ["a race plan needs an event"] : []
        }
        guard preset.isEventPlan else { return ["an event needs a race anchor"] }
        guard !preset.isSteady, preset.cardio != nil else { return [] }
        let race = preset.cardioSessions(forWeek: preset.lengthWeeks - 1).last { $0.type == ExerciseType.race.rawValue }
        guard let miles = race?.distance.map({ $0 * preset.milesPerUnit }) else {
            return ["the final week has no \(event.displayName) race"]
        }
        if abs(miles - event.raceMiles) / event.raceMiles > eventDistanceTolerance {
            return ["the race is \(miles) mi, not a \(event.displayName)"]
        }
        return []
    }

    /// Whether phases run contiguously from week 1 to the plan's last week.
    public static func phasesCover(_ phases: [PlanPhase], lengthWeeks: Int) -> Bool {
        guard !phases.isEmpty else { return false }
        var next = 1
        for phase in phases {
            guard phase.weeks.count == 2, phase.from == next, phase.from <= phase.to else { return false }
            next = phase.to + 1
        }
        return next == lengthWeeks + 1
    }

    private static func phaseProblems(_ preset: PlanPreset) -> [String] {
        guard !preset.phases.isEmpty else { return ["no phases"] }
        if preset.isSteady { return preset.phases.count == 1 ? [] : ["a steady plan has one phase"] }
        var problems: [String] = []
        var next = 1
        for phase in preset.phases {
            if phase.weeks.count != 2 || phase.from > phase.to { problems.append("phase \(phase.name.rawValue) has a bad range") }
            if phase.from != next { problems.append("phases leave a gap or overlap at week \(next)") }
            next = phase.to + 1
        }
        if next != preset.lengthWeeks + 1 { problems.append("phases don't cover \(preset.lengthWeeks) weeks") }
        for week in preset.lightWeeks ?? [] where !(1...preset.lengthWeeks).contains(week) {
            problems.append("light week \(week) is outside the plan")
        }
        return problems
    }

    private static func cardioProblems(_ preset: PlanPreset) -> [String] {
        guard let cardio = preset.cardio else { return [] }
        var problems: [String] = []
        let numbers = cardio.weeks.map(\.week)
        if preset.isSteady {
            if numbers != Array(1...max(1, numbers.count)) || numbers.isEmpty { problems.append("steady cardio weeks must be numbered 1…n") }
        } else if numbers != Array(1...max(1, preset.lengthWeeks)) {
            problems.append("cardio weeks must be numbered 1…\(preset.lengthWeeks)")
        }
        for week in cardio.weeks {
            for session in week.sessions {
                let label = "week \(week.week) day \(session.day)"
                if !(0...6).contains(session.day) { problems.append("\(label): day out of range") }
                if ExerciseType(rawValue: session.type) == nil { problems.append("\(label): unknown type \(session.type)") }
                if (session.distance ?? 0) <= 0 && (session.duration ?? 0) <= 0 { problems.append("\(label): no distance or duration") }
            }
        }
        return problems
    }

    /// A phase-scoped item names real phases, runs in at least one, and
    /// pairs sets with reps; a steady plan has no phases to scope to.
    private static func phaseScopeProblems(_ item: PresetStrengthItem, preset: PlanPreset) -> [String] {
        let changes = item.phaseChanges ?? []
        guard item.phases != nil || !changes.isEmpty else { return [] }
        if preset.isSteady { return ["\(item.id): a repeating plan has no phases to change"] }
        var problems: [String] = []
        let indices = preset.phases.indices
        if let phases = item.phases {
            if phases.isEmpty { problems.append("\(item.id): runs in no phase") }
            if phases.contains(where: { !indices.contains($0) }) { problems.append("\(item.id): names a phase the plan doesn't have") }
        }
        for change in changes {
            if !indices.contains(change.phase) { problems.append("\(item.id): changes a phase the plan doesn't have") }
            if (change.sets == nil) != (change.reps == nil) { problems.append("\(item.id): a phase's sets and reps go together") }
        }
        if Set(changes.map(\.phase)).count != changes.count { problems.append("\(item.id): changes a phase twice") }
        return problems
    }

    private static func strengthProblems(_ preset: PlanPreset, libraryIDs: Set<String>, groupIDs: Set<String>, mode: Mode) -> [String] {
        guard let strength = preset.strength else { return [] }
        var problems: [String] = []
        if strength.base.isEmpty { problems.append("empty strength base week") }
        if Set(strength.base.map(\.id)).count != strength.base.count { problems.append("duplicate strength item ids") }
        for item in strength.base {
            if !(0...6).contains(item.day) { problems.append("\(item.id): day out of range") }
            let named = mode == .custom && !(item.name ?? "").trimmingCharacters(in: .whitespaces).isEmpty
            switch (item.lift, item.group) {
            case (let lift?, nil): if !libraryIDs.contains(lift) && !named { problems.append("\(item.id): unknown lift \(lift)") }
            case (nil, let group?): if !groupIDs.contains(group) && !named { problems.append("\(item.id): unknown group \(group)") }
            case (nil, nil) where named: break
            default: problems.append("\(item.id): needs exactly one of lift or group")
            }
            if (item.sets == nil) != (item.reps == nil) { problems.append("\(item.id): sets and reps go together") }
            problems += phaseScopeProblems(item, preset: preset)
        }
        for key in (strength.phaseRules ?? [:]).keys where PlanPhaseName(rawValue: key) == nil {
            problems.append("unknown phase rule \(key)")
        }
        return problems
    }
}
