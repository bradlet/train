//
//  BundledExerciseLibraryTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Bundled Exercise Library Tests

/// Guards the bundled strength catalog as it grows: every entry decodes into
/// a real muscle group, level, pattern and metric, and no id or name repeats.
struct BundledExerciseLibraryTests {

    /// The raw JSON objects, for checking values the tolerant decoder would
    /// otherwise quietly drop.
    private func rawEntries() throws -> [[String: Any]] {
        let url = try #require(TrainCore.bundle.url(forResource: "StrengthExerciseLibrary", withExtension: "json"))
        let data = try Data(contentsOf: url)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
    }

    @Test func decodesEveryEntryAndOffersAWideChoice() throws {
        let library = MovementGroupCatalog.bundledLibrary
        #expect(library.count == (try rawEntries()).count, "every raw entry decodes")
        #expect(library.count >= 200)
    }

    /// The generic, time-based Ab Circuit lets an athlete log "x minutes of
    /// abs" without naming moves; the specific moves back the core groups.
    @Test func shipsAGenericTimedAbCircuitAndSpecificCoreMoves() throws {
        let byID = Dictionary(uniqueKeysWithValues: MovementGroupCatalog.bundledLibrary.map { ($0.id, $0) })
        let circuit = try #require(byID["ab-circuit"])
        #expect(circuit.primaryMetric == .time)
        #expect(circuit.muscleGroup == .core)
        for id in ["crunch", "lying-leg-raise", "v-up", "flutter-kick", "side-plank-hip-dip"] {
            let move = try #require(byID[id], "\(id) ships")
            #expect(move.primaryMetric == .reps, "\(id) counts reps")
            #expect(move.muscleGroup == .core)
        }
    }

    @Test func idsAndNamesAreUnique() {
        let library = MovementGroupCatalog.bundledLibrary
        #expect(Set(library.map(\.id)).count == library.count)
        #expect(Set(library.map { $0.name.lowercased() }).count == library.count)
    }

    @Test func everyEntryHasARealMuscleGroup() {
        let library = MovementGroupCatalog.bundledLibrary
        #expect(library.allSatisfy { $0.muscleGroup != .other })
        #expect(library.allSatisfy { !$0.secondaryMuscleGroups.contains(.other) })
        #expect(Set(library.map(\.muscleGroup)) == Set(MuscleGroup.allCases.filter { $0 != .other }))
    }

    @Test func everyLevelIsACurrentLabel() throws {
        let labels = Set(ExerciseDifficulty.allCases.map(\.rawValue))
        for entry in try rawEntries() {
            let raw = try #require(entry["difficulty"] as? String)
            #expect(labels.contains(raw), "\(entry["id"] ?? "?") has level \(raw)")
        }
    }

    @Test func noPatternOrMetricIsSilentlyDropped() throws {
        for entry in try rawEntries() {
            let id = entry["id"] as? String ?? "?"
            if let pattern = entry["pattern"] as? String {
                #expect(MovementPattern(rawValue: pattern) != nil, "\(id) has unknown pattern \(pattern)")
            }
            if let metric = entry["primaryMetric"] as? String {
                #expect(LiftMetric(rawValue: metric) != nil, "\(id) has unknown metric \(metric)")
            }
        }
    }

    // MARK: Form guides (#42)

    @Test func everyBuiltInPlanLiftHasAFormGuide() {
        let groups = Dictionary(MovementGroupCatalog.bundled.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let library = MuscleBalance.bundledLibraryByID
        for preset in PlanCatalog.bundled {
            for id in preset.liftIDs(groups: groups) {
                #expect(library[id]?.hasGuide == true, "\(preset.id) uses \(id), which has no form guide")
            }
        }
    }

    @Test func atLeastNinetyPercentOfEntriesHaveAFormGuide() {
        let library = MovementGroupCatalog.bundledLibrary
        let guided = library.filter(\.hasGuide).count
        #expect(guided * 10 >= library.count * 9, "only \(guided) of \(library.count) entries have a form guide")
    }

    @Test func everyGuideFollowsTheWritingRules() {
        for entry in MovementGroupCatalog.bundledLibrary {
            let problems = FormGuide.validationProblems(entry)
            #expect(problems.isEmpty, "\(problems.joined(separator: "; "))")
        }
    }

    @Test func guideListsAreNeverSilentlyDropped() throws {
        for entry in try rawEntries() {
            let id = entry["id"] as? String ?? "?"
            for key in ["steps", "cues", "commonMistakes"] where entry[key] != nil {
                #expect(entry[key] is [String], "\(id) has a \(key) that isn't a list of strings")
            }
        }
    }

    @Test func foundationalStaysTheLargestLevel() {
        let counts = Dictionary(grouping: MovementGroupCatalog.bundledLibrary, by: \.difficultyLevel).mapValues(\.count)
        let foundational = counts[.foundational] ?? 0
        #expect(foundational > (counts[.building] ?? 0))
        #expect(foundational > (counts[.challenging] ?? 0))
    }

    @Test func everyBundledGroupMemberStillResolves() throws {
        let url = try #require(TrainCore.bundle.url(forResource: "StrengthMovementGroups", withExtension: "json"))
        let definitions = try JSONDecoder().decode([BundledMovementGroup].self, from: Data(contentsOf: url))
        let ids = Set(MovementGroupCatalog.bundledLibrary.map(\.id))
        for definition in definitions {
            for member in definition.memberIDs {
                #expect(ids.contains(member), "\(definition.id) member \(member) is missing")
            }
        }
    }
}
