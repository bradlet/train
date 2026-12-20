//
//  LibraryExerciseTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - LibraryExercise Tests

struct LibraryExerciseTests {

    @Test func decodesFullEntry() throws {
        let json = """
        {
            "id": "test-press",
            "name": "Test Press",
            "description": "A test movement.",
            "muscleGroup": "Chest",
            "secondaryMuscleGroups": ["Triceps", "Shoulders"],
            "equipment": "Barbell",
            "difficulty": "Intermediate"
        }
        """
        let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
        #expect(entry.id == "test-press")
        #expect(entry.name == "Test Press")
        #expect(entry.details == "A test movement.")
        #expect(entry.muscleGroup == .chest)
        #expect(entry.secondaryMuscleGroups == [.triceps, .shoulders])
        #expect(entry.equipment == "Barbell")
        #expect(entry.difficulty == "Building") // legacy label normalised
    }

    @Test func secondaryMuscleGroupsDefaultsToEmpty() throws {
        let json = """
        {
            "id": "test-curl",
            "name": "Test Curl",
            "description": "A test curl.",
            "muscleGroup": "Biceps",
            "equipment": "Dumbbells",
            "difficulty": "Beginner"
        }
        """
        let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
        #expect(entry.secondaryMuscleGroups.isEmpty)
    }

    @Test func unknownMuscleGroupDecodesAsOther() throws {
        let json = """
        {
            "id": "future-move",
            "name": "Future Move",
            "description": "From a newer server catalog.",
            "muscleGroup": "Neck",
            "equipment": "Machine",
            "difficulty": "Beginner"
        }
        """
        let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
        #expect(entry.muscleGroup == .other)
    }

    @Test func primaryMetricDefaultsToWeightWhenOmitted() throws {
        let json = """
        {"id": "a", "name": "A", "description": "", "muscleGroup": "Chest", "equipment": "Barbell", "difficulty": "Beginner"}
        """
        let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
        #expect(entry.primaryMetric == .weight)
    }

    @Test func primaryMetricDecodesExplicitValues() throws {
        for metric in LiftMetric.allCases {
            let json = """
            {"id": "a", "name": "A", "description": "", "muscleGroup": "Core", "equipment": "Bodyweight", "difficulty": "Beginner", "primaryMetric": "\(metric.rawValue)"}
            """
            let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
            #expect(entry.primaryMetric == metric)
        }
    }

    @Test func unknownPrimaryMetricDecodesAsWeight() throws {
        let json = """
        {"id": "a", "name": "A", "description": "", "muscleGroup": "Core", "equipment": "Bodyweight", "difficulty": "Beginner", "primaryMetric": "calories"}
        """
        let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
        #expect(entry.primaryMetric == .weight)
    }

    @Test func bundledCatalogDeclaresNonWeightMetrics() async throws {
        let entries = try await BundledExerciseLibraryProvider().loadExercises()
        let byName = Dictionary(entries.map { ($0.name, $0.primaryMetric) }, uniquingKeysWith: { first, _ in first })
        #expect(byName["Barbell Bench Press"] == .weight)
        #expect(byName["Weighted Dip"] == .weight)
        #expect(byName["Push-Up"] == .reps)
        #expect(byName["Pull-Up"] == .reps)
        #expect(byName["Plank"] == .time)
        #expect(byName["Side Plank"] == .time)
        #expect(byName["Sled Push"] == .distance)
    }

    // MARK: Form guide (#42)

    @Test func guideFieldsDefaultToEmptyWhenOmitted() throws {
        let json = """
        {"id": "a", "name": "A", "description": "", "muscleGroup": "Chest", "equipment": "Barbell", "difficulty": "Foundational"}
        """
        let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
        #expect(entry.steps.isEmpty)
        #expect(entry.cues.isEmpty)
        #expect(entry.commonMistakes.isEmpty)
        #expect(!entry.hasGuide)
    }

    @Test func guideFieldsDecodeInOrder() throws {
        let json = """
        {"id": "a", "name": "A", "description": "", "muscleGroup": "Chest", "equipment": "Barbell", "difficulty": "Foundational",
         "steps": ["One", "Two", "Three"], "cues": ["Brace"], "commonMistakes": ["Bouncing"]}
        """
        let entry = try JSONDecoder().decode(LibraryExercise.self, from: Data(json.utf8))
        #expect(entry.steps == ["One", "Two", "Three"])
        #expect(entry.cues == ["Brace"])
        #expect(entry.commonMistakes == ["Bouncing"])
        #expect(entry.hasGuide)
    }

    @Test func encodingOmitsEmptyGuideFields() throws {
        let entry = LibraryExercise(id: "a", name: "A", details: "", muscleGroup: .chest, equipment: "Barbell", difficulty: "Foundational")
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(entry)) as? [String: Any]
        #expect(object?["steps"] == nil)
        #expect(object?["cues"] == nil)
        #expect(object?["commonMistakes"] == nil)
        #expect(object?["description"] as? String == "")
    }

    @Test func guideFieldsRoundTrip() throws {
        let entry = LibraryExercise(
            id: "a", name: "A", details: "d", muscleGroup: .chest, equipment: "Barbell", difficulty: "Foundational",
            pattern: .horizontalPush, steps: ["One", "Two", "Three"], cues: ["Brace"], commonMistakes: ["Bouncing"]
        )
        let decoded = try JSONDecoder().decode(LibraryExercise.self, from: JSONEncoder().encode(entry))
        #expect(decoded == entry)
    }
}
