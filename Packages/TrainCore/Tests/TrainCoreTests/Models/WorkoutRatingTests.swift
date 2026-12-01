//
//  WorkoutRatingTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Workout Felt Rating Tests

struct WorkoutRatingTests {

    private func makeContext() throws -> ModelContext {
        let container = TrainSchema.makeInMemoryContainer()
        return ModelContext(container)
    }

    @Test func ratingsDefaultToNil() {
        let workout = Workout(
            durationSeconds: 1800,
            distanceMiles: 3.0
        )
        #expect(workout.feeling == nil)
        #expect(workout.perceivedExertion == nil)
    }

    @Test func ratingsCanBeSetExplicitly() {
        let workout = Workout(
            durationSeconds: 2400,
            distanceMiles: 5.0,
            feeling: 4,
            perceivedExertion: 8
        )
        #expect(workout.feeling == 4)
        #expect(workout.perceivedExertion == 8)
    }

    @Test func ratingsAreIndependent() {
        // A hard session the athlete felt strong through, and the reverse —
        // both must be representable.
        let good = Workout(feeling: 5, perceivedExertion: 9)
        let overreaching = Workout(feeling: 1, perceivedExertion: 9)
        #expect(good.perceivedExertion == overreaching.perceivedExertion)
        #expect(good.feeling != overreaching.feeling)
    }

    @Test func oneRatingCanBeSetWithoutTheOther() {
        #expect(Workout(feeling: 3).perceivedExertion == nil)
        #expect(Workout(perceivedExertion: 6).feeling == nil)
    }

    @Test func ratingsPersistThroughSwiftData() throws {
        // The ratings live inside the nested workout; they persist as part of
        // the owning Exercise.
        let context = try makeContext()
        let exercise = Exercise(
            name: "Interval",
            type: .intervalRun,
            durationSeconds: 2700,
            distanceMiles: 4.0,
            date: Date(),
            workout: Workout(
                durationSeconds: 2700,
                distanceMiles: 4.0,
                feeling: 2,
                perceivedExertion: 9
            )
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.first?.workout?.feeling == 2)
        #expect(fetched.first?.workout?.perceivedExertion == 9)
    }

    @Test func unratedWorkoutPersistsAsNil() throws {
        let context = try makeContext()
        let exercise = Exercise(
            name: "Easy",
            type: .easyRun,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date(),
            workout: Workout(durationSeconds: 1800, distanceMiles: 3.0)
        )
        context.insert(exercise)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Exercise>())
        #expect(fetched.first?.workout?.feeling == nil)
        #expect(fetched.first?.workout?.perceivedExertion == nil)
    }

    @Test func draftFromExerciseStartsUnrated() {
        let exercise = Exercise(
            name: "Long Run",
            type: .longRun,
            durationSeconds: 3600,
            distanceMiles: 8.0,
            date: Date()
        )
        let draft = Workout(draftFrom: exercise)
        #expect(draft.feeling == nil)
        #expect(draft.perceivedExertion == nil)
        #expect(draft.notes == "")
    }

    /// `Workout` is stored as an inline Codable blob, and both new ratings are
    /// Optional — so synthesized decoding uses `decodeIfPresent` and a blob
    /// written before the split comes back unrated with everything else
    /// intact. This is what makes shipping without a migration safe.
    @Test func legacyFeltRatingBlobDecodesToUnrated() throws {
        let legacy = #"{"durationSeconds":1800,"distanceMiles":3.0,"notes":"old entry","feltRating":8,"source":"Manual"}"#
        let decoded = try JSONDecoder().decode(Workout.self, from: Data(legacy.utf8))
        #expect(decoded.feeling == nil)
        #expect(decoded.perceivedExertion == nil)
        #expect(decoded.durationSeconds == 1800)
        #expect(decoded.notes == "old entry")
        #expect(decoded.source == WorkoutSource.manual.rawValue)
    }
}
