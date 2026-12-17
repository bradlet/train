//
//  HiddenImportTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - HiddenImport

struct HiddenImportTests {

    @Test func storesItsValues() {
        let date = Date(timeIntervalSince1970: 1_000)
        let row = HiddenImport(externalID: "hk", source: .appleHealth, hiddenAt: date)
        #expect(row.externalID == "hk")
        #expect(row.source == .appleHealth)
        #expect(row.hiddenAt == date)
    }

    @Test func sourceRoundTrips() {
        let row = HiddenImport(externalID: "x", source: .appleHealth)
        row.source = .csvFile
        #expect(row.source == .csvFile)
    }

    @Test func persists() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        context.insert(HiddenImport(externalID: "hk", source: .appleHealth))
        try context.save()
        let fetched = try context.fetch(FetchDescriptor<HiddenImport>())
        #expect(fetched.map(\.externalID) == ["hk"])
        #expect(fetched.first?.source == .appleHealth)
    }
}
