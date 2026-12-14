//
//  TrainingPlan.swift
//  TrainCore
//
//  An applied training plan (#33): a preset (or a custom plan) laid onto the
//  athlete's calendar. Cardio sessions are ordinary `Exercise` rows linked by
//  `planID`; strength cards are board slots linked the same way. The plan
//  owns where its weeks fall: `startDate` plus a list of shifts, so a
//  plan-wide nudge moves every remaining session by the same delta while a
//  single moved session keeps its own move (`PlanCalendar`).
//  CloudKit-safe: defaults everywhere, enums stored as raw strings.
//

import Foundation
import SwiftData

/// Where an applied plan is in its life.
public enum PlanStatus: String, Codable, CaseIterable {
    case active
    case finished
    case stopped
}

@Model
public final class TrainingPlan {
    public var id: UUID = UUID()
    /// The bundled preset this plan was applied from, or `nil` for a custom plan.
    public var presetID: String? = nil
    /// Display name, e.g. "First Half Marathon".
    public var name: String = ""
    /// JSON snapshot of the preset as applied, so an app update that edits
    /// the bundled preset never changes a running plan.
    public var specData: Data? = nil
    /// The first day of plan week 0, as originally laid out (start of day).
    public var startDate: Date = Date()
    /// Number of weeks, or 0 for a steady plan that repeats forever.
    public var lengthWeeks: Int = 0
    /// The race the plan builds to, when it is race-anchored.
    public var raceDate: Date? = nil
    /// When the plan was applied.
    public var appliedAt: Date = Date()
    /// The cardio plan a strength plan is attached to (#34), if any.
    public var parentPlanID: UUID? = nil
    /// Days every preset day was rotated by when applied (0–6), so a race
    /// lands on race day or the long run on the chosen weekday. Topping up
    /// a steady plan reuses it.
    public var rotation: Int = 0
    /// The plan week the athlete joined at (0-based). Above 0 when a race
    /// was closer than the plan is long: earlier weeks were skipped, never
    /// laid down, and are never reported as missed.
    public var joinedWeek: Int = 0
    /// Until when a steady plan's "more miles" nudge stays quiet (#49):
    /// set by Not Yet, and by accepting a nudge so the bigger runs get
    /// three weeks before the next one.
    public var mileageNudgeSnoozedUntil: Date? = nil
    /// The snapshot as first applied, with each plan card's sets × reps
    /// and optional flag as they were laid down (#51), so the plan page
    /// can tell the athlete's edits from the plan and Reset to Plan
    /// Default can undo them. `nil` on plans applied before it existed.
    public var appliedSpecData: Data? = nil
    /// Raw `PlanStatus`. Access through `status`.
    private var statusRaw: String = PlanStatus.active.rawValue
    /// Comma-joined raw `PlanDiscipline`s. Access through `disciplines`.
    private var disciplinesRaw: String = PlanDiscipline.cardio.rawValue
    /// JSON-encoded `[PlanShift]`. Access through `shifts`.
    private var shiftsData: Data? = nil

    /// Where the plan is in its life. Unknown raw values read as active.
    public var status: PlanStatus {
        get { PlanStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }

    /// The tracks this plan fills. Unknown raw values are dropped.
    public var disciplines: Set<PlanDiscipline> {
        get { Set(disciplinesRaw.split(separator: ",").compactMap { PlanDiscipline(rawValue: String($0)) }) }
        set { disciplinesRaw = newValue.sorted().map(\.rawValue).joined(separator: ",") }
    }

    /// Plan-wide nudges, oldest first.
    public var shifts: [PlanShift] {
        get {
            guard let shiftsData else { return [] }
            return (try? JSONDecoder().decode([PlanShift].self, from: shiftsData)) ?? []
        }
        set { shiftsData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }

    /// Whether the plan repeats forever (a steady plan).
    public var isSteady: Bool { lengthWeeks <= 0 }

    /// The preset as applied (the snapshot), or `nil` for a custom plan.
    public var preset: PlanPreset? {
        specData.flatMap { try? JSONDecoder().decode(PlanPreset.self, from: $0) }
    }

    /// The preset as first applied (`appliedSpecData`), falling back to the
    /// current snapshot for plans applied before it was kept.
    public var appliedPreset: PlanPreset? {
        appliedSpecData.flatMap { try? JSONDecoder().decode(PlanPreset.self, from: $0) } ?? preset
    }

    /// The pure calendar for this plan's weeks.
    public var calendar: PlanCalendar {
        PlanCalendar(startDate: startDate, lengthWeeks: lengthWeeks, shifts: shifts, firstWeek: joinedWeek)
    }

    /// Creates a plan.
    /// - Parameters:
    ///   - name: Display name.
    ///   - presetID: The bundled preset it came from, if any.
    ///   - startDate: The first day of plan week 0.
    ///   - lengthWeeks: Number of weeks, 0 for steady.
    ///   - disciplines: The tracks it fills.
    ///   - raceDate: The race it builds to, if race-anchored.
    ///   - specData: JSON snapshot of the applied preset.
    public init(
        name: String,
        presetID: String? = nil,
        startDate: Date,
        lengthWeeks: Int,
        disciplines: Set<PlanDiscipline>,
        raceDate: Date? = nil,
        specData: Data? = nil
    ) {
        self.id = UUID()
        self.name = name
        self.presetID = presetID
        self.startDate = startDate.startOfDay
        self.lengthWeeks = lengthWeeks
        self.raceDate = raceDate
        self.specData = specData
        self.appliedAt = Date()
        self.disciplines = disciplines
    }
}
