//
//  ImportBoundaryTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - Import Boundary Tests

/// TrainCore stays UI- and platform-free so it builds and tests on any Mac.
/// SwiftUI exists on macOS too, so the compiler won't catch a stray
/// `import SwiftUI`; this test does. Move UI code to an extension in `Train/`.
struct ImportBoundaryTests {

    /// `Sources/TrainCore`, found relative to this file.
    private static let sourcesURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // TrainCoreTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // TrainCore package
        .appending(path: "Sources/TrainCore")

    /// Every Swift source file in the module.
    private static func sourceFiles() -> [URL] {
        let walker = FileManager.default.enumerator(at: sourcesURL, includingPropertiesForKeys: nil)
        return (walker?.allObjects as? [URL] ?? []).filter { $0.pathExtension == "swift" }
    }

    @Test func sourcesAreFound() {
        #expect(Self.sourceFiles().count > 50)
    }

    @Test func sourcesImportOnlyTheAllowedFrameworks() throws {
        var violations: [String] = []
        for file in Self.sourceFiles() {
            let text = try String(contentsOf: file, encoding: .utf8)
            for line in text.split(separator: "\n") {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard trimmed.hasPrefix("import ") || trimmed.hasPrefix("@_exported import ") else { continue }
                let module = String(trimmed.split(separator: " ").last ?? "")
                if !TrainCore.allowedImports.contains(module) {
                    violations.append("\(file.lastPathComponent): \(trimmed)")
                }
            }
        }
        #expect(violations.isEmpty, "TrainCore may import only \(TrainCore.allowedImports.sorted()): \(violations)")
    }
}
