//
//  PlanCatalog.swift
//  Train
//
//  Loads the bundled training-plan presets (`plan-*.json` in the app
//  bundle) and filters them for the library, and validates their structure
//  (`PresetValidator`). Decoding is split from bundle access so tests can
//  feed fixtures.
//

import Foundation

/// The bundled preset library.
enum PlanCatalog {

    /// Every bundled preset, sorted by persona, level and name. Files that
    /// fail to decode are skipped (and caught by the validator tests).
    static let bundled: [PlanPreset] = load(from: .main)

    /// Loads every `plan-*.json` preset from a bundle.
    /// - Parameter bundle: The bundle to search.
    static func load(from bundle: Bundle) -> [PlanPreset] {
        let urls = (bundle.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("plan-") }
        return sorted(urls.compactMap { url in
            (try? Data(contentsOf: url)).flatMap { try? decode($0) }
        })
    }

    /// Decodes one preset file.
    /// - Parameter data: The JSON.
    static func decode(_ data: Data) throws -> PlanPreset {
        try JSONDecoder().decode(PlanPreset.self, from: data)
    }

    /// Presets in library order: persona, then level, then name.
    static func sorted(_ presets: [PlanPreset]) -> [PlanPreset] {
        presets.sorted {
            let personas = PlanPersona.allCases
            if $0.persona != $1.persona { return personas.firstIndex(of: $0.persona)! < personas.firstIndex(of: $1.persona)! }
            if $0.level != $1.level { return $0.level < $1.level }
            return $0.name < $1.name
        }
    }

    /// The presets a library filter shows.
    /// - Parameters:
    ///   - presets: All presets.
    ///   - personas: Personas to show; empty shows all.
    ///   - level: A level to show, or `nil` for all.
    static func filter(_ presets: [PlanPreset], personas: Set<PlanPersona>, level: PlanLevel?) -> [PlanPreset] {
        presets.filter {
            (personas.isEmpty || personas.contains($0.persona)) && (level == nil || $0.level == level)
        }
    }

    /// The personas a Plan segment opens the library on: its own discipline
    /// plus hybrids.
    static func personas(for discipline: PlanDiscipline) -> Set<PlanPersona> {
        discipline == .cardio ? [.endurance, .hybrid] : [.strength, .hybrid]
    }

    /// The preset with an id.
    static func preset(id: String, in presets: [PlanPreset] = bundled) -> PlanPreset? {
        presets.first { $0.id == id }
    }
}

/// Structural checks for a preset. Content quality (volume ramps, taper,
/// easy share) is `PresetHallmarks`' job.
enum PresetValidator {

    /// Every problem found in a preset; empty when it's valid.
    /// - Parameters:
    ///   - preset: The preset to check.
    ///   - libraryIDs: Bundled library ids.
    ///   - groupIDs: Bundled movement-group ids.
    static func problems(_ preset: PlanPreset, libraryIDs: Set<String>, groupIDs: Set<String>) -> [String] {
        var problems: [String] = []
        if preset.schemaVersion != PlanPreset.currentSchemaVersion { problems.append("unsupported schemaVersion \(preset.schemaVersion)") }
        if preset.prerequisites.isEmpty { problems.append("no prerequisites") }
        if preset.tagline.isEmpty || preset.summary.isEmpty { problems.append("missing promo copy") }
        if preset.disciplines.isEmpty { problems.append("no disciplines") }
        if preset.disciplines.contains(.cardio) != (preset.cardio != nil) { problems.append("cardio track doesn't match disciplines") }
        if preset.disciplines.contains(.strength) != (preset.strength != nil) { problems.append("strength track doesn't match disciplines") }
        let expectedPersona: PlanPersona = preset.disciplines.count == 2 ? .hybrid : (preset.disciplines.first == .strength ? .strength : .endurance)
        if preset.persona != expectedPersona { problems.append("persona \(preset.persona) doesn't match disciplines") }
        if let unit = preset.unit, unit != "mi", unit != "km" { problems.append("unknown unit \(unit)") }
        if preset.anchor == .race && preset.isSteady { problems.append("a steady plan can't be race-anchored") }

        problems += phaseProblems(preset)
        problems += cardioProblems(preset)
        problems += strengthProblems(preset, libraryIDs: libraryIDs, groupIDs: groupIDs)
        return problems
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

    private static func strengthProblems(_ preset: PlanPreset, libraryIDs: Set<String>, groupIDs: Set<String>) -> [String] {
        guard let strength = preset.strength else { return [] }
        var problems: [String] = []
        if strength.base.isEmpty { problems.append("empty strength base week") }
        if Set(strength.base.map(\.id)).count != strength.base.count { problems.append("duplicate strength item ids") }
        for item in strength.base {
            if !(0...6).contains(item.day) { problems.append("\(item.id): day out of range") }
            switch (item.lift, item.group) {
            case (let lift?, nil): if !libraryIDs.contains(lift) { problems.append("\(item.id): unknown lift \(lift)") }
            case (nil, let group?): if !groupIDs.contains(group) { problems.append("\(item.id): unknown group \(group)") }
            default: problems.append("\(item.id): needs exactly one of lift or group")
            }
            if (item.sets == nil) != (item.reps == nil) { problems.append("\(item.id): sets and reps go together") }
        }
        for key in (strength.phaseRules ?? [:]).keys where PlanPhaseName(rawValue: key) == nil {
            problems.append("unknown phase rule \(key)")
        }
        return problems
    }
}
