//
//  MuscleGroupTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - MuscleGroup Tests

struct MuscleGroupTests {

    @Test func codableRoundTrip() throws {
        for group in MuscleGroup.allCases {
            let data = try JSONEncoder().encode(group)
            let decoded = try JSONDecoder().decode(MuscleGroup.self, from: data)
            #expect(decoded == group)
        }
    }

    @Test func unknownRawValueDecodesAsOther() throws {
        let data = Data("\"Neck\"".utf8)
        let decoded = try JSONDecoder().decode(MuscleGroup.self, from: data)
        #expect(decoded == .other)
    }
}
