//
//  TrainingScopeTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - TrainingScope Tests

struct TrainingScopeTests {

    private func exercise(_ type: ExerciseType) -> Exercise {
        Exercise(name: type.rawValue, type: type, durationSeconds: 1800, distanceMiles: 3, date: Date())
    }

    @Test func familiesGroupEveryRunVariant() {
        #expect(ExerciseFamily.running.types == [.run, .longRun, .tempoRun, .intervalRun, .easyRun, .recoveryRun, .race])
        #expect(ExerciseType.allCases.allSatisfy { $0.family.types.contains($0) })
    }

    @Test func scopesFilterExercises() {
        let all = [exercise(.tempoRun), exercise(.bike), exercise(.easyRun), exercise(.walk)]
        #expect(TrainingScope.all.filter(all).count == 4)
        #expect(TrainingScope.family(.running).filter(all).map(\.type) == [.tempoRun, .easyRun])
        #expect(TrainingScope.type(.tempoRun).filter(all).map(\.type) == [.tempoRun])
        #expect(TrainingScope.family(.swim).filter(all).isEmpty)
    }

    @Test func chipsOfferOnlyWhatIsPresent() {
        let all = [exercise(.walk), exercise(.tempoRun), exercise(.longRun), exercise(.bike)]
        #expect(TrainingScope.families(in: all) == [.running, .bike, .walk])
        #expect(TrainingScope.types(of: .running, in: all) == [.longRun, .tempoRun])
        #expect(TrainingScope.families(in: []).isEmpty)
    }

    @Test func rawValuesRoundTripForStickyStorage() {
        for scope in [TrainingScope.training, .all, .family(.bike), .type(.tempoRun)] {
            #expect(TrainingScope(rawValue: scope.rawValue) == scope)
        }
        #expect(TrainingScope(rawValue: "family:Teleport") == nil)
        #expect(TrainingScope(rawValue: "") == nil)
    }

    @Test func trainingKeepsOnlyCountedWorkoutsAndAllKeepsEverything() {
        let walk = Exercise(name: "Walk", type: .walk, durationSeconds: 1800, distanceMiles: 2, date: Date(), countsTowardTraining: false)
        let run = exercise(.easyRun)
        #expect(TrainingScope.training.filter([walk, run]).map(\.type) == [.easyRun])
        #expect(TrainingScope.all.filter([walk, run]).count == 2)
        #expect(TrainingScope.training.title == "Training")
        #expect(TrainingScope.all.title == "All")
    }

    @Test func familyAndTypePillsNarrowAllNotTraining() {
        let walk = Exercise(name: "Walk", type: .walk, durationSeconds: 1800, distanceMiles: 2, date: Date(), countsTowardTraining: false)
        #expect(TrainingScope.family(.walk).contains(walk), "a Walk pill shows walks that don't count toward training")
        #expect(TrainingScope.type(.walk).contains(walk))
    }

    @Test func aTypeScopeBelongsToItsFamily() {
        #expect(TrainingScope.type(.intervalRun).family == .running)
        #expect(TrainingScope.all.family == nil)
        #expect(TrainingScope.training.family == nil)
        #expect(TrainingScope.type(.tempoRun).title == "Tempo Run")
    }
}
