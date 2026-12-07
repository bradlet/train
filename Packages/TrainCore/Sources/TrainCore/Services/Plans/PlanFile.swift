//
//  PlanFile.swift
//  TrainCore
//
//  The open `.trainplan` file: one plan, self-contained, for sharing
//  between athletes, with an agent, or with any other tool. It wraps a
//  `PlanPreset` (the same format the bundled presets ship in) with the
//  athlete's own movement groups and custom lifts that the plan names, so it
//  reads the same on a device that has never seen them. Nothing app-private
//  goes in: no CloudKit ids, no device paths, no records. The format is
//  documented in `docs/planning/TRAINING_PLANS.md` ("Plan files").
//
//  Pure and unit-tested; the import write path is `CustomPlanStore.importPlan`.
//

import Foundation
import SwiftData

/// A movement group as a plan file carries it: what it is, never the
/// athlete's rotation state (block anchors, held or paused lifts).
public struct PlanFileGroup: Codable, Equatable {
    public var id: String
    public var name: String
    public var pattern: MovementPattern?
    public var members: [GroupMember]

    /// Creates a value from each stored property.
    public init(id: String, name: String, pattern: MovementPattern? = nil, members: [GroupMember]) {
        self.id = id
        self.name = name
        self.pattern = pattern
        self.members = members
    }

    /// The portable part of a group.
    public init(_ group: MovementGroup) {
        self.init(id: group.id, name: group.name, pattern: group.pattern, members: group.members)
    }

    /// The group as the app uses it, with default rotation settings.
    public var movementGroup: MovementGroup {
        MovementGroup(id: id, name: name, pattern: pattern, members: members)
    }
}

/// Why a plan file can't be imported.
public enum PlanFileError: Error, Equatable, CustomStringConvertible {
    /// Bigger than `PlanFile.maxBytes`.
    case tooLarge
    /// Not a plan file (or damaged).
    case unreadable
    /// Written by a newer version of the format than this app reads.
    case newerFormat(Int)
    /// More weeks, sessions, cards, groups or lifts than a plan can hold.
    case tooMany(String)
    /// The plan's structure doesn't hold; each problem is one line.
    case invalid([String])

    public var description: String {
        switch self {
        case .tooLarge: "This file is too large to be a plan."
        case .unreadable: "This file isn't a Train plan, or it's damaged."
        case .newerFormat: "This plan was made with a newer version of Train. Update the app to open it."
        case .tooMany(let what): "This plan has too many \(what)."
        case .invalid(let problems): "This plan can't be used: \(problems.joined(separator: "; "))."
        }
    }
}

/// A decoded plan file and the research notes it raised. Notes never block
/// an import: the athlete owns their plans.
public struct PlanFileImport: Equatable {
    public let file: PlanFile
    /// Hallmark notes (`PresetHallmarks`), e.g. "H1: week 4 jumps 30%".
    public let notes: [String]
}

/// One plan as a shareable file.
public struct PlanFile: Codable, Equatable {

    /// The format version this app writes and reads. Changes are additive;
    /// a file with a higher version is refused rather than misread.
    public static let currentFormatVersion = 1
    /// The file extension.
    public static let fileExtension = "trainplan"
    /// The exported type identifier (declared in the app's Info.plist).
    public static let typeIdentifier = "com.bradlet.train.plan"
    /// Largest file accepted (a 2-year plan is well under this).
    public static let maxBytes = 1_000_000

    /// Caps on what one plan may hold, so a hostile or broken file can't
    /// flood the schedule.
    static let maxWeeks = 104
    static let maxSessionsPerWeek = 21
    static let maxStrengthItems = 80
    static let maxGroups = 50
    static let maxLifts = 200
    static let maxMembersPerGroup = 40

    public var formatVersion: Int
    public var exportedAt: Date
    public var plan: PlanPreset
    /// Movement groups the plan's strength items name.
    public var groups: [PlanFileGroup]
    /// The athlete's own lifts (`user-` ids) the plan or its groups name.
    public var customLifts: [LibraryExercise]

    /// Creates a value from each stored property.
    public init(formatVersion: Int = PlanFile.currentFormatVersion, exportedAt: Date, plan: PlanPreset,
                groups: [PlanFileGroup] = [], customLifts: [LibraryExercise] = []) {
        self.formatVersion = formatVersion
        self.exportedAt = exportedAt
        self.plan = plan
        self.groups = groups
        self.customLifts = customLifts
    }

    // MARK: Export

    /// A plan file for a plan, embedding the groups it names and every
    /// custom lift it or those groups name. Unknown ids are left out (the
    /// strength item's own name and metric still describe it).
    /// - Parameters:
    ///   - plan: The plan.
    ///   - groups: Every group by id (`StrengthSlotResolver.groups(in:)`).
    ///   - customLifts: The athlete's own library entries by id.
    ///   - now: The export time.
    public static func make(
        _ plan: PlanPreset,
        groups: [String: MovementGroup],
        customLifts: [String: LibraryExercise],
        now: Date = Date()
    ) -> PlanFile {
        let items = plan.strength?.base ?? []
        var groupIDs: [String] = []
        for id in items.compactMap(\.group) where !groupIDs.contains(id) { groupIDs.append(id) }
        let embeddedGroups = groupIDs.compactMap { groups[$0] }.map(PlanFileGroup.init)

        var liftIDs: [String] = []
        let named = items.compactMap(\.lift) + embeddedGroups.flatMap { $0.members.map(\.libraryID) }
        for id in named where id.hasPrefix(UserLibraryExercise.idPrefix) && !liftIDs.contains(id) { liftIDs.append(id) }
        return PlanFile(exportedAt: now, plan: plan, groups: embeddedGroups, customLifts: liftIDs.compactMap { customLifts[$0] })
    }

    /// A plan file for a plan, reading groups and custom lifts from a context.
    /// - Parameters:
    ///   - plan: The plan.
    ///   - context: The context holding the athlete's groups and lifts.
    ///   - now: The export time.
    public static func make(_ plan: PlanPreset, in context: ModelContext, now: Date = Date()) -> PlanFile {
        let lifts = ((try? context.fetch(FetchDescriptor<UserLibraryExercise>())) ?? []).map(\.libraryEntry)
        return make(
            plan,
            groups: StrengthSlotResolver.groups(in: context),
            customLifts: Dictionary(lifts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }),
            now: now
        )
    }

    /// The file's bytes: pretty-printed, sorted keys, ISO 8601 dates, so
    /// people and agents can read and diff it.
    public func encoded() throws -> Data {
        try Self.encoder.encode(self)
    }

    /// A file name for the plan, e.g. "Spring Half.trainplan".
    public var suggestedFileName: String {
        let unsafe = CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.newlines).union(.controlCharacters)
        let cleaned = plan.name.components(separatedBy: unsafe).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(cleaned.isEmpty ? "Plan" : cleaned).\(Self.fileExtension)"
    }

    // MARK: Import

    /// Reads and checks a plan file: size, format version, caps, then the
    /// plan's structure (as an athlete's own plan). Research hallmarks come
    /// back as notes, never as errors.
    /// - Parameter data: The file's bytes.
    public static func decode(_ data: Data) throws -> PlanFileImport {
        guard data.count <= maxBytes else { throw PlanFileError.tooLarge }
        guard let header = try? decoder.decode(Header.self, from: data) else { throw PlanFileError.unreadable }
        guard header.formatVersion <= currentFormatVersion else { throw PlanFileError.newerFormat(header.formatVersion) }
        guard let file = try? decoder.decode(PlanFile.self, from: data) else { throw PlanFileError.unreadable }
        guard file.plan.schemaVersion <= PlanPreset.currentSchemaVersion else { throw PlanFileError.newerFormat(file.plan.schemaVersion) }
        try file.checkCaps()

        let library = MuscleBalance.bundledLibraryByID.merging(file.customLifts.map { ($0.id, $0) }, uniquingKeysWith: { bundled, _ in bundled })
        let groups = StrengthSlotResolver.byID(MovementGroupCatalog.bundled + file.groups.map(\.movementGroup))
        let problems = PresetValidator.problems(file.plan, libraryIDs: Set(library.keys), groupIDs: Set(groups.keys), mode: .custom)
        guard problems.isEmpty else { throw PlanFileError.invalid(problems) }
        let notes = PresetHallmarks.violations(file.plan, groups: groups, library: library).map(\.description)
        return PlanFileImport(file: file, notes: notes)
    }

    /// Reads and checks the plan file at a URL — one picked in Files
    /// (security-scoped) or handed to the app by AirDrop or Messages.
    /// - Parameter url: The file's location.
    public static func read(from url: URL) throws -> PlanFileImport {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > maxBytes { throw PlanFileError.tooLarge }
        guard let data = try? Data(contentsOf: url) else { throw PlanFileError.unreadable }
        return try decode(data)
    }

    /// Whether a URL names a plan file, by its extension.
    public static func isPlanFile(_ url: URL) -> Bool {
        url.isFileURL && url.pathExtension.lowercased() == fileExtension
    }

    /// Throws `tooMany` when the file holds more than a plan can.
    private func checkCaps() throws {
        let weeks = plan.cardio?.weeks ?? []
        if plan.lengthWeeks > Self.maxWeeks || weeks.count > Self.maxWeeks { throw PlanFileError.tooMany("weeks") }
        if weeks.contains(where: { $0.sessions.count > Self.maxSessionsPerWeek }) { throw PlanFileError.tooMany("sessions in a week") }
        if (plan.strength?.base.count ?? 0) > Self.maxStrengthItems { throw PlanFileError.tooMany("strength exercises") }
        if groups.count > Self.maxGroups || groups.contains(where: { $0.members.count > Self.maxMembersPerGroup }) {
            throw PlanFileError.tooMany("movement groups")
        }
        if customLifts.count > Self.maxLifts { throw PlanFileError.tooMany("custom lifts") }
    }

    /// Just enough to read the version before the rest.
    private struct Header: Decodable { let formatVersion: Int }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
