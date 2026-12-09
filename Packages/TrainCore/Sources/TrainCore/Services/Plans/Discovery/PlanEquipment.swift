//
//  PlanEquipment.swift
//  TrainCore
//
//  The equipment a plan needs, in coarse, athlete-facing terms ("Barbell &
//  plates", "Gym machines", "Bike"). Never hand-tagged: it's derived from
//  the library's per-lift `equipment` and the cardio session types
//  (`PlanFacets`), so it can't drift from what the plan really asks for. A
//  preset may add an extra requirement (`PlanPreset.extraEquipment`).
//

import Foundation

/// A piece (or class) of equipment a plan can need.
public enum PlanEquipment: String, Codable, CaseIterable, Identifiable, Comparable, LenientRawValue {
    case bodyweight
    case dumbbells
    case kettlebell
    case barbell
    case cableMachine = "cable-machine"
    case machines
    case bench
    case pullUpBar = "pull-up-bar"
    case bands
    case smallGear = "small-gear"
    case bike
    case elliptical
    case pool

    /// Which half of the filter sheet an item sits in.
    public enum Kind: String, CaseIterable, Identifiable {
        case strength
        case cardio

        public var id: String { rawValue }

        /// Section title, e.g. "Strength".
        public var displayName: String { self == .strength ? "Strength" : "Cardio" }

        /// The items in this half, in display order (bodyweight is always
        /// owned, so it isn't offered).
        public var items: [PlanEquipment] {
            PlanEquipment.allCases.filter { $0.kind == self && $0 != .bodyweight }
        }
    }

    public var id: String { rawValue }

    /// Strength or cardio.
    public var kind: Kind {
        switch self {
        case .bike, .elliptical, .pool: .cardio
        default: .strength
        }
    }

    /// Display name, e.g. "Barbell & plates".
    public var displayName: String {
        switch self {
        case .bodyweight: "Bodyweight"
        case .dumbbells: "Dumbbells"
        case .kettlebell: "Kettlebell"
        case .barbell: "Barbell & plates"
        case .cableMachine: "Cable machine / multi-gym"
        case .machines: "Gym machines"
        case .bench: "Bench"
        case .pullUpBar: "Pull-up & dip bars"
        case .bands: "Resistance bands"
        case .smallGear: "Small gear"
        case .bike: "Bike"
        case .elliptical: "Elliptical"
        case .pool: "Pool"
        }
    }

    /// Lower-case name for running text, e.g. "barbell & plates".
    public var phrase: String {
        displayName.prefix(1).lowercased() + displayName.dropFirst()
    }

    /// SF Symbol name.
    public var systemImage: String {
        switch self {
        case .bodyweight: "figure.core.training"
        case .dumbbells, .barbell: "dumbbell"
        case .kettlebell: "scalemass"
        case .cableMachine: "figure.strengthtraining.functional"
        case .machines: "gearshape.2"
        case .bench: "bed.double"
        case .pullUpBar: "figure.climbing"
        case .bands: "line.3.horizontal"
        case .smallGear: "basketball"
        case .bike: "bicycle"
        case .elliptical: "figure.elliptical"
        case .pool: "figure.pool.swim"
        }
    }

    /// The item for a library entry's free-text `equipment`, or `nil` when
    /// the text is unknown (it then adds no requirement).
    /// - Parameter libraryEquipment: e.g. "Cable Machine".
    public init?(libraryEquipment: String) {
        switch libraryEquipment.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "bodyweight", "none": self = .bodyweight
        case "dumbbells", "dumbbell": self = .dumbbells
        case "kettlebell", "kettlebells": self = .kettlebell
        case "barbell", "ez bar", "trap bar", "weight plate": self = .barbell
        case "cable machine", "cable station", "multi-gym", "multi gym": self = .cableMachine
        case "machine", "smith machine", "sled", "hyperextension bench": self = .machines
        case "bench": self = .bench
        case "pull-up bar", "dip bars": self = .pullUpBar
        case "resistance band", "resistance bands": self = .bands
        case "stability ball", "medicine ball", "plyo box", "wrist roller", "suspension trainer", "sliders", "ab wheel", "hand gripper", "battle ropes": self = .smallGear
        default: return nil
        }
    }

    /// The item a cardio session type needs, or `nil` for one that needs
    /// none (runs, walks, hikes).
    /// - Parameter type: The session's type.
    public init?(cardioType type: ExerciseType) {
        switch type {
        case .bike: self = .bike
        case .elliptical: self = .elliptical
        case .swim: self = .pool
        default: return nil
        }
    }

    /// Display order.
    public static func < (lhs: PlanEquipment, rhs: PlanEquipment) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }
}

/// One thing a plan needs: any one of `options` covers it (a movement-group
/// card is covered by owning the gear for any of its members).
public struct EquipmentRequirement: Hashable, Comparable {
    /// The alternatives, any one of which is enough.
    public let options: Set<PlanEquipment>

    /// A requirement with these alternatives.
    /// - Parameter options: Any one is enough.
    public init(_ options: Set<PlanEquipment>) {
        self.options = options
    }

    /// Whether owning `owned` (plus bodyweight, always) covers it.
    /// - Parameter owned: What the athlete has.
    public func isCovered(by owned: Set<PlanEquipment>) -> Bool {
        options.contains(.bodyweight) || !options.isDisjoint(with: owned)
    }

    /// The alternatives in display order.
    public var sortedOptions: [PlanEquipment] { options.sorted() }

    /// "Dumbbells or kettlebell".
    public var displayName: String {
        let names = sortedOptions.map(\.phrase).joined(separator: " or ")
        return names.prefix(1).uppercased() + names.dropFirst()
    }

    /// Fewer alternatives first, then display order of the first one.
    public static func < (lhs: EquipmentRequirement, rhs: EquipmentRequirement) -> Bool {
        let l = lhs.sortedOptions, r = rhs.sortedOptions
        if l.count != r.count { return l.count < r.count }
        return l.lexicographicallyPrecedes(r)
    }
}
