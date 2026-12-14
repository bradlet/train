//
//  WeekEditCommitter.swift
//  TrainCore
//
//  The one write path for This Week Only. `commit` writes a confirmed
//  draft and logs a `WeekAdjustment` holding everything as it was before.
//  `revert` (Undo, and Restore of an adjusted week) puts that back exactly.
//  Cardio sessions change in place, keeping their plan link as a drag does,
//  and a skipped session is removed. Strength cards never change: a move or
//  skip is a `StrengthWeekOverride` for this week, and a plan card's
//  sets × reps and target are its `PlanWeekOverride`.
//

import Foundation
import SwiftData

/// What a revert couldn't put back.
public struct WeekRevertOutcome: Equatable, Sendable {
    /// Sessions recorded since the batch, left as they are.
    public var keptRecorded: [String] = []
}

/// Writes and reverts This Week Only batches.
public enum WeekEditCommitter {

    /// Writes a draft and logs it.
    /// - Parameters:
    ///   - draft: The confirmed changes.
    ///   - cards: Every strength card.
    ///   - sessions: Cardio sessions (at least the ones the draft touches).
    ///   - planWeek: The running strength plan's week, for plan cards' prescriptions.
    ///   - context: The context to write into.
    /// - Returns: The logged batch, for Undo.
    @discardableResult
    public static func commit(
        _ draft: WeekEditDraft,
        cards: [StrengthExercise],
        sessions: [Exercise],
        planWeek: StrengthPlanWeek?,
        in context: ModelContext
    ) -> WeekAdjustment {
        var snapshot = WeekAdjustmentSnapshot()
        let cardsByID = Dictionary(cards.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let sessionsByID = Dictionary(sessions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let weekStart = draft.weekStart

        for change in draft.cards {
            guard let card = cardsByID[change.cardID] else { continue }
            if change.skip || change.toDay != nil {
                let row = placementRow(cardID: card.id, weekStart: weekStart, in: context)
                snapshot.placements.append(PlacementSnapshot(
                    cardID: card.id, existed: row != nil, weekdayIndex: row?.weekdayIndex, skipped: row?.skipped ?? false
                ))
                let target = row ?? {
                    let created = StrengthWeekOverride(cardID: card.id, weekStart: weekStart)
                    context.insert(created)
                    return created
                }()
                target.skipped = change.skip
                target.weekdayIndex = change.skip ? nil : change.toDay
            }
            if let prescription = change.prescription, !change.skip,
               let planWeek, planWeek.owns(card), !planWeek.isHeld, let itemID = card.planItemID {
                let row = prescriptionRow(planID: planWeek.planID, itemID: itemID, week: planWeek.week, in: context)
                snapshot.prescriptions.append(PrescriptionSnapshot(
                    planID: planWeek.planID, itemID: itemID, weekIndex: planWeek.week, existed: row != nil,
                    sets: row?.sets, reps: row?.reps, target: row?.target, skipped: row?.skipped ?? false
                ))
                let target = row ?? {
                    let created = PlanWeekOverride(planID: planWeek.planID, itemID: itemID, weekIndex: planWeek.week)
                    context.insert(created)
                    return created
                }()
                target.sets = prescription.sets
                target.reps = prescription.reps
                target.target = card.isGroup ? nil : prescription.target
            }
        }

        for change in draft.sessions {
            guard let session = sessionsByID[change.exerciseID], !session.isCompleted else { continue }
            snapshot.sessions.append(CardioSessionSnapshot(session))
            if change.skip {
                context.delete(session)
                continue
            }
            if let date = change.date { session.date = date.startOfDay }
            if let name = change.name { session.name = name }
            if let type = change.type { session.type = type }
            if let miles = change.distanceMiles { session.distanceMiles = miles }
            if let seconds = change.durationSeconds { session.durationSeconds = seconds }
        }

        let adjustment = WeekAdjustment(weekStart: weekStart, snapshot: snapshot)
        context.insert(adjustment)
        return adjustment
    }

    /// Puts a batch back as it was. Sessions recorded since are left alone.
    /// - Parameters:
    ///   - adjustment: The batch.
    ///   - sessions: Every cardio session.
    ///   - context: The context to write into.
    @discardableResult
    public static func revert(_ adjustment: WeekAdjustment, sessions: [Exercise], in context: ModelContext) -> WeekRevertOutcome {
        guard !adjustment.isReverted else { return WeekRevertOutcome() }
        var outcome = WeekRevertOutcome()
        let snapshot = adjustment.snapshot
        let sessionsByID = Dictionary(sessions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        for saved in snapshot.sessions {
            if let session = sessionsByID[saved.id], !session.isDeleted {
                if session.isCompleted {
                    outcome.keptRecorded.append(session.name)
                } else {
                    saved.restore(onto: session)
                }
            } else {
                let recreated = Exercise(name: saved.name, type: ExerciseType(rawValue: saved.typeRaw) ?? .run,
                                         durationSeconds: saved.durationSeconds, distanceMiles: saved.distanceMiles,
                                         date: saved.date)
                recreated.id = saved.id
                saved.restore(onto: recreated)
                context.insert(recreated)
            }
        }

        for saved in snapshot.placements.reversed() {
            let row = placementRow(cardID: saved.cardID, weekStart: adjustment.weekStart, in: context)
            if saved.existed {
                let target = row ?? {
                    let created = StrengthWeekOverride(cardID: saved.cardID, weekStart: adjustment.weekStart)
                    context.insert(created)
                    return created
                }()
                target.weekdayIndex = saved.weekdayIndex
                target.skipped = saved.skipped
            } else if let row {
                context.delete(row)
            }
        }

        for saved in snapshot.prescriptions.reversed() {
            let row = prescriptionRow(planID: saved.planID, itemID: saved.itemID, week: saved.weekIndex, in: context)
            if saved.existed {
                let target = row ?? {
                    let created = PlanWeekOverride(planID: saved.planID, itemID: saved.itemID, weekIndex: saved.weekIndex)
                    context.insert(created)
                    return created
                }()
                target.sets = saved.sets
                target.reps = saved.reps
                target.target = saved.target
                target.skipped = saved.skipped
            } else if let row {
                context.delete(row)
            }
        }

        adjustment.isReverted = true
        return outcome
    }

    /// Every batch of the week containing `now` that's still in effect, newest first.
    public static func activeAdjustments(_ all: [WeekAdjustment], now: Date, firstWeekday: Int) -> [WeekAdjustment] {
        let start = now.startOfWeek(firstWeekday: firstWeekday)
        return all
            .filter { !$0.isReverted && Calendar.current.isDate($0.weekStart, inSameDayAs: start) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    /// Drops a card's placement override for the week containing `now`, so a
    /// template move in normal mode takes effect this week too.
    public static func clearPlacement(of card: StrengthExercise, now: Date, firstWeekday: Int, in context: ModelContext) {
        let start = now.startOfWeek(firstWeekday: firstWeekday)
        if let row = placementRow(cardID: card.id, weekStart: start, in: context) {
            context.delete(row)
        }
    }

    // MARK: Private

    private static func placementRow(cardID: UUID, weekStart: Date, in context: ModelContext) -> StrengthWeekOverride? {
        let rows = (try? context.fetch(FetchDescriptor<StrengthWeekOverride>(predicate: #Predicate { $0.cardID == cardID }))) ?? []
        return rows.first { Calendar.current.isDate($0.weekStart, inSameDayAs: weekStart) }
    }

    private static func prescriptionRow(planID: UUID, itemID: String, week: Int, in context: ModelContext) -> PlanWeekOverride? {
        let rows = (try? context.fetch(FetchDescriptor<PlanWeekOverride>(predicate: #Predicate {
            $0.planID == planID && $0.weekIndex == week
        }))) ?? []
        return rows.first { $0.itemID == itemID }
    }
}
