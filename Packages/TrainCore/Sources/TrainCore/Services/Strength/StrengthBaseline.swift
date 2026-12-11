//
//  StrengthBaseline.swift
//  TrainCore
//
//  Fresh-start targets (#47). After a long break (pregnancy, injury, time
//  off) old records are stale, so a fresh-start plan seeds no targets.
//  Instead each lift's first full session in the plan becomes its target:
//  still the athlete's own number, never invented.
//

import Foundation
import SwiftData

public enum StrengthBaseline {

    /// Clears a card's target and marks it waiting for its first session.
    public static func awaitFirstSession(_ card: StrengthExercise, in context: ModelContext, now: Date = Date()) {
        if card.targetValue != nil {
            StrengthTargetEditor.setTarget(nil, on: card, metric: StrengthLiftRegistry.metric(for: card, in: context), in: context, now: now)
        }
        card.awaitsBaseline = true
    }

    /// After a record is saved: when its card waits for a baseline and the
    /// session was a full one with a value, that value becomes the target,
    /// rebased so the record's plan week asks for it. Light sessions and
    /// "done" records never set it. Call from every save path, next to
    /// `StrengthLiftRegistry.rememberDefaults`.
    /// - Parameters:
    ///   - record: The record that was saved.
    ///   - context: The context to read the card and plan from.
    ///   - now: When the target is set.
    public static func adopt(after record: StrengthRecord, in context: ModelContext, now: Date = Date()) {
        guard !record.isLight, let value = record.value, let slotID = record.slotID else { return }
        let cards = (try? context.fetch(FetchDescriptor<StrengthExercise>(predicate: #Predicate { $0.id == slotID }))) ?? []
        guard let card = cards.first, card.awaitsBaseline, !card.isGroup,
              record.metric == StrengthLiftRegistry.metric(for: card, in: context) else { return }
        var base = value
        if let planID = card.planID, let week = record.planWeekIndex,
           let plan = (try? context.fetch(FetchDescriptor<TrainingPlan>(predicate: #Predicate { $0.id == planID })))?.first,
           let preset = plan.preset {
            let metricUnits = (try? context.fetch(FetchDescriptor<AppConfiguration>()).first?.useMetricUnits) ?? false
            base = StrengthPlanWeek.baseTarget(asking: value, for: card, preset: preset, week: week,
                                               metric: record.metric, useMetricUnits: metricUnits)
        }
        StrengthTargetEditor.setTarget(base, on: card, metric: record.metric, in: context, now: now)
    }
}
