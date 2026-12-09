//
//  PlanLintTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - PlanLint Tests

struct PlanLintTests {

    private func encoded(_ preset: PlanPreset) throws -> Data { try JSONEncoder().encode(preset) }

    private var first5K: PlanPreset { PlanCatalog.preset(id: "first-5k")! }

    @Test func aBundledPresetPassesAsABuiltIn() throws {
        let report = PlanLint.lint(try encoded(first5K), bundled: true)
        #expect(report.passed, "\(report.problems)")
        #expect(report.summary == "First 5K — endurance, 8 weeks, 24 cardio sessions\n  goals: race · audience: mens-health, womens-health, life-stage.returning · equipment: none")
        #expect(report.lines.last == "OK")
        #expect(PlanLint.summary(PlanFixtures.hybrid) == "Fixture Hybrid — hybrid, steady, 2 cardio sessions, 3 strength items\n  goals: endurance, strength · audience: mens-health, womens-health · equipment: Barbell & plates\n  lift days: day 0 ~17 min, day 3 ~10 min")
    }

    /// Advisory hallmarks (H12) are notes even for a built-in, and a capped
    /// plan prints its lift-day times against the cap.
    @Test func builtInsReportAdvisoriesAsNotesAndLiftTimesAgainstTheCap() throws {
        let preset = try #require(PlanCatalog.preset(id: "strength-block"))
        let report = PlanLint.lint(try encoded(preset), bundled: true)
        #expect(report.passed, "\(report.problems)")
        #expect(report.notes.contains { $0.hasPrefix("H12:") })
        let capped = try #require(PlanCatalog.preset(id: "weekday-hybrid-base-performance"))
        #expect(PlanLint.summary(capped).hasSuffix("(cap 30)"))
    }

    @Test func aBarePresetWithoutPromoPassesAsCustomButNotAsBuiltIn() throws {
        var bare = first5K
        bare.persona = ""
        bare.tagline = ""
        #expect(PlanLint.lint(try encoded(bare)).passed)
        let strict = PlanLint.lint(try encoded(bare), bundled: true)
        #expect(strict.problems.contains("no persona line") && strict.problems.contains("missing promo copy"))
        #expect(strict.lines.last == "FAILED (2 problems)")
    }

    @Test func hallmarksAreNotesForCustomPlansAndRulesForBuiltIns() throws {
        var hard = PlanFixtures.race
        hard.cardio?.weeks[1].sessions = (0..<4).map { PresetCardioSession(day: $0, type: "Tempo Run", distance: 3, key: true) }
        let custom = PlanLint.lint(try encoded(hard))
        #expect(custom.passed && !custom.notes.isEmpty)
        #expect(custom.lines.contains { $0.hasPrefix("note: ") })
        #expect(!PlanLint.lint(try encoded(hard), bundled: true).passed)
    }

    @Test func aPlanFileIsCheckedAsAnImport() throws {
        let lift = LibraryExercise(id: "user-dips", name: "Dips", details: "", muscleGroup: .chest, equipment: "", difficulty: "")
        var preset = PlanFixtures.hybrid
        preset.strength?.base.append(PresetStrengthItem(id: "dips", day: 2, lift: "user-dips", sets: 3, reps: 10, name: "Dips", metric: .reps))
        let file = PlanFile(exportedAt: PlanFixtures.monday, plan: preset, customLifts: [lift])
        let report = PlanLint.lint(try file.encoded())
        #expect(report.passed)
        let summaryLines = report.summary?.components(separatedBy: "\n") ?? []
        #expect(summaryLines.first?.hasSuffix("4 strength items (with 0 groups, 1 custom lift)") == true)
        #expect(summaryLines.contains { $0.hasPrefix("  goals:") }, "the discovery facets follow the summary")
        #expect(summaryLines.last?.hasPrefix("  lift days:") == true, "the lift-day times follow the summary")

        let newer = PlanLint.lint(Data(#"{"formatVersion":5}"#.utf8))
        #expect(newer.problems == [PlanFileError.newerFormat(5).description])
        var broken = PlanFixtures.hybrid
        broken.cardio = nil
        #expect(PlanLint.lint(try PlanFile(exportedAt: .now, plan: broken).encoded()).problems == ["cardio track doesn't match disciplines"])
    }

    @Test func unreadableInputNamesWhatIsMissing() {
        #expect(PlanLint.lint(Data("nope".utf8)).problems.first?.hasPrefix("not a plan file or preset") == true)
        let missing = PlanLint.lint(Data(#"{"schemaVersion":1}"#.utf8))
        #expect(missing.problems.first?.contains("missing ") == true, "\(missing.problems)")
        #expect(missing.summary == nil)
    }

    @Test func everyBundledPresetPassesTheBuiltInLint() throws {
        let urls = try #require(TrainCore.bundle.urls(forResourcesWithExtension: "json", subdirectory: nil))
        let presets = urls.filter { $0.lastPathComponent.hasPrefix("plan-") }
        #expect(!presets.isEmpty)
        for url in presets {
            let report = PlanLint.lint(try Data(contentsOf: url), bundled: true)
            #expect(report.passed, "\(url.lastPathComponent): \(report.problems)")
        }
    }
}
