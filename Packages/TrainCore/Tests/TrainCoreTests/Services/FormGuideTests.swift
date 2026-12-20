//
//  FormGuideTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - FormGuide Tests

struct FormGuideTests {
    /// An entry with the given guide lists.
    private func entry(steps: [String], cues: [String] = [], mistakes: [String] = []) -> LibraryExercise {
        LibraryExercise(
            id: "x", name: "X", details: "", muscleGroup: .core, equipment: "Bodyweight",
            difficulty: "Foundational", steps: steps, cues: cues, commonMistakes: mistakes
        )
    }

    @Test func noGuidePasses() {
        #expect(FormGuide.validationProblems(entry(steps: [])).isEmpty)
    }

    @Test func cuesWithoutStepsFail() {
        #expect(FormGuide.validationProblems(entry(steps: [], cues: ["Brace"])).count == 1)
        #expect(FormGuide.validationProblems(entry(steps: [], mistakes: ["Rushing"])).count == 1)
    }

    @Test func stepCountBounds() {
        #expect(FormGuide.validationProblems(entry(steps: ["a", "b"])).count == 1)
        #expect(FormGuide.validationProblems(entry(steps: ["a", "b", "c"])).isEmpty)
        #expect(FormGuide.validationProblems(entry(steps: Array(repeating: "a", count: 8))).isEmpty)
        #expect(FormGuide.validationProblems(entry(steps: Array(repeating: "a", count: 9))).count == 1)
    }

    @Test func emptyAndPaddedLinesFail() {
        #expect(FormGuide.validationProblems(entry(steps: ["a", " ", "c"])).count == 1)
        #expect(FormGuide.validationProblems(entry(steps: ["a", "b ", "c"])).count == 1)
        #expect(FormGuide.validationProblems(entry(steps: ["a", "b", "c"], cues: [""])).count == 1)
        #expect(FormGuide.validationProblems(entry(steps: ["a", "b", "c"], mistakes: [" x"])).count == 1)
    }

    @Test func overlongLineFails() {
        let long = String(repeating: "a", count: FormGuide.maxLineLength + 1)
        let exact = String(repeating: "a", count: FormGuide.maxLineLength)
        #expect(FormGuide.validationProblems(entry(steps: ["a", "b", long])).count == 1)
        #expect(FormGuide.validationProblems(entry(steps: ["a", "b", exact])).isEmpty)
    }

    @Test func normalizedTrimsAndDropsBlanks() {
        #expect(FormGuide.normalized(["  Stand tall ", "", "   ", "Brace\n"]) == ["Stand tall", "Brace"])
        #expect(FormGuide.normalized([]).isEmpty)
    }
}
