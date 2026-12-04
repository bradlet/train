//
//  PlanCopy.swift
//  TrainCore
//
//  Short descriptions of a preset for the plan library.
//

import Foundation

/// Short descriptions of a preset for the library.
public enum PlanCopy {

    /// "12 weeks · 4 runs + 2 lift days a week", "Ongoing · 3 lift days a week".
    public static func facts(_ preset: PlanPreset) -> String {
        let length = preset.isSteady ? "Ongoing" : "\(preset.lengthWeeks) weeks"
        let shape = preset.sessionsPerWeek
        var parts: [String] = []
        if shape.cardio > 0 { parts.append("\(shape.cardio) cardio") }
        if shape.strengthDays > 0 { parts.append("\(shape.strengthDays) lift day\(shape.strengthDays == 1 ? "" : "s")") }
        return parts.isEmpty ? length : "\(length) · \(parts.joined(separator: " + ")) a week"
    }

    /// A race plan's badge, e.g. "Marathon", "Half"; "Race" for a race
    /// plan with no named event; `nil` for a plan that isn't race prep.
    public static func eventBadge(_ preset: PlanPreset) -> String? {
        guard preset.isEventPlan else { return nil }
        return preset.event?.shortName ?? "Race"
    }
}
