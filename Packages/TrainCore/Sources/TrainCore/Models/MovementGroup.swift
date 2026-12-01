//
//  MovementGroup.swift
//  TrainCore
//
//  Movement groups (#24): plan a *movement* (Chest Press) instead of one lift
//  (Barbell Bench Press), and the board rotates which member comes up. A
//  group is a value type merged from the bundled catalog
//  (`StrengthMovementGroups.json`, only the default starting set) and the
//  athlete's own `UserMovementGroup` rows, which also hold every edit to a
//  default (copy-on-write) and every deleted default (tombstone). Each member
//  is an ordinary lift with its own history, so machine press and barbell
//  bench numbers never mix. Rotation is computed by `GroupRotation`.
//

import Foundation

/// What makes lifts interchangeable in a group: the movement, not the
/// muscle, so flys never end up in a press rotation.
public enum MovementPattern: String, Codable, CaseIterable, Identifiable, Sendable {
    case horizontalPush = "horizontal push"
    case verticalPush = "vertical push"
    case horizontalPull = "horizontal pull"
    case verticalPull = "vertical pull"
    case squat
    case hinge
    case singleLeg = "single leg"
    case core
    case calves
    case power

    public var id: String { rawValue }

    /// Display name, e.g. "Horizontal push".
    public var displayName: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }

    /// Whether the pattern loads the legs (for run-aware placement later).
    public var isLowerBody: Bool {
        switch self {
        case .squat, .hinge, .singleLeg, .calves, .power: return true
        case .horizontalPush, .verticalPush, .horizontalPull, .verticalPull, .core: return false
        }
    }
}

/// How a group picks its member.
public enum GroupRotationMode: String, Codable, CaseIterable, Identifiable, Sendable {
    /// Smart rotation every workout: the least-recently-done member.
    case shuffleWithinBlock
    /// Hold one member for a whole block so it can progress, then rotate.
    case onePerBlock

    public var id: String { rawValue }

    /// Display name for the rotation toggle.
    public var displayName: String {
        switch self {
        case .shuffleWithinBlock: return "Shuffle within a block"
        case .onePerBlock: return "One member per block"
        }
    }
}

/// One lift in a group, denormalised so a card can show and record it
/// without loading the library.
public struct GroupMember: Codable, Hashable, Identifiable, Sendable {
    /// Library entry id (bundled slug or "user-…").
    public let libraryID: String
    /// Display name.
    public let name: String
    /// Primary muscle group.
    public let muscleGroup: MuscleGroup
    /// The lift's metric, for creating its `StrengthLift`.
    public let primaryMetric: LiftMetric

    public var id: String { liftKey }

    /// The member's lift key — its library id.
    public var liftKey: String { StrengthLiftKey.make(libraryID: libraryID, name: name) }

    /// A member from a library entry.
    public init(_ entry: LibraryExercise) {
        self.init(libraryID: entry.id, name: entry.name, muscleGroup: entry.muscleGroup, primaryMetric: entry.primaryMetric)
    }

    /// Creates a member.
    public init(libraryID: String, name: String, muscleGroup: MuscleGroup, primaryMetric: LiftMetric) {
        self.libraryID = libraryID
        self.name = name
        self.muscleGroup = muscleGroup
        self.primaryMetric = primaryMetric
    }

    /// Tolerant decoding: unknown muscle groups read as `.other` (via
    /// `MuscleGroup`) and unknown metrics as weight.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        libraryID = try container.decode(String.self, forKey: .libraryID)
        name = try container.decode(String.self, forKey: .name)
        muscleGroup = (try? container.decode(MuscleGroup.self, forKey: .muscleGroup)) ?? .other
        let metricRaw = try container.decodeIfPresent(String.self, forKey: .primaryMetric)
        primaryMetric = metricRaw.flatMap(LiftMetric.init(rawValue:)) ?? .weight
    }
}

/// A movement group as the app uses it: a built-in, a built-in the athlete
/// edited, or one of their own.
public struct MovementGroup: Hashable, Identifiable, Sendable {
    /// Bundled ids start with "group-"; the athlete's own with "user-group-".
    public let id: String
    public var name: String
    public var pattern: MovementPattern?
    /// Members in the athlete's order (ties in rotation go to the earlier).
    public var members: [GroupMember]
    /// Lift keys out of rotation for now; they keep their history.
    public var pausedLiftKeys: Set<String> = []
    public var rotationMode: GroupRotationMode = .shuffleWithinBlock
    /// Block length in weeks for one-member-per-block in a steady plan.
    public var blockWeeks: Int = 4
    /// The week blocks count from (when one-per-block was switched on).
    public var blockAnchor: Date? = nil
    /// "Hold this one instead": the held member for block `heldBlockIndex`.
    public var heldLiftKey: String? = nil
    public var heldBlockIndex: Int? = nil
    /// Whether this group is (or was copied from) a bundled one.
    public var isBuiltIn: Bool { id.hasPrefix(Self.builtInPrefix) }

    /// Prefix on bundled group ids.
    public static let builtInPrefix = "group-"
    /// Prefix on athlete-created group ids.
    public static let userPrefix = "user-group-"

    /// Members still in rotation, in order; every member when all are paused
    /// (a group never has nothing to offer).
    public var activeMembers: [GroupMember] {
        let active = members.filter { !pausedLiftKeys.contains($0.liftKey) }
        return active.isEmpty ? members : active
    }

    /// The card tint: the first member's muscle group.
    public var muscleGroup: MuscleGroup { members.first?.muscleGroup ?? .other }

    /// The member with a lift key, if it belongs to the group.
    public func member(forLiftKey key: String) -> GroupMember? {
        members.first { $0.liftKey == key }
    }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        id: String,
        name: String,
        pattern: MovementPattern? = nil,
        members: [GroupMember],
        pausedLiftKeys: Set<String> = [],
        rotationMode: GroupRotationMode = .shuffleWithinBlock,
        blockWeeks: Int = 4,
        blockAnchor: Date? = nil,
        heldLiftKey: String? = nil,
        heldBlockIndex: Int? = nil
    ) {
        self.id = id
        self.name = name
        self.pattern = pattern
        self.members = members
        self.pausedLiftKeys = pausedLiftKeys
        self.rotationMode = rotationMode
        self.blockWeeks = blockWeeks
        self.blockAnchor = blockAnchor
        self.heldLiftKey = heldLiftKey
        self.heldBlockIndex = heldBlockIndex
    }
}

// MARK: - Bundled catalog

/// One group as written in `StrengthMovementGroups.json`.
public struct BundledMovementGroup: Codable, Equatable {
    public let id: String
    public let name: String
    public let pattern: String
    public let memberIDs: [String]

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        id: String,
        name: String,
        pattern: String,
        memberIDs: [String]
    ) {
        self.id = id
        self.name = name
        self.pattern = pattern
        self.memberIDs = memberIDs
    }
}

/// Loads the bundled groups, resolving member ids against the library.
public enum MovementGroupCatalog {

    /// Builds groups from their JSON definitions and the library. Members
    /// the library doesn't know are dropped; a group left empty is dropped.
    /// - Parameters:
    ///   - definitions: The decoded catalog.
    ///   - library: Library entries to resolve member ids against.
    public static func groups(from definitions: [BundledMovementGroup], library: [LibraryExercise]) -> [MovementGroup] {
        let byID = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return definitions.compactMap { definition in
            let members = definition.memberIDs.compactMap { byID[$0] }.map(GroupMember.init)
            guard !members.isEmpty else { return nil }
            return MovementGroup(
                id: definition.id,
                name: definition.name,
                pattern: MovementPattern(rawValue: definition.pattern),
                members: members
            )
        }
    }

    /// Merges the built-ins with the athlete's groups. The built-ins are only
    /// the starting set: a user row with a built-in's id replaces it
    /// (copy-on-write edits), a deleted default is dropped, and the rest are
    /// added. Defaults and the athlete's own groups are ordinary groups, so
    /// all of them sort together by name.
    /// - Parameters:
    ///   - builtIns: The bundled groups.
    ///   - user: The athlete's groups, including edited built-ins.
    ///   - deletedIDs: Ids of deleted defaults (tombstones), never shown.
    public static func merged(builtIns: [MovementGroup], user: [MovementGroup], deletedIDs: Set<String> = []) -> [MovementGroup] {
        var seen = Set<String>()
        let userUnique = user.filter { seen.insert($0.id).inserted }
        let userIDs = Set(userUnique.map(\.id))
        let defaults = builtIns.filter { !userIDs.contains($0.id) }
        return (defaults + userUnique)
            .filter { !deletedIDs.contains($0.id) }
            .sorted { lhs, rhs in
                let order = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
                return order == .orderedSame ? lhs.id < rhs.id : order == .orderedAscending
            }
    }

    /// The bundled library, decoded once (synchronously — it ships in the
    /// app), for resolving built-in members and a card's library entry.
    public static let bundledLibrary: [LibraryExercise] = {
        guard let url = Bundle.module.url(forResource: "StrengthExerciseLibrary", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return [] }
        return (try? JSONDecoder().decode([LibraryExercise].self, from: data)) ?? []
    }()

    /// The bundled groups resolved against the bundled library, loaded once.
    public static let bundled: [MovementGroup] = {
        guard let url = Bundle.module.url(forResource: "StrengthMovementGroups", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let definitions = try? JSONDecoder().decode([BundledMovementGroup].self, from: data)
        else { return [] }
        return groups(from: definitions, library: bundledLibrary)
    }()
}
