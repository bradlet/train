//
//  PlacementRulesTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - PlacementRules Tests

struct PlacementRulesTests {

    private let groups = StrengthSlotResolver.byID(MovementGroupCatalog.bundled)
    private let library = MuscleBalance.bundledLibraryByID

    /// A week of classes from a compact string, Sunday first: K key, E easy, - rest.
    private func cardio(_ pattern: String) -> [CardioDayClass] {
        pattern.map { $0 == "K" ? .key : $0 == "E" ? .easy : .rest }
    }

    /// Lane loads, Sunday first: L lower, U upper, - empty.
    private func loads(_ pattern: String) -> [LaneLoad] {
        pattern.map { $0 == "L" ? .lower : $0 == "U" ? .upper : .empty }
    }

    @Test func cardioClassesComeOnlyFromTheKeyFlag() {
        let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 7))!
        let tuesday = Calendar.current.date(byAdding: .day, value: -2, to: thursday)!
        let lastWeek = Calendar.current.date(byAdding: .day, value: -7, to: thursday)!
        let intervals = Exercise(name: "Intervals", type: .intervalRun, durationSeconds: 3000, distanceMiles: 6, date: tuesday)
        let key = Exercise(name: "Long", type: .longRun, durationSeconds: 3000, distanceMiles: 12, date: thursday, isKeyWorkout: true)
        let easy = Exercise(name: "Easy", type: .easyRun, durationSeconds: 1800, distanceMiles: 3, date: thursday)
        let old = Exercise(name: "Old", type: .run, durationSeconds: 1800, distanceMiles: 3, date: lastWeek, isKeyWorkout: true)
        let classes = PlacementRules.cardioClasses([intervals, key, easy, old], weekContaining: thursday, firstWeekday: 2)
        #expect(classes[2] == .easy, "an unmarked interval run is not inferred as key")
        #expect(classes[4] == .key, "one key session makes the day key")
        #expect(classes.filter { $0 == .key }.count == 1, "other weeks don't count")
    }

    @Test func lowerBodyComesFromPatternThenMuscle() {
        #expect(PlacementRules.isLowerBody(StrengthExercise(name: "Squat", groupID: "group-squat"), groups: groups, library: library))
        #expect(PlacementRules.isLowerBody(StrengthExercise(name: "RDL", libraryExerciseID: "romanian-deadlift"), groups: groups, library: library))
        #expect(!PlacementRules.isLowerBody(StrengthExercise(name: "Bench", libraryExerciseID: "barbell-bench-press", muscleGroup: .quads), groups: groups, library: library), "pattern beats muscle")
        #expect(PlacementRules.isLowerBody(StrengthExercise(name: "Custom", muscleGroup: .glutes), groups: groups, library: library))
        #expect(!PlacementRules.isLowerBody(StrengthExercise(name: "Plank", libraryExerciseID: "plank"), groups: groups, library: library))
    }

    @Test func laneLoadsIgnoreOffloadedCards() {
        let cards = [
            StrengthExercise(name: "Squat", muscleGroup: .quads, weekdayIndex: 1),
            StrengthExercise(name: "Bench", muscleGroup: .chest, weekdayIndex: 3),
            StrengthExercise(name: "Lunge", muscleGroup: .quads, weekdayIndex: 3, isOffloaded: true),
        ]
        #expect(PlacementRules.laneLoads(cards, groups: groups, library: library) == loads("-L-U---"))
    }

    @Test func aLanesLoadComesFromItsCardsOnly() {
        #expect(PlacementRules.laneLoad([], groups: groups, library: library) == .empty)
        let bench = StrengthExercise(name: "Bench", muscleGroup: .chest, weekdayIndex: 3)
        #expect(PlacementRules.laneLoad([bench], groups: groups, library: library) == .upper)
        // A squat moved in from Monday still makes Wednesday a leg day.
        let squat = StrengthExercise(name: "Squat", muscleGroup: .quads, weekdayIndex: 1)
        #expect(PlacementRules.laneLoad([bench, squat], groups: groups, library: library) == .lower)
    }

    @Test func theVerdictTableMatchesTheDesign() {
        let week = cardio("-E-K-E-")   // Sun rest, Mon easy, Wed key, Fri easy
        #expect(PlacementRules.verdict(.lower, day: 3, cardio: week, strategy: .stack) == .stack)
        #expect(PlacementRules.verdict(.lower, day: 3, cardio: week, strategy: .liftFree) == .avoid(PlacementRules.keyDayLiftFree))
        #expect(PlacementRules.verdict(.lower, day: 2, cardio: week, strategy: .stack) == .avoid(PlacementRules.dayBeforeKey))
        #expect(PlacementRules.verdict(.lower, day: 5, cardio: week, strategy: .stack) == .good)
        #expect(PlacementRules.verdict(.lower, day: 0, cardio: week, strategy: .stack) == .neutral)
        #expect(PlacementRules.verdict(.upper, day: 2, cardio: week, strategy: .stack) == .good, "upper body is fine anywhere")
    }

    @Test func theDayBeforeWrapsAcrossTheWeek() {
        // A Sunday key session makes Saturday the day before.
        #expect(PlacementRules.verdict(.lower, day: 6, cardio: cardio("K------"), strategy: .stack) == .avoid(PlacementRules.dayBeforeKey))
    }

    @Test func conflictsAddTheSpacingWarning() {
        let result = PlacementRules.conflicts(loads("-LL----"), cardio: cardio("-EE----"), strategy: .stack)
        #expect(result == [2: PlacementRules.tooClose])
        #expect(PlacementRules.conflicts(loads("-L-L---"), cardio: cardio("-------"), strategy: .stack).isEmpty)
    }

    @Test func noKeyDaysMeansNoKeyConflicts() {
        #expect(PlacementRules.conflicts(loads("-L-L-L-"), cardio: cardio("EEEEEEE"), strategy: .stack).isEmpty)
    }

    @Test func theStackCueNeedsKeyLegsAndStack() {
        #expect(PlacementRules.showsStackCue(load: .lower, cardio: .key, strategy: .stack))
        #expect(!PlacementRules.showsStackCue(load: .lower, cardio: .key, strategy: .liftFree))
        #expect(!PlacementRules.showsStackCue(load: .upper, cardio: .key, strategy: .stack))
        #expect(!PlacementRules.showsStackCue(load: .lower, cardio: .easy, strategy: .stack))
    }

    @Test func cardioMarkers() {
        #expect(CardioDayClass.key.marker == "⚡")
        #expect(CardioDayClass.easy.marker == "•")
        #expect(CardioDayClass.rest.marker.isEmpty)
    }
}
