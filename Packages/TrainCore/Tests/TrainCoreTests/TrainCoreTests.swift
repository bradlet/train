//
//  TrainCoreTests.swift
//  TrainCoreTests
//

import Testing
@testable import TrainCore

// MARK: - Package Smoke Tests

struct TrainCorePackageTests {

    @Test func allowedImportsAreFoundationSwiftDataAndCoreGraphics() {
        #expect(TrainCore.allowedImports == ["Foundation", "SwiftData", "CoreGraphics"])
    }
}
