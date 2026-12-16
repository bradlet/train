//
//  PlanApplier.swift
//  TrainCore
//
//  The write paths for training plans (#33): apply a preset, top up a
//  steady plan's cardio horizon, stop or undo a plan, and nudge a plan
//  earlier or later. Cardio sessions become ordinary `Exercise` rows linked
//  by `planID`; strength items join the board through `StrengthBoardInserter`
//  (duplicates skipped). Records are never touched.
//

import Foundation
import SwiftData

/// Why a plan couldn't be applied.
public enum PlanApplyError: Error, Equatable {
    /// Another active plan already fills this track (one per track).
    case trackBusy(PlanDiscipline, planName: String)
    /// A race-anchored preset needs a race date.
    case missingRaceDate
    /// Only a strength preset can attach, and only to a cardio plan with a preset.
    case cannotAttach
}

/// What applying a plan did.
public struct PlanApplyOutcome {
    public let plan: TrainingPlan
    public let sessionsAdded: Int
    public let cardsAdded: [String]
    /// The athlete's own cards the plan took over (same lift or group on
    /// the same day): their targets become the plan's starting point.
    public let cardsAdopted: [String]
    /// Card names skipped because their lane already plans them.
    public let cardsSkipped: [String]

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        plan: TrainingPlan,
        sessionsAdded: Int,
        cardsAdded: [String],
        cardsAdopted: [String],
        cardsSkipped: [String]
    ) {
        self.plan = plan
        self.sessionsAdded = sessionsAdded
        self.cardsAdded = cardsAdded
        self.cardsAdopted = cardsAdopted
        self.cardsSkipped = cardsSkipped
    }
}

public enum PlanApplier {

    /// The active (or paused) plans of a context.
    public static func livePlans(in context: ModelContext) -> [TrainingPlan] {
        ((try? context.fetch(FetchDescriptor<TrainingPlan>())) ?? [])
            .filter { $0.status == .active }
    }

    /// The active plan filling a track, if any.
    public static func activePlan(for discipline: PlanDiscipline, in plans: [TrainingPlan]) -> TrainingPlan? {
        plans.first { $0.status == .active && $0.disciplines.contains(discipline) }
    }

    /// Applies a preset: records the plan, adds its cardio sessions and its
    /// strength cards.
    /// - Parameters:
    ///   - preset: The preset.
    ///   - parameters: The athlete's answers.
    ///   - context: The context to write to.
    ///   - now: Today, for a steady plan's horizon.
    ///   - useMetricUnits: Whether the athlete uses kg (the progression step
    ///     used to start a joined plan's targets on the athlete's last value).
    ///   - reusing: Cards from an earlier run of the same plan, by item id.
    ///   - retiring: The athlete's cards the plan replaces when it starts
    ///     later (`ScheduleSwapResult.retiring`): they stay until then.
    public static func apply(
        _ preset: PlanPreset,
        parameters: PlanParameters,
        in context: ModelContext,
        now: Date = Date(),
        useMetricUnits: Bool = false,
        reusing: [String: StrengthExercise] = [:],
        retiring: [StrengthExercise] = []
    ) throws -> PlanApplyOutcome {
        if preset.anchor == .race, parameters.raceDate == nil { throw PlanApplyError.missingRaceDate }
        let live = livePlans(in: context)
        for discipline in preset.disciplines.sorted() {
            if let busy = activePlan(for: discipline, in: live) {
                throw PlanApplyError.trackBusy(discipline, planName: busy.name)
            }
        }

        let layout = PlanMaterializer.layout(preset, parameters: parameters, library: MuscleBalance.bundledLibraryByID, groups: bundledGroups)
        let plan = TrainingPlan(
            name: preset.name,
            presetID: preset.id,
            startDate: layout.startDate,
            lengthWeeks: preset.lengthWeeks,
            disciplines: Set(preset.disciplines),
            raceDate: preset.anchor == .race ? parameters.raceDate : nil,
            specData: try? JSONEncoder().encode(preset)
        )
        plan.rotation = layout.rotation
        plan.joinedWeek = layout.firstWeek
        return write(plan, layout: layout, preset: preset, in: context, now: now, useMetricUnits: useMetricUnits,
                     reusing: reusing, retiring: retiring)
    }

    /// Bundled movement groups by id.
    public static var bundledGroups: [String: MovementGroup] {
        Dictionary(MovementGroupCatalog.bundled.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Attaches a strength preset to a running cardio plan (#34): the
    /// strength track adopts the cardio plan's weeks, phases and light weeks
    /// (and its nudges), with lift days arranged around its key sessions.
    /// - Parameters:
    ///   - preset: A strength preset.
    ///   - parent: The running cardio plan.
    ///   - firstWeekday: The athlete's week start.
    ///   - strategy: The athlete's key-day strategy.
    ///   - pinned: Weekdays whose lanes must stay put.
    ///   - context: The context to write to.
    ///   - now: Today.
    ///   - useMetricUnits: Whether the athlete uses kg.
    ///   - retiring: The athlete's cards the plan replaces when it starts
    ///     later (`ScheduleSwapResult.retiring`): they stay until then.
    public static func attach(
        _ preset: PlanPreset,
        to parent: TrainingPlan,
        firstWeekday: Int,
        strategy: KeyDayStrategy,
        pinned: Set<Int>,
        in context: ModelContext,
        now: Date = Date(),
        useMetricUnits: Bool = false,
        retiring: [StrengthExercise] = []
    ) throws -> PlanApplyOutcome {
        if let busy = activePlan(for: .strength, in: livePlans(in: context)) {
            throw PlanApplyError.trackBusy(.strength, planName: busy.name)
        }
        guard let attached = HybridPlanCoupling.attachedLayout(
            strength: preset, parent: parent, firstWeekday: firstWeekday, strategy: strategy,
            pinned: pinned, groups: bundledGroups, library: MuscleBalance.bundledLibraryByID
        ) else { throw PlanApplyError.cannotAttach }
        let plan = TrainingPlan(
            name: preset.name,
            presetID: preset.id,
            startDate: parent.startDate,
            lengthWeeks: parent.lengthWeeks,
            disciplines: [.strength],
            specData: try? JSONEncoder().encode(attached.preset)
        )
        plan.parentPlanID = parent.id
        plan.shifts = parent.shifts
        // Strength joins the running plan where it is now: the weeks before
        // had no lifts to miss, and targets start on this week.
        plan.joinedWeek = max(parent.joinedWeek, parent.calendar.weekIndex(containing: now) ?? 0)
        return write(plan, layout: attached.layout, preset: attached.preset, in: context, now: now, useMetricUnits: useMetricUnits,
                     retiring: retiring)
    }

    /// Inserts a plan with its sessions and cards.
    /// - Parameter reusing: Cards from an earlier run of the same plan, by
    ///   item id ("Run it again"): they're linked again where they sit,
    ///   instead of adding new ones, and their targets are rebased.
    /// - Parameter retiring: The athlete's cards a plan that starts later
    ///   replaces (`ScheduleSwapResult.retiring`): they stay until it starts.
    private static func write(_ plan: TrainingPlan, layout: PlanLayout, preset: PlanPreset, in context: ModelContext, now: Date,
                              useMetricUnits: Bool, reusing: [String: StrengthExercise] = [:],
                              retiring: [StrengthExercise] = []) -> PlanApplyOutcome {
        context.insert(plan)

        let sessions = preset.isSteady
            ? layout.sessions.filter { $0.week < horizonEnd(for: plan, now: now) }
            : layout.sessions
        insert(sessions, plan: plan, in: context)

        let all = (try? context.fetch(FetchDescriptor<StrengthExercise>())) ?? []
        var reused: [StrengthExercise] = []
        var adopted: [StrengthExercise] = []
        var toInsert: [ProposedCard] = []
        for proposed in layout.cards {
            if let card = reusing[proposed.id] {
                // Back in the active lane where the athlete had it; the
                // plan's first phase then places it afresh.
                card.planID = plan.id
                card.planItemID = proposed.id
                card.planPhaseIndex = nil
                if card.plannedSets == nil || card.plannedReps == nil {
                    card.plannedSets = proposed.sets
                    card.plannedReps = proposed.reps
                }
                if card.isOffloaded {
                    StrengthBoardPlanner.move(card, toDay: card.weekdayIndex, offloaded: false, before: nil, in: all)
                }
                reused.append(card)
            } else if let own = adoptable(proposed, in: all, excluding: adopted) {
                own.planID = plan.id
                own.planItemID = proposed.id
                own.isOptional = proposed.isOptional
                if own.plannedSets == nil || own.plannedReps == nil {
                    own.plannedSets = proposed.sets
                    own.plannedReps = proposed.reps
                }
                adopted.append(own)
            } else {
                toInsert.append(proposed)
            }
        }
        let cards = toInsert.map { proposed in
            let card = StrengthExercise(
                name: proposed.name,
                libraryExerciseID: proposed.libraryExerciseID,
                muscleGroup: proposed.muscleGroup,
                weekdayIndex: proposed.weekdayIndex,
                plannedSets: proposed.sets,
                plannedReps: proposed.reps,
                groupID: proposed.groupID
            )
            card.notes = proposed.notes
            card.isOptional = proposed.isOptional
            card.supersetGroup = proposed.superset
            card.planID = plan.id
            card.planItemID = proposed.id
            return card
        }
        let byID = Dictionary(layout.cards.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let inserted = StrengthBoardInserter.append(cards, all: all, liftMetric: { byID[$0.planItemID ?? ""]?.metric }, in: context)
        // Supersets (#41): keys free on each day, partners side by side.
        for day in Set(inserted.inserted.map(\.weekdayIndex)) {
            Superset.rekey(inserted.inserted.filter { $0.weekdayIndex == day },
                           avoiding: StrengthBoardPlanner.lane(all, day: day, offloaded: false))
            Superset.tidy(day: day, offloaded: false, in: all + inserted.inserted)
        }
        // A custom plan's own targets (the athlete's, never invented) win;
        // the rest start from the athlete's last value.
        for card in inserted.inserted where !card.isGroup {
            guard let proposed = byID[card.planItemID ?? ""], let target = proposed.target else { continue }
            StrengthTargetEditor.setTarget(target, on: card, metric: proposed.metric, in: context, now: now)
        }
        if preset.freshStart == true {
            // After a break, old records are stale: each lift's first full
            // session in the plan sets its target instead (#47).
            for card in inserted.inserted + reused + adopted where !card.isGroup {
                StrengthBaseline.awaitFirstSession(card, in: context, now: now)
            }
        } else {
            seedTargets(inserted.inserted, preset: preset, week: plan.joinedWeek, useMetricUnits: useMetricUnits, in: context, now: now)
            seedTargets(reused, preset: preset, week: plan.joinedWeek, useMetricUnits: useMetricUnits, replacing: true, in: context, now: now)
        }
        let phaseWeek = StrengthPlanWeek.phaseWeek(plan: plan, overrides: [], now: now)
        if phaseWeek?.isBeforeStart == true {
            // The "pre" phase: the week stays the athlete's until the plan
            // starts. Its new lifts wait in Offloaded; what it replaces stays.
            PlanPhaseBoard.placeBeforeStart(new: inserted.inserted, kept: reused + adopted, in: all + inserted.inserted)
            for card in retiring { card.retiresWithPlanID = plan.id }
        } else if preset.hasPhaseChanges {
            // Lifts from a later phase start in the offloaded section.
            PlanPhaseBoard.reconcile(all + inserted.inserted, planWeek: phaseWeek)
        }
        plan.appliedSpecData = appliedSnapshot(preset, cards: inserted.inserted + reused + adopted)
        return PlanApplyOutcome(
            plan: plan,
            sessionsAdded: sessions.count,
            cardsAdded: inserted.inserted.map(\.name),
            cardsAdopted: (reused + adopted).map(\.name),
            cardsSkipped: inserted.skipped
        )
    }

    /// The snapshot as applied (#51): the preset with each plan card's base
    /// sets × reps and optional flag as laid down (an adopted card keeps
    /// the athlete's own), so only later changes read as edits.
    static func appliedSnapshot(_ preset: PlanPreset, cards: [StrengthExercise]) -> Data? {
        var applied = preset
        for card in cards {
            guard let id = card.planItemID, let index = applied.strength?.base.firstIndex(where: { $0.id == id }) else { continue }
            if let sets = card.plannedSets { applied.strength?.base[index].sets = sets }
            if let reps = card.plannedReps { applied.strength?.base[index].reps = reps }
            applied.strength?.base[index].optional = card.isOptional ? true : nil
        }
        return try? JSONEncoder().encode(applied)
    }

    /// The athlete's own (unlinked, active) card on the proposed card's day
    /// planning the same lift or group, which the plan takes over instead
    /// of adding a duplicate ("Make this a block": current targets become
    /// the program's starting point).
    public static func adoptable(_ proposed: ProposedCard, in all: [StrengthExercise], excluding taken: [StrengthExercise]) -> StrengthExercise? {
        let key = proposed.groupID.map { "group:" + $0 }
            ?? "lift:" + StrengthLiftKey.make(libraryID: proposed.libraryExerciseID, name: proposed.name)
        return all.first { card in
            card.planID == nil && !card.isOffloaded && card.weekdayIndex == proposed.weekdayIndex
                && StrengthBoardCopier.planKey(card) == key && !taken.contains { $0.id == card.id }
        }
    }

    /// Starts each new single-lift plan card's target so the week the
    /// athlete joins at asks for their own last value (week 0 for a plan
    /// started from the top; later when a too-soon race joins mid-plan).
    /// Presets never invent weights: a lift with no history stays
    /// trend-only until its first record.
    /// - Parameters:
    ///   - cards: The plan's new cards.
    ///   - preset: The applied preset, for each item's progression.
    ///   - week: The plan week the athlete joins at.
    ///   - useMetricUnits: Whether the athlete uses kg.
    ///   - replacing: Whether to rebase a card that already has a target
    ///     (a reused card); otherwise only cards without one are seeded.
    ///   - context: The context to write to.
    ///   - now: When the target is set.
    public static func seedTargets(
        _ cards: [StrengthExercise],
        preset: PlanPreset,
        week: Int = 0,
        useMetricUnits: Bool = false,
        replacing: Bool = false,
        in context: ModelContext,
        now: Date
    ) {
        for card in cards where !card.isGroup && (replacing || card.targetValue == nil) {
            let resolved = StrengthPrefill.resolve(for: card, in: context, ignoringLight: true)
            guard let value = resolved.prefill.value else { continue }
            let base = StrengthPlanWeek.baseTarget(asking: value, for: card, preset: preset, week: week,
                                                   metric: resolved.metric, useMetricUnits: useMetricUnits)
            StrengthTargetEditor.setTarget(base, on: card, metric: resolved.metric, in: context, now: now)
        }
    }

    /// Adds sessions as `Exercise` rows linked to a plan. Training
    /// inclusion follows the athlete's per-type defaults; the key flag
    /// follows the preset (the athlete can change it).
    /// - Returns: The inserted rows.
    @discardableResult
    public static func insert(_ sessions: [ProposedSession], plan: TrainingPlan, in context: ModelContext) -> [Exercise] {
        let excluded = TrainingInclusion.excludedTypes(in: context)
        return sessions.map { session in
            let exercise = Exercise(
                name: session.name,
                type: session.type,
                durationSeconds: session.durationSeconds,
                distanceMiles: session.distanceMiles,
                notes: session.notes,
                date: session.date,
                countsTowardTraining: TrainingInclusion.counts(session.type, excluded: excluded),
                isKeyWorkout: session.isKey
            )
            exercise.planID = plan.id
            exercise.planWeekIndex = session.week
            exercise.planDayOffset = session.dayOffset
            exercise.isOptional = session.isOptional
            context.insert(exercise)
            return exercise
        }
    }

    /// The plan week a steady plan's cardio should exist up to (exclusive).
    public static func horizonEnd(for plan: TrainingPlan, now: Date) -> Int {
        let calendar = plan.calendar
        let current: Int
        switch calendar.position(of: now) {
        case .week(let week): current = week
        case .before, .gap, .after: current = (0..<PlanCalendar.steadySearchLimit).last { calendar.weekStart($0) <= now.startOfDay } ?? 0
        }
        return current + PlanMaterializer.steadyHorizonWeeks
    }

    /// Tops up every running steady plan's cardio (`topUp`); ContentView
    /// calls it on launch and whenever the app comes back to the
    /// foreground, so a repeating plan never runs out of sessions.
    /// - Returns: How many sessions were added.
    @discardableResult
    public static func topUpSteadyPlans(in context: ModelContext, now: Date = Date()) -> Int {
        livePlans(in: context).filter(\.isSteady).reduce(0) { added, plan in
            added + topUp(plan, sessions: PlanShifter.sessions(of: plan, in: context), in: context, now: now)
        }
    }

    /// Keeps a steady plan's cardio materialised `steadyHorizonWeeks` ahead,
    /// adding only weeks it doesn't have yet. Returns how many sessions were added.
    @discardableResult
    public static func topUp(_ plan: TrainingPlan, sessions existing: [Exercise], in context: ModelContext, now: Date = Date()) -> Int {
        guard plan.isSteady, plan.status == .active, let preset = plan.preset, preset.cardio != nil else { return 0 }
        let have = existing.filter { $0.planID == plan.id }.compactMap(\.planWeekIndex).max().map { $0 + 1 } ?? 0
        let end = horizonEnd(for: plan, now: now)
        guard have < end else { return 0 }
        let sessions = PlanMaterializer.sessions(preset, weeks: have..<end, rotation: plan.rotation, calendar: plan.calendar)
        insert(sessions, plan: plan, in: context)
        return sessions.count
    }
}

// MARK: - Stop / undo

/// What to do with a plan's unrecorded sessions, or its cards, when it ends early.
public enum PlanRemoval {
    /// Delete them (Undo, or a clean stop).
    case removeUnrecorded
    /// Keep them as the athlete's own: just unlink them.
    case keepAsOwn
}

public enum PlanRemover {

    /// Ends a plan. Recorded sessions and strength records are always kept
    /// (a recorded session stays linked so history shows its plan week).
    /// - Parameters:
    ///   - plan: The plan.
    ///   - sessions: What happens to unrecorded cardio sessions.
    ///   - cards: What happens to the plan's board cards.
    ///   - status: The status a kept plan row ends in.
    ///   - deletePlan: Whether to delete the plan row itself (Undo of an
    ///     apply) instead of marking it with `status`.
    ///   - context: The context to write to.
    public static func end(
        _ plan: TrainingPlan,
        sessions sessionRemoval: PlanRemoval,
        cards cardRemoval: PlanRemoval,
        status: PlanStatus = .stopped,
        deletePlan: Bool = false,
        in context: ModelContext
    ) {
        let planID = plan.id
        let sessions = (try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.planID == planID }))) ?? []
        for session in sessions where !session.isCompleted {
            switch sessionRemoval {
            case .removeUnrecorded: context.delete(session)
            case .keepAsOwn: unlink(session)
            }
        }
        let cards = (try? context.fetch(FetchDescriptor<StrengthExercise>(predicate: #Predicate { $0.planID == planID }))) ?? []
        for card in cards {
            switch cardRemoval {
            case .removeUnrecorded: context.delete(card)
            case .keepAsOwn:
                card.planID = nil
                card.planItemID = nil
            }
        }
        let overrides = (try? context.fetch(FetchDescriptor<PlanWeekOverride>(predicate: #Predicate { $0.planID == planID }))) ?? []
        overrides.forEach(context.delete)
        // Ended before it started: what it would have replaced stays.
        let retiring = (try? context.fetch(FetchDescriptor<StrengthExercise>(predicate: #Predicate { $0.retiresWithPlanID == planID }))) ?? []
        for card in retiring { card.retiresWithPlanID = nil }
        if deletePlan {
            for session in sessions where session.isCompleted { unlink(session) }
            context.delete(plan)
        } else {
            plan.status = status
        }
    }

    /// Undoes an apply: removes everything the plan added that hasn't been
    /// recorded, and the plan itself.
    public static func undoApply(_ plan: TrainingPlan, in context: ModelContext) {
        end(plan, sessions: .removeUnrecorded, cards: .removeUnrecorded, deletePlan: true, in: context)
    }

    private static func unlink(_ session: Exercise) {
        session.planID = nil
        session.planWeekIndex = nil
        session.planDayOffset = nil
    }
}

// MARK: - Nudge

public enum PlanShifter {

    /// A plan's sessions.
    public static func sessions(of plan: TrainingPlan, in context: ModelContext) -> [Exercise] {
        let planID = plan.id
        return (try? context.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { $0.planID == planID }))) ?? []
    }

    /// Nudges plan weeks `fromWeek…` by `days`: records the shift and moves
    /// every unrecorded session in those weeks by the same delta, from
    /// wherever it is now — so a session the athlete moved keeps its move.
    /// Recorded sessions never move. Strength follows automatically (its
    /// week is computed from the plan calendar).
    /// - Returns: `false` when the nudge would make weeks overlap.
    @discardableResult
    public static func shift(_ plan: TrainingPlan, fromWeek: Int, byDays days: Int, sessions: [Exercise]) -> Bool {
        guard plan.calendar.canShift(fromWeek: fromWeek, byDays: days) else { return false }
        plan.shifts.append(PlanShift(fromWeek: fromWeek, days: days))
        move(sessions, of: plan, fromWeek: fromWeek, byDays: days)
        return true
    }

    /// Undoes the most recent nudge.
    /// - Returns: `false` when there is none.
    @discardableResult
    public static func undoLastShift(_ plan: TrainingPlan, sessions: [Exercise], in context: ModelContext? = nil) -> Bool {
        guard let last = plan.shifts.last else { return false }
        if last.days == 7, last.replayWeek != nil { PlanRepeat.undo(last, of: plan, sessions: sessions, in: context) }
        plan.shifts.removeLast()
        if last.days != 0 { move(sessions, of: plan, fromWeek: last.fromWeek, byDays: -last.days) }
        if last.days == 0, last.replayWeek != nil { PlanRepeat.undo(last, of: plan, sessions: sessions, in: context) }
        return true
    }

    /// Whether a session sits somewhere other than its plan day.
    public static func isMoved(_ session: Exercise, plan: TrainingPlan) -> Bool {
        guard session.planID == plan.id, let week = session.planWeekIndex, let day = session.planDayOffset else { return false }
        return plan.calendar.isMoved(date: session.date, week: week, dayOffset: day)
    }

    private static func move(_ sessions: [Exercise], of plan: TrainingPlan, fromWeek: Int, byDays days: Int) {
        for session in sessions where session.planID == plan.id && !session.isCompleted && (session.planWeekIndex ?? -1) >= fromWeek {
            session.date = Calendar.current.date(byAdding: .day, value: days, to: session.date) ?? session.date
        }
    }
}

extension PlanShifter {

    /// Running plans attached to a plan (#34), which follow its nudges.
    public static func attached(to plan: TrainingPlan, in context: ModelContext) -> [TrainingPlan] {
        PlanApplier.livePlans(in: context).filter { $0.parentPlanID == plan.id }
    }

    /// Nudges a plan and every plan attached to it by the same shift.
    /// - Returns: `false` when the nudge would make weeks overlap.
    @discardableResult
    public static func nudge(_ plan: TrainingPlan, fromWeek: Int, byDays days: Int, in context: ModelContext) -> Bool {
        guard shift(plan, fromWeek: fromWeek, byDays: days, sessions: sessions(of: plan, in: context)) else { return false }
        for child in attached(to: plan, in: context) where child.calendar.canShift(fromWeek: fromWeek, byDays: days) {
            shift(child, fromWeek: fromWeek, byDays: days, sessions: sessions(of: child, in: context))
        }
        return true
    }

    /// Undoes a plan's last nudge, and the matching nudge of attached plans.
    @discardableResult
    public static func undoNudge(_ plan: TrainingPlan, in context: ModelContext) -> Bool {
        guard let last = plan.shifts.last, undoLastShift(plan, sessions: sessions(of: plan, in: context), in: context) else { return false }
        for child in attached(to: plan, in: context) where child.shifts.last == last {
            undoLastShift(child, sessions: sessions(of: child, in: context), in: context)
        }
        return true
    }
}
