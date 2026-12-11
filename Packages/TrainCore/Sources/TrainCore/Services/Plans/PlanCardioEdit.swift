//
//  PlanCardioEdit.swift
//  TrainCore
//

import Foundation

// MARK: - Scoped cardio edits reach the plan's snapshot (#50)

extension PlanPreset {

    /// Carries a scoped edit of one cardio session into the preset's own
    /// weeks, so sessions laid out later (a steady plan's top-up, "Run it
    /// again") match what the athlete changed. It follows
    /// `PlanSessionEditor.carry`: only changed fields carry, distance and
    /// duration scale by the same ratio, and a day move moves the session.
    ///
    /// Sessions are matched by preset day and type. A steady preset's cycle
    /// weeks all carry the edit (they repeat forever, so "This + later" and
    /// "Whole plan" mean the same). A fixed preset carries it to every week
    /// (`wholePlan`) or to the edited week and later (`thisAndLater`).
    /// - Parameters:
    ///   - week: The edited session's 0-based plan week.
    ///   - day: Its preset day (before any rotation).
    ///   - scope: How far the edit reaches; `thisSession` changes nothing.
    ///   - before: The session's fields before the edit.
    ///   - after: Its fields after.
    ///   - newDay: The preset day it moved to, or `nil` when it didn't move
    ///     within its week.
    public mutating func carryCardioEdit(week: Int, day: Int, scope: PlanEditScope,
                                         before: PlanSessionFields, after: PlanSessionFields, newDay: Int?) {
        guard scope != .thisSession, let weeks = cardio?.weeks else { return }
        for w in weeks.indices where isSteady || scope == .wholePlan || weeks[w].week >= week + 1 {
            for s in weeks[w].sessions.indices where weeks[w].sessions[s].day == day && weeks[w].sessions[s].type == before.type.rawValue {
                carry(&cardio!.weeks[w].sessions[s], before: before, after: after, newDay: newDay)
            }
        }
    }

    /// Applies an edit's changed fields to one snapshot session.
    private func carry(_ session: inout PresetCardioSession, before: PlanSessionFields, after: PlanSessionFields, newDay: Int?) {
        if after.name != before.name { session.name = after.name }
        if after.type != before.type { session.type = after.type.rawValue }
        if after.notes != before.notes { session.notes = after.notes.isEmpty ? nil : after.notes }
        if after.isKeyWorkout != before.isKeyWorkout { session.key = after.isKeyWorkout }
        if after.isOptional != before.isOptional { session.optional = after.isOptional ? true : nil }
        if after.distanceMiles != before.distanceMiles {
            let scaled = before.distanceMiles > 0
                ? (session.distance ?? 0) * after.distanceMiles / before.distanceMiles
                : after.distanceMiles / milesPerUnit
            session.distance = scaled > 0 ? (scaled * 100).rounded() / 100 : nil
        }
        if after.durationSeconds != before.durationSeconds {
            let scaled = before.durationSeconds > 0
                ? (session.duration ?? 0) * Double(after.durationSeconds) / Double(before.durationSeconds)
                : Double(after.durationSeconds) / 60
            session.duration = scaled > 0 ? (scaled * 10).rounded() / 10 : nil
        }
        if let newDay { session.day = newDay }
    }
}

extension TrainingPlan {

    /// Carries a scoped edit of one of this plan's cardio sessions into its
    /// snapshot (`specData`), as Replace Lift does for strength. The bundled
    /// preset is never touched; a lasting personal version is a Duplicate.
    /// - Parameters:
    ///   - week: The edited session's 0-based plan week.
    ///   - dayOffset: Its day in the athlete's week (`planDayOffset`).
    ///   - scope: How far the edit reaches; `thisSession` changes nothing.
    ///   - before: The session's fields before the edit.
    ///   - after: Its fields after.
    ///   - dayDelta: Days the session moved. A move that stays inside its
    ///     week moves the snapshot session too; one across a week boundary
    ///     only moves the sessions already laid out.
    public func carryCardioEdit(week: Int, dayOffset: Int, scope: PlanEditScope,
                                before: PlanSessionFields, after: PlanSessionFields, dayDelta: Int) {
        guard scope != .thisSession, var preset else { return }
        let mod7 = { (value: Int) in ((value % 7) + 7) % 7 }
        let moved = dayOffset + dayDelta
        let newDay = dayDelta != 0 && (0...6).contains(moved) ? mod7(moved - rotation) : nil
        preset.carryCardioEdit(week: week, day: mod7(dayOffset - rotation), scope: scope,
                               before: before, after: after, newDay: newDay)
        specData = try? JSONEncoder().encode(preset)
    }
}
