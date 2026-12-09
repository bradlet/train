//
//  PlanEquipmentTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - PlanEquipment Tests

struct PlanEquipmentTests {

    @Test func everyBundledLibraryEquipmentMaps() {
        let unknown = Set(MovementGroupCatalog.bundledLibrary.map(\.equipment)).filter { PlanEquipment(libraryEquipment: $0) == nil }
        #expect(unknown.isEmpty, "unmapped library equipment: \(unknown.sorted())")
    }

    @Test func libraryTextMapsToCoarseItems() {
        #expect(PlanEquipment(libraryEquipment: "Barbell") == .barbell)
        #expect(PlanEquipment(libraryEquipment: "EZ Bar") == .barbell)
        #expect(PlanEquipment(libraryEquipment: "Smith Machine") == .machines)
        #expect(PlanEquipment(libraryEquipment: " cable machine ") == .cableMachine, "a home multi-gym is a cable stack")
        #expect(PlanEquipment(libraryEquipment: "Multi-Gym") == .cableMachine)
        #expect(PlanEquipment(libraryEquipment: "Machine") == .machines)
        #expect(PlanEquipment(libraryEquipment: "Pull-Up Bar") == .pullUpBar)
        #expect(PlanEquipment(libraryEquipment: "Plyo Box") == .smallGear)
        #expect(PlanEquipment(libraryEquipment: "Bodyweight") == .bodyweight)
        #expect(PlanEquipment(libraryEquipment: "Anvil") == nil)
    }

    @Test func cardioTypesMap() {
        #expect(PlanEquipment(cardioType: .bike) == .bike)
        #expect(PlanEquipment(cardioType: .elliptical) == .elliptical)
        #expect(PlanEquipment(cardioType: .swim) == .pool)
        for type in [ExerciseType.run, .longRun, .easyRun, .walk, .hike, .race] {
            #expect(PlanEquipment(cardioType: type) == nil, "\(type) needs no equipment")
        }
    }

    @Test func kindsSplitTheFilterSheet() {
        #expect(PlanEquipment.Kind.cardio.items == [.bike, .elliptical, .pool])
        #expect(PlanEquipment.Kind.strength.items.first == .dumbbells)
        #expect(!PlanEquipment.Kind.strength.items.contains(.bodyweight), "bodyweight is always owned")
    }

    @Test func requirementCoverageAndCopy() {
        let either = EquipmentRequirement([.kettlebell, .dumbbells])
        #expect(either.isCovered(by: [.kettlebell]))
        #expect(!either.isCovered(by: [.barbell]))
        #expect(either.displayName == "Dumbbells or kettlebell")
        #expect(EquipmentRequirement([.bodyweight]).isCovered(by: []))
        #expect(EquipmentRequirement([.barbell]) < either, "single items sort first")
        #expect(EquipmentRequirement([.cableMachine, .bands]).displayName == "Cable machine / multi-gym or resistance bands")
    }

    @Test func extraEquipmentDecodesLeniently() throws {
        let json = PlanFixtures.hybridJSON.replacingOccurrences(of: #""level":"building","#, with: #""level":"building","extraEquipment":["bike","jetpack"],"#)
        #expect(try PlanCatalog.decode(Data(json.utf8)).extraEquipment == [.bike])
    }
}
