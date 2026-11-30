//
//  TrainingPlan.swift
//  Train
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
enum PlanStatus: String, Codable, CaseIterable {
    case active
    case paused
    case finished
    case stopped
}

/// A track a plan fills. A hybrid plan fills both.
enum PlanDiscipline: String, Codable, CaseIterable, Comparable {
    case cardio
    case strength

    /// Cardio sorts before strength.
    static func < (lhs: PlanDiscipline, rhs: PlanDiscipline) -> Bool {
        lhs == .cardio && rhs == .strength
    }
}

/// One plan-wide nudge: every plan week from `fromWeek` on moves `days`
/// later (negative = earlier).
struct PlanShift: Codable, Equatable {
    /// The first plan week (0-based) the shift applies to.
    var fromWeek: Int
    /// Days the weeks move; ±7 for a whole-week nudge.
    var days: Int
}

@Model
final class TrainingPlan {
    var id: UUID = UUID()
    /// The bundled preset this plan was applied from, or `nil` for a custom plan.
    var presetID: String? = nil
    /// Display name, e.g. "First Half Marathon".
    var name: String = ""
    /// JSON snapshot of the preset as applied, so an app update that edits
    /// the bundled preset never changes a running plan.
    var specData: Data? = nil
    /// The first day of plan week 0, as originally laid out (start of day).
    var startDate: Date = Date()
    /// Number of weeks, or 0 for a steady plan that repeats forever.
    var lengthWeeks: Int = 0
    /// The race the plan builds to, when it is race-anchored.
    var raceDate: Date? = nil
    /// When the plan was applied.
    var appliedAt: Date = Date()
    /// The cardio plan a strength plan is attached to (#34), if any.
    var parentPlanID: UUID? = nil
    /// Days every preset day was rotated by when applied (0–6), so a race
    /// lands on race day or the long run on the chosen weekday. Topping up
    /// a steady plan reuses it.
    var rotation: Int = 0
    /// Raw `PlanStatus`. Access through `status`.
    private var statusRaw: String = PlanStatus.active.rawValue
    /// Comma-joined raw `PlanDiscipline`s. Access through `disciplines`.
    private var disciplinesRaw: String = PlanDiscipline.cardio.rawValue
    /// JSON-encoded `[PlanShift]`. Access through `shifts`.
    private var shiftsData: Data? = nil

    /// Where the plan is in its life. Unknown raw values read as active.
    var status: PlanStatus {
        get { PlanStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }

    /// The tracks this plan fills. Unknown raw values are dropped.
    var disciplines: Set<PlanDiscipline> {
        get { Set(disciplinesRaw.split(separator: ",").compactMap { PlanDiscipline(rawValue: String($0)) }) }
        set { disciplinesRaw = newValue.sorted().map(\.rawValue).joined(separator: ",") }
    }

    /// Plan-wide nudges, oldest first.
    var shifts: [PlanShift] {
        get {
            guard let shiftsData else { return [] }
            return (try? JSONDecoder().decode([PlanShift].self, from: shiftsData)) ?? []
        }
        set { shiftsData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }

    /// Whether the plan repeats forever (a steady plan).
    var isSteady: Bool { lengthWeeks <= 0 }

    /// The preset as applied (the snapshot), or `nil` for a custom plan.
    var preset: PlanPreset? {
        specData.flatMap { try? JSONDecoder().decode(PlanPreset.self, from: $0) }
    }

    /// The pure calendar for this plan's weeks.
    var calendar: PlanCalendar {
        PlanCalendar(startDate: startDate, lengthWeeks: lengthWeeks, shifts: shifts)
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
    init(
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
