//
//  ImportFieldTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Import fields on the models

struct ImportFieldTests {

    @Test func defaultsAreNil() {
        #expect(Exercise(name: "R", type: .run, durationSeconds: 0, distanceMiles: 0, date: Date()).importBatchID == nil)
        let record = StrengthRecord(liftKey: "k")
        #expect(record.externalID == nil)
        #expect(record.importBatchID == nil)
    }

    @Test func fieldsPersist() throws {
        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        let batch = UUID()
        let exercise = Exercise(name: "R", type: .run, durationSeconds: 0, distanceMiles: 0, date: Date())
        exercise.importBatchID = batch
        let record = StrengthRecord(liftKey: "k")
        record.externalID = "ext"
        record.importBatchID = batch
        context.insert(exercise)
        context.insert(record)
        try context.save()

        let reread = ModelContext(container)
        #expect(try reread.fetch(FetchDescriptor<Exercise>()).first?.importBatchID == batch)
        let fetched = try reread.fetch(FetchDescriptor<StrengthRecord>()).first
        #expect(fetched?.externalID == "ext")
        #expect(fetched?.importBatchID == batch)
    }

    @Test func importBatchDefaultsSummaryAndPersistence() throws {
        let batch = ImportBatch(source: .appleHealth, cardioCount: 3, strengthCount: 0, duplicateCount: 1)
        #expect(batch.addedCount == 3)
        #expect(batch.summary == "3 cardio from Apple Health")
        #expect(ImportBatch(source: .csvFile, cardioCount: 1, strengthCount: 2).summary == "1 cardio, 2 strength from CSV")
        #expect(ImportBatch(source: .garmin).summary == "Nothing from Garmin")

        let container = TrainSchema.makeInMemoryContainer()
        let context = ModelContext(container)
        context.insert(batch)
        try context.save()
        let fetched = try ModelContext(container).fetch(FetchDescriptor<ImportBatch>()).first
        #expect(fetched?.source == .appleHealth)
        #expect(fetched?.duplicateCount == 1)
    }

    @Test func connectionIDsHaveNamesAndSymbols() {
        for id in ConnectionID.allCases {
            #expect(!id.displayName.isEmpty)
            #expect(!id.systemImage.isEmpty)
        }
    }
}
