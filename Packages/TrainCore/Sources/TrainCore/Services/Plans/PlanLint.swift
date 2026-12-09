//
//  PlanLint.swift
//  TrainCore
//
//  What `swift run plan-lint <file>` reports: a plan file (`.trainplan`) or
//  a bare preset JSON, checked the way the app would. A plan file is
//  checked exactly as importing it would be (`PlanFile.decode`); a bare
//  preset as an athlete's own plan, or with `bundled` as a built-in, where
//  the research hallmarks are rules rather than notes. It lets an agent (or
//  anyone) validate a plan outside the app. Unit-tested.
//

import Foundation

/// One plan's lint report.
public struct PlanLintReport: Equatable {
    /// One line on what the plan is, when it could be read.
    public var summary: String?
    /// What stops the plan being used (empty when it's fine).
    public var problems: [String]
    /// Research notes that don't block it.
    public var notes: [String]

    /// Whether the plan passed.
    public var passed: Bool { problems.isEmpty }

    /// The report as printed lines.
    public var lines: [String] {
        var lines: [String] = []
        if let summary { lines.append(summary) }
        lines += problems.map { "error: \($0)" }
        lines += notes.map { "note: \($0)" }
        lines.append(passed ? "OK" : "FAILED (\(problems.count) problem\(problems.count == 1 ? "" : "s"))")
        return lines
    }
}

public enum PlanLint {

    /// Lints a plan file or a bare preset.
    /// - Parameters:
    ///   - data: The file's bytes.
    ///   - bundled: Check a bare preset as a built-in (promo copy, persona,
    ///     bundled lifts and groups, hallmarks as rules).
    public static func lint(_ data: Data, bundled: Bool = false) -> PlanLintReport {
        if isPlanFile(data) {
            do {
                let imported = try PlanFile.decode(data)
                var report = PlanLintReport(summary: summary(imported.file.plan, file: imported.file), problems: [], notes: imported.notes)
                if bundled { report.problems += bundledProblems(imported.file.plan) }
                return report
            } catch let error as PlanFileError {
                if case .invalid(let problems) = error { return PlanLintReport(summary: nil, problems: problems, notes: []) }
                return PlanLintReport(summary: nil, problems: [error.description], notes: [])
            } catch {
                return PlanLintReport(summary: nil, problems: [PlanFileError.unreadable.description], notes: [])
            }
        }
        let preset: PlanPreset
        do {
            preset = try PlanCatalog.decode(data)
        } catch {
            return PlanLintReport(summary: nil, problems: ["not a plan file or preset: \(describe(error))"], notes: [])
        }
        if bundled {
            let library = MuscleBalance.bundledLibraryByID
            let groups = StrengthSlotResolver.byID(MovementGroupCatalog.bundled)
            let advisories = PresetHallmarks.violations(preset, groups: groups, library: library).filter(\.isAdvisory)
            return PlanLintReport(summary: summary(preset), problems: bundledProblems(preset), notes: advisories.map(\.description))
        }
        let library = MuscleBalance.bundledLibraryByID
        let groups = StrengthSlotResolver.byID(MovementGroupCatalog.bundled)
        return PlanLintReport(
            summary: summary(preset),
            problems: PresetValidator.problems(preset, libraryIDs: Set(library.keys), groupIDs: Set(groups.keys), mode: .custom),
            notes: PresetHallmarks.violations(preset, groups: groups, library: library).map(\.description)
        )
    }

    /// A built-in's rules: structure as bundled, then every hallmark.
    private static func bundledProblems(_ preset: PlanPreset) -> [String] {
        let library = MuscleBalance.bundledLibraryByID
        let groups = StrengthSlotResolver.byID(MovementGroupCatalog.bundled)
        return PresetValidator.problems(preset, libraryIDs: Set(library.keys), groupIDs: Set(groups.keys), mode: .bundled)
            + PresetHallmarks.violations(preset, groups: groups, library: library).filter { !$0.isAdvisory }.map(\.description)
    }

    /// Whether the JSON is a plan file (it has a `formatVersion`).
    private static func isPlanFile(_ data: Data) -> Bool {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return object["formatVersion"] != nil
    }

    /// "Spring Half — hybrid, 12 weeks, 46 cardio sessions, 5 strength items (+1 group, 2 custom lifts)".
    static func summary(_ preset: PlanPreset, file: PlanFile? = nil) -> String {
        var parts = [preset.category.rawValue, preset.isSteady ? "steady" : "\(preset.lengthWeeks) week\(preset.lengthWeeks == 1 ? "" : "s")"]
        let sessions = preset.cardio?.weeks.reduce(0) { $0 + $1.sessions.count } ?? 0
        if preset.cardio != nil { parts.append("\(sessions) cardio session\(sessions == 1 ? "" : "s")") }
        if let items = preset.strength?.base.count { parts.append("\(items) strength item\(items == 1 ? "" : "s")") }
        var line = "\(preset.name) — \(parts.joined(separator: ", "))"
        if let file, !file.groups.isEmpty || !file.customLifts.isEmpty {
            line += " (with \(file.groups.count) group\(file.groups.count == 1 ? "" : "s"), \(file.customLifts.count) custom lift\(file.customLifts.count == 1 ? "" : "s"))"
        }
        line += "\n  " + discovery(preset)
        if let strength = preset.strength, !strength.base.isEmpty {
            let days = SessionTimeEstimate.byDay(strength).sorted { $0.key < $1.key }
                .map { "day \($0.key) ~\(Int($0.value.rounded())) min" }
            line += "\n  lift days: " + days.joined(separator: ", ")
            if let cap = preset.sessionCapMinutes { line += " (cap \(cap))" }
        }
        return line
    }

    /// What the plan library sees: "goals: race · audience: none · equipment:
    /// Barbell & plates · Dumbbells or kettlebell". Equipment is derived from
    /// the bundled library and groups (`PlanFacets`), so check it reads right.
    static func discovery(_ preset: PlanPreset) -> String {
        let goals = (preset.goals ?? []).map(\.rawValue).joined(separator: ", ")
        let audience = (preset.audience ?? []).map(\.rawValue).joined(separator: ", ")
        let equipment = PlanFacets(preset).equipment.map(\.displayName).joined(separator: " · ")
        return "goals: \(goals.isEmpty ? "none" : goals) · audience: \(audience.isEmpty ? "anyone" : audience) · equipment: \(equipment.isEmpty ? "none" : equipment)"
    }

    /// A decoding error as one readable line (the missing key or bad value).
    private static func describe(_ error: Error) -> String {
        guard let error = error as? DecodingError else { return error.localizedDescription }
        func path(_ context: DecodingError.Context) -> String {
            context.codingPath.map { $0.intValue.map(String.init) ?? $0.stringValue }.joined(separator: ".")
        }
        switch error {
        case .keyNotFound(let key, let context): return "missing \(path(context).isEmpty ? "" : path(context) + ".")\(key.stringValue)"
        case .typeMismatch(_, let context), .valueNotFound(_, let context), .dataCorrupted(let context):
            return "\(path(context).isEmpty ? "file" : path(context)): \(context.debugDescription)"
        @unknown default: return error.localizedDescription
        }
    }
}
