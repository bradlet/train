//
//  CustomPlan.swift
//  TrainCore
//
//  The athlete's own training plan: a duplicated built-in, one they wrote,
//  or a schedule backup saved automatically before applying a plan replaced
//  their sessions and cards. The plan itself is a `PlanPreset` snapshot
//  (`specData`) with a `custom-` id, so applying, previewing and the
//  "Active" badge all work exactly as for a bundled preset. Built-in presets
//  stay bundled JSON and are never written; write custom plans only through
//  `CustomPlanStore`.
//

import Foundation
import SwiftData

/// What a custom plan is.
public enum CustomPlanKind: String, Codable, CaseIterable {
    /// Written or duplicated by the athlete.
    case custom
    /// Saved automatically before a plan replaced the athlete's schedule;
    /// restoring it puts that schedule back.
    case backup
}

@Model
public final class CustomPlan {
    /// Stable identifier; the plan's `PlanPreset.id` is `custom-<id>`.
    public var id: UUID = UUID()
    /// Display name (mirrors the snapshot's `name`).
    public var name: String = ""
    /// JSON-encoded `PlanPreset`. Read through `preset`.
    public var specData: Data? = nil
    /// Raw `CustomPlanKind`. Access through `kind`.
    private var kindRaw: String = CustomPlanKind.custom.rawValue
    /// The bundled preset it was duplicated from, if any.
    public var sourcePresetID: String? = nil
    /// For a backup: the first day of the week its schedule started, so
    /// restoring puts sessions back on their original dates.
    public var anchorDate: Date? = nil
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    /// What the plan is. Unknown raw values read as custom.
    public var kind: CustomPlanKind {
        get { CustomPlanKind(rawValue: kindRaw) ?? .custom }
        set { kindRaw = newValue.rawValue }
    }

    /// Whether this is an automatic schedule backup.
    public var isBackup: Bool { kind == .backup }

    /// The plan, decoded from its snapshot; `nil` if it can't be read.
    public var preset: PlanPreset? {
        specData.flatMap { try? JSONDecoder().decode(PlanPreset.self, from: $0) }
    }

    /// The `PlanPreset.id` a custom plan with this row's id carries.
    public var presetID: String { PlanPreset.customIDPrefix + id.uuidString }

    /// Creates a custom plan.
    /// - Parameters:
    ///   - name: Display name.
    ///   - kind: Custom or backup.
    ///   - specData: The encoded `PlanPreset`.
    ///   - sourcePresetID: The built-in it was duplicated from.
    ///   - anchorDate: A backup's original first week.
    ///   - createdAt: Creation time.
    public init(
        id: UUID = UUID(),
        name: String,
        kind: CustomPlanKind = .custom,
        specData: Data? = nil,
        sourcePresetID: String? = nil,
        anchorDate: Date? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.kindRaw = kind.rawValue
        self.specData = specData
        self.sourcePresetID = sourcePresetID
        self.anchorDate = anchorDate
        self.createdAt = createdAt
        self.updatedAt = createdAt
    }
}
