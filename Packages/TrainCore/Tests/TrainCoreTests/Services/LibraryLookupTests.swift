//
//  LibraryLookupTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - LibraryLookup Tests

struct LibraryLookupTests {
    @Test func findsBundledEntries() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        #expect(LibraryLookup.entry(id: "pull-up", in: context)?.name == "Pull-Up")
    }

    @Test func findsTheAthletesOwnEntries() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let row = UserLibraryExercise(name: "Sandbag Carry", steps: ["Lift", "Walk", "Set down"])
        context.insert(row)
        try context.save()
        let entry = LibraryLookup.entry(id: row.id, in: context)
        #expect(entry?.name == "Sandbag Carry")
        #expect(entry?.steps == ["Lift", "Walk", "Set down"])
    }

    @Test func unknownIDsReadAsNil() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        #expect(LibraryLookup.entry(id: "no-such-lift", in: context) == nil)
        #expect(LibraryLookup.entry(id: "user-missing", in: context) == nil)
    }

    @Test func libraryIDForLiftKey() {
        #expect(LibraryLookup.libraryID(forLiftKey: "back-squat") == "back-squat")
        #expect(LibraryLookup.libraryID(forLiftKey: StrengthLiftKey.make(libraryID: nil, name: "Odd Lift")) == nil)
    }
}
