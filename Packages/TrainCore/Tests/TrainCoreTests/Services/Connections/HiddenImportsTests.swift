//
//  HiddenImportsTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - HiddenImports

struct HiddenImportsTests {

    @Test func idsCollapseSyncDuplicatesAndFilterBySource() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        context.insert(HiddenImport(externalID: "a", source: .appleHealth))
        context.insert(HiddenImport(externalID: "a", source: .appleHealth))
        context.insert(HiddenImport(externalID: "b", source: .csvFile))
        try context.save()
        #expect(HiddenImports.ids(in: context, source: .appleHealth) == ["a"])
        #expect(HiddenImports.ids(in: context, source: .csvFile) == ["b"])
    }

    @Test func idsAreEmptyWithNoRows() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        #expect(HiddenImports.ids(in: context, source: .appleHealth).isEmpty)
    }

    @Test func toHideLeavesOutTickedAndKnown() {
        let result = HiddenImports.toHide(listed: ["a", "b", "c", "d"], selected: ["a"], known: ["c"])
        #expect(result == ["b", "d"])
    }

    @Test func toHideIsEmptyForAnEmptyList() {
        #expect(HiddenImports.toHide(listed: [], selected: ["a"], known: []).isEmpty)
    }

    @Test func hideSkipsWhatIsAlreadyHidden() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        HiddenImports.hide(["a"], source: .appleHealth, in: context)
        try context.save()
        HiddenImports.hide(["a", "b"], source: .appleHealth, in: context)
        try context.save()
        let rows = try context.fetch(FetchDescriptor<HiddenImport>())
        #expect(rows.map(\.externalID).sorted() == ["a", "b"])
    }

    @Test func unhideRemovesEveryMatchingRow() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        context.insert(HiddenImport(externalID: "a", source: .appleHealth))
        context.insert(HiddenImport(externalID: "a", source: .appleHealth))
        context.insert(HiddenImport(externalID: "b", source: .appleHealth))
        try context.save()
        HiddenImports.unhide(["a"], in: context)
        try context.save()
        #expect(HiddenImports.ids(in: context, source: .appleHealth) == ["b"])
        #expect(try context.fetch(FetchDescriptor<HiddenImport>()).count == 1)
    }

    @Test func unhideWithNothingIsANoOp() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        context.insert(HiddenImport(externalID: "a", source: .appleHealth))
        try context.save()
        HiddenImports.unhide([], in: context)
        #expect(try context.fetch(FetchDescriptor<HiddenImport>()).count == 1)
    }
}
