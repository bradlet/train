//
//  ScheduleBackup.swift
//  TrainCore
//
//  Applying a plan replaces the athlete's schedule in the plan's tracks —
//  cardio plans the cardio sessions inside the plan's span, strength plans
//  the strength board, hybrids both — after saving what it replaces as a
//  custom plan, "Schedule backup Dec 3, 2026". Restoring that backup puts
//  the sessions and cards back as the athlete's own, so an apply can always
//  be undone. Recorded sessions and strength records are never touched.
//
//  Pure where it can be (`ScheduleReplacement.make`, `ScheduleBackup.preset`)
//  and unit-tested.
//

import Foundation
import SwiftData

/// What applying a plan would replace in the athlete's schedule.
public struct ScheduleReplacement {
    /// The tracks being replaced.
    public let disciplines: Set<PlanDiscipline>
    /// First day of the replaced span (start of day).
    public let spanStart: Date
    /// Day after the replaced span (exclusive).
    public let spanEnd: Date
    /// Unrecorded cardio sessions inside the span.
    public let sessions: [Exercise]
    /// Active board cards the plan doesn't take over.
    public let cards: [StrengthExercise]

    /// Whether nothing would be replaced (no backup, no confirmation).
    public var isEmpty: Bool { sessions.isEmpty && cards.isEmpty }

    /// Works out what a plan would replace.
    ///
    /// - Cardio (a cardio or hybrid plan): every unrecorded session from the
    ///   day the athlete joins the plan (`PlanLayout.joinDate`) through its
    ///   last (a steady plan: its materialised horizon), whether the
    ///   athlete's own or another plan's.
    /// - Strength (a strength or hybrid plan): every active card on the
    ///   board — except the athlete's own cards the plan will take over
    ///   (same lift or group on the same day), which keep their history.
    ///   Offloaded cards stay put.
    /// - Parameters:
    ///   - disciplines: The plan's tracks.
    ///   - layout: The plan's layout (its start, length and cards).
    ///   - sessions: Every cardio session.
    ///   - cards: Every board card.
    ///   - stoppingPlanIDs: Plans that stop to make room; their cards count
    ///     as the athlete's own, as they will be once stopped.
    public static func make(
        disciplines: Set<PlanDiscipline>,
        layout: PlanLayout,
        sessions: [Exercise],
        cards: [StrengthExercise],
        stoppingPlanIDs: Set<UUID> = []
    ) -> ScheduleReplacement {
        let weeks = layout.lengthWeeks > 0 ? layout.lengthWeeks : PlanMaterializer.steadyHorizonWeeks
        // A plan joined mid-way (a too-soon race) takes over only from the
        // day it joins: the past is never replaced.
        let end = PlanCalendar.adding(days: 7 * weeks, to: layout.startDate.startOfDay)
        let kept = Set(layout.cards.map { laneKey(day: $0.weekdayIndex, key: planKey($0)) })
        return make(disciplines: disciplines, spanStart: layout.joinDate, spanEnd: end, sessions: sessions, cards: cards) { card in
            let own = card.planID == nil || stoppingPlanIDs.contains(card.planID!)
            // An own card the plan takes over isn't replaced.
            return !(own && kept.contains(laneKey(day: card.weekdayIndex, key: StrengthBoardCopier.planKey(card))))
        }
    }

    /// Selects the schedule over a span the athlete picks — what "Share my
    /// schedule" snapshots: unrecorded cardio sessions from `spanStart`'s
    /// day for `weeks` weeks, and every active board card. Nothing is
    /// removed; this only chooses.
    /// - Parameters:
    ///   - disciplines: The tracks to include.
    ///   - spanStart: The first day (any time of day).
    ///   - weeks: How many weeks to include (at least one).
    ///   - sessions: Every cardio session.
    ///   - cards: Every board card.
    public static func make(
        disciplines: Set<PlanDiscipline>,
        spanStart: Date,
        weeks: Int,
        sessions: [Exercise],
        cards: [StrengthExercise]
    ) -> ScheduleReplacement {
        let start = spanStart.startOfDay
        let end = PlanCalendar.adding(days: 7 * max(1, weeks), to: start)
        return make(disciplines: disciplines, spanStart: start, spanEnd: end, sessions: sessions, cards: cards) { _ in true }
    }

    /// The selection both entry points share: unrecorded sessions in
    /// `[spanStart, spanEnd)` and active cards `includeCard` accepts, each
    /// only when its track is included.
    private static func make(
        disciplines: Set<PlanDiscipline>,
        spanStart: Date,
        spanEnd: Date,
        sessions: [Exercise],
        cards: [StrengthExercise],
        includeCard: (StrengthExercise) -> Bool
    ) -> ScheduleReplacement {
        let selectedSessions = disciplines.contains(.cardio)
            ? sessions.filter { !$0.isCompleted && $0.date >= spanStart && $0.date < spanEnd }.sorted { $0.date < $1.date }
            : []
        let selectedCards = disciplines.contains(.strength)
            ? cards.filter { !$0.isOffloaded && includeCard($0) }
                .sorted { ($0.weekdayIndex, $0.sortOrder) < ($1.weekdayIndex, $1.sortOrder) }
            : []
        return ScheduleReplacement(disciplines: disciplines, spanStart: spanStart, spanEnd: spanEnd, sessions: selectedSessions, cards: selectedCards)
    }

    /// The plan key a proposed card would have on the board.
    private static func planKey(_ card: ProposedCard) -> String {
        card.groupID.map { "group:" + $0 } ?? "lift:" + StrengthLiftKey.make(libraryID: card.libraryExerciseID, name: card.name)
    }

    private static func laneKey(day: Int, key: String) -> String { "\(day)|\(key)" }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(disciplines: Set<PlanDiscipline>, spanStart: Date, spanEnd: Date, sessions: [Exercise], cards: [StrengthExercise]) {
        self.disciplines = disciplines
        self.spanStart = spanStart
        self.spanEnd = spanEnd
        self.sessions = sessions
        self.cards = cards
    }
}

/// What restoring a backup put back.
public struct ScheduleRestoreOutcome: Equatable {
    public let sessionsAdded: Int
    public let cardsAdded: [String]
    /// Card names skipped because their lane already plans them.
    public let cardsSkipped: [String]

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(sessionsAdded: Int, cardsAdded: [String], cardsSkipped: [String]) {
        self.sessionsAdded = sessionsAdded
        self.cardsAdded = cardsAdded
        self.cardsSkipped = cardsSkipped
    }
}

public enum ScheduleBackup {

    /// "Schedule backup Dec 3, 2026", with " (2)", " (3)"… when that name is
    /// taken (two applies on one day).
    /// - Parameters:
    ///   - date: The day the backup is made.
    ///   - existing: Names already in use.
    public static func name(on date: Date, existing: [String]) -> String {
        uniqueName("Schedule backup \(dateFormatter.string(from: date))", existing: existing)
    }

    /// `base`, or `base (2)`, `base (3)`… when that name is taken.
    /// - Parameters:
    ///   - base: The preferred name.
    ///   - existing: Names already in use.
    static func uniqueName(_ base: String, existing: [String]) -> String {
        let taken = Set(existing)
        guard taken.contains(base) else { return base }
        var index = 2
        while taken.contains("\(base) (\(index))") { index += 1 }
        return "\(base) (\(index))"
    }

    /// The backup name the next backup made today would get.
    /// - Parameters:
    ///   - context: The context holding existing custom plans.
    ///   - now: Today.
    public static func nextName(in context: ModelContext, now: Date = Date()) -> String {
        name(on: now, existing: ((try? context.fetch(FetchDescriptor<CustomPlan>())) ?? []).map(\.name))
    }

    /// The replaced schedule as a plan: sessions become cardio weeks (days
    /// counted from the athlete's week start, distances in miles), cards
    /// become the strength week, keeping sets × reps, targets and notes. A
    /// strength-only backup is steady (the board is a weekly template).
    /// `nil` when there is nothing to back up.
    /// - Parameters:
    ///   - replacement: What is being replaced.
    ///   - name: The backup's name.
    ///   - firstWeekday: The athlete's week start (1=Sunday … 7=Saturday).
    ///   - metric: A card's lift metric.
    ///   - lengthWeeks: The cardio track's length when it should cover more
    ///     weeks than its last session (a snapshot's trailing rest weeks);
    ///     `nil` ends it on the last session's week.
    ///   - now: When the backup is made.
    public static func preset(
        from replacement: ScheduleReplacement,
        name: String,
        firstWeekday: Int,
        metric: (StrengthExercise) -> LiftMetric,
        lengthWeeks requestedWeeks: Int? = nil,
        now: Date = Date()
    ) -> PlanPreset? {
        guard !replacement.isEmpty else { return nil }
        let anchor = anchorDate(for: replacement, firstWeekday: firstWeekday)

        var cardio: PresetCardio?
        var lengthWeeks = 0
        if !replacement.sessions.isEmpty {
            var weeks: [Int: [PresetCardioSession]] = [:]
            for session in replacement.sessions {
                let days = PlanCalendar.days(from: anchor, to: session.date)
                weeks[days / 7, default: []].append(PresetCardioSession(
                    day: days % 7,
                    type: session.type.rawValue,
                    name: session.name,
                    distance: session.distanceMiles > 0 ? session.distanceMiles : nil,
                    duration: session.durationSeconds > 0 ? Double(session.durationSeconds) / 60 : nil,
                    key: session.isKeyWorkout ? true : nil,
                    notes: session.notes.isEmpty ? nil : session.notes,
                    optional: session.isOptional ? true : nil
                ))
            }
            lengthWeeks = max((weeks.keys.max() ?? 0) + 1, requestedWeeks ?? 0)
            cardio = PresetCardio(weeks: (0..<lengthWeeks).map { PresetCardioWeek(week: $0 + 1, sessions: weeks[$0] ?? []) })
        }

        var strength: PresetStrength?
        if !replacement.cards.isEmpty {
            strength = PresetStrength(base: replacement.cards.enumerated().map { index, card in
                PresetStrengthItem(
                    id: "item-\(index + 1)",
                    day: mod7(card.weekdayIndex - (firstWeekday - 1)),
                    lift: card.isGroup ? nil : card.libraryExerciseID,
                    group: card.groupID,
                    sets: card.plannedSets,
                    reps: card.plannedReps,
                    notes: card.notes.isEmpty ? nil : card.notes,
                    name: card.name,
                    muscleGroup: card.muscleGroup.rawValue,
                    metric: card.isGroup ? nil : metric(card),
                    target: card.isGroup ? nil : card.targetValue,
                    optional: card.isOptional ? true : nil,
                    superset: card.supersetGroup
                )
            })
        }

        let disciplines = [PlanDiscipline.cardio, .strength].filter { $0 == .cardio ? cardio != nil : strength != nil }
        var parts: [String] = []
        if !replacement.sessions.isEmpty { parts.append(count(replacement.sessions.count, "cardio session")) }
        if !replacement.cards.isEmpty { parts.append(count(replacement.cards.count, "strength card")) }
        return PlanPreset(
            schemaVersion: PlanPreset.currentSchemaVersion,
            id: PlanPreset.customIDPrefix + UUID().uuidString,
            version: 1,
            name: name,
            persona: "",
            disciplines: disciplines,
            level: .foundational,
            prerequisites: [],
            tagline: "Your schedule as it was before \(dateFormatter.string(from: now)).",
            summary: "Saved automatically when a plan replaced it: \(parts.joined(separator: " and ")). Restore it to put them back.",
            goodFit: [],
            notFor: [],
            anchor: .start,
            lengthWeeks: lengthWeeks,
            unit: cardio == nil ? nil : "mi",
            phases: [PlanPhase(name: lengthWeeks == 0 ? .steady : .base, weeks: [1, max(1, lengthWeeks)])],
            cardio: cardio,
            strength: strength
        )
    }

    /// The first day of the week the replaced span starts in.
    public static func anchorDate(for replacement: ScheduleReplacement, firstWeekday: Int) -> Date {
        replacement.spanStart.startOfWeek(firstWeekday: firstWeekday).startOfDay
    }

    /// Saves the replaced schedule as a backup custom plan. `nil` when
    /// nothing is replaced.
    /// - Parameters:
    ///   - replacement: What is being replaced.
    ///   - firstWeekday: The athlete's week start.
    ///   - context: The context to write to.
    ///   - now: When the backup is made.
    @discardableResult
    public static func save(_ replacement: ScheduleReplacement, firstWeekday: Int, in context: ModelContext, now: Date = Date()) -> CustomPlan? {
        guard let preset = preset(
            from: replacement,
            name: nextName(in: context, now: now),
            firstWeekday: firstWeekday,
            metric: { StrengthLiftRegistry.metric(for: $0, in: context) },
            now: now
        ) else { return nil }
        return CustomPlanStore.insert(preset, kind: .backup, anchorDate: anchorDate(for: replacement, firstWeekday: firstWeekday), in: context, now: now)
    }

    /// Removes the replaced sessions and cards (records stay, as always).
    public static func remove(_ replacement: ScheduleReplacement, in context: ModelContext) {
        replacement.sessions.forEach(context.delete)
        replacement.cards.forEach(context.delete)
    }

    /// Puts a backup's schedule back as the athlete's own: unlinked sessions
    /// from `startDate`'s week, and its cards on the board (skipping a lift
    /// or group a lane already plans), with their targets.
    /// - Parameters:
    ///   - preset: The backup (or any custom plan) to lay down.
    ///   - startDate: A day in the first week (the backup's anchor by default).
    ///   - firstWeekday: The athlete's week start.
    ///   - groups: Movement groups by id, for group card names.
    ///   - context: The context to write to.
    ///   - now: When it is restored.
    @discardableResult
    public static func restore(
        _ preset: PlanPreset,
        startDate: Date,
        firstWeekday: Int,
        groups: [String: MovementGroup] = PlanApplier.bundledGroups,
        in context: ModelContext,
        now: Date = Date()
    ) -> ScheduleRestoreOutcome {
        let layout = PlanMaterializer.layout(
            preset,
            parameters: PlanParameters(startDate: startDate, firstWeekday: firstWeekday),
            library: MuscleBalance.bundledLibraryByID,
            groups: groups
        )
        let excluded = TrainingInclusion.excludedTypes(in: context)
        for session in layout.sessions {
            context.insert(Exercise(
                name: session.name,
                type: session.type,
                durationSeconds: session.durationSeconds,
                distanceMiles: session.distanceMiles,
                notes: session.notes,
                date: session.date,
                countsTowardTraining: TrainingInclusion.counts(session.type, excluded: excluded),
                isKeyWorkout: session.isKey
            ))
        }
        let all = (try? context.fetch(FetchDescriptor<StrengthExercise>())) ?? []
        let byID = Dictionary(layout.cards.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var itemIDs: [UUID: String] = [:]
        let cards = layout.cards.map { proposed in
            let card = StrengthExercise(
                name: proposed.name,
                libraryExerciseID: proposed.libraryExerciseID,
                muscleGroup: proposed.muscleGroup,
                weekdayIndex: proposed.weekdayIndex,
                notes: proposed.notes,
                plannedSets: proposed.sets,
                plannedReps: proposed.reps,
                groupID: proposed.groupID
            )
            itemIDs[card.id] = proposed.id
            return card
        }
        let inserted = StrengthBoardInserter.append(cards, all: all, liftMetric: { byID[itemIDs[$0.id] ?? ""]?.metric }, in: context)
        for card in inserted.inserted where !card.isGroup {
            guard let proposed = byID[itemIDs[card.id] ?? ""], let target = proposed.target else { continue }
            StrengthTargetEditor.setTarget(target, on: card, metric: proposed.metric, in: context, now: now)
        }
        return ScheduleRestoreOutcome(
            sessionsAdded: layout.sessions.count,
            cardsAdded: inserted.inserted.map(\.name),
            cardsSkipped: inserted.skipped
        )
    }

    /// "1 cardio session", "3 strength cards".
    static func count(_ n: Int, _ noun: String) -> String { "\(n) \(noun)\(n == 1 ? "" : "s")" }

    private static func mod7(_ value: Int) -> Int { ((value % 7) + 7) % 7 }

    /// Cached formatter for backup names, e.g. "Dec 3, 2026".
    static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "MMM d, yyyy"
        return f
    }()
}

// MARK: - Snapshotting a schedule

/// "Share my schedule": the athlete's current schedule over a span they
/// pick, saved as one of their own plans so it can be exported, shared,
/// edited or applied like any other. Unlike a backup, nothing is removed.
public enum ScheduleSnapshot {

    /// "My schedule Dec 6, 2026", with " (2)"… when that name is taken.
    /// - Parameters:
    ///   - date: The day the snapshot is made.
    ///   - existing: Names already in use.
    public static func name(on date: Date, existing: [String]) -> String {
        ScheduleBackup.uniqueName("My schedule \(ScheduleBackup.dateFormatter.string(from: date))", existing: existing)
    }

    /// The schedule over the span as a plan: the backup conversion, a
    /// cardio track `weeks` long (trailing empty weeks stay as rest weeks)
    /// and snapshot copy. `nil` when the span holds nothing.
    /// - Parameters:
    ///   - selection: What the span holds (`ScheduleReplacement.make(…weeks:…)`).
    ///   - weeks: The span's length in weeks.
    ///   - name: The plan's name.
    ///   - firstWeekday: The athlete's week start.
    ///   - metric: A card's lift metric.
    ///   - now: When the snapshot is made.
    public static func preset(
        from selection: ScheduleReplacement,
        weeks: Int,
        name: String,
        firstWeekday: Int,
        metric: (StrengthExercise) -> LiftMetric,
        now: Date = Date()
    ) -> PlanPreset? {
        guard var preset = ScheduleBackup.preset(
            from: selection, name: name, firstWeekday: firstWeekday, metric: metric, lengthWeeks: max(1, weeks), now: now
        ) else { return nil }
        var parts: [String] = []
        if !selection.sessions.isEmpty { parts.append(ScheduleBackup.count(selection.sessions.count, "cardio session")) }
        if !selection.cards.isEmpty { parts.append(ScheduleBackup.count(selection.cards.count, "strength card")) }
        preset.tagline = "My schedule as of \(ScheduleBackup.dateFormatter.string(from: now))."
        preset.summary = "A snapshot of \(parts.joined(separator: " and "))."
        return preset
    }

    /// Saves the schedule over the span as a custom plan (removing
    /// nothing). `nil` when the span holds nothing.
    /// - Parameters:
    ///   - disciplines: The tracks to include.
    ///   - spanStart: A day in the first week; the span starts that week.
    ///   - weeks: How many weeks of cardio to include.
    ///   - firstWeekday: The athlete's week start.
    ///   - context: The context to read the schedule from and write to.
    ///   - now: When the snapshot is made.
    @discardableResult
    public static func save(
        disciplines: Set<PlanDiscipline>,
        spanStart: Date,
        weeks: Int,
        firstWeekday: Int,
        in context: ModelContext,
        now: Date = Date()
    ) -> CustomPlan? {
        let selection = ScheduleReplacement.make(
            disciplines: disciplines,
            spanStart: spanStart.startOfWeek(firstWeekday: firstWeekday),
            weeks: weeks,
            sessions: (try? context.fetch(FetchDescriptor<Exercise>())) ?? [],
            cards: (try? context.fetch(FetchDescriptor<StrengthExercise>())) ?? []
        )
        let existing = ((try? context.fetch(FetchDescriptor<CustomPlan>())) ?? []).map(\.name)
        guard let preset = preset(
            from: selection,
            weeks: weeks,
            name: name(on: now, existing: existing),
            firstWeekday: firstWeekday,
            metric: { StrengthLiftRegistry.metric(for: $0, in: context) },
            now: now
        ) else { return nil }
        return CustomPlanStore.insert(preset, kind: .custom, in: context, now: now)
    }
}

// MARK: - Swapping a schedule

/// The whole "replace my schedule" step shared by Apply and Restore: which
/// running plans stop, what is replaced, and doing it (backup first).
public enum ScheduleSwap {

    /// Whether applying needs the athlete's go-ahead: something would be
    /// replaced, or a running plan would stop.
    public static func needsConfirmation(_ replacement: ScheduleReplacement, stopping: [String]) -> Bool {
        !replacement.isEmpty || !stopping.isEmpty
    }

    /// The confirmation's message, naming what is replaced, the plans that
    /// stop and the backup the athlete can restore — neutral, factual copy.
    /// - Parameters:
    ///   - replacement: What would be replaced.
    ///   - stopping: Names of running plans that would stop.
    ///   - backupName: The backup's name.
    ///   - cardsReplacedOn: When the strength cards go, for a plan that
    ///     starts later (they stay in the week until then); `nil` = now.
    public static func confirmationMessage(_ replacement: ScheduleReplacement, stopping: [String], backupName: String,
                                           cardsReplacedOn: Date? = nil) -> String {
        var sentences: [String] = []
        if !stopping.isEmpty {
            sentences.append("\(ListFormatter.localizedString(byJoining: stopping)) will stop; what you've recorded stays.")
        }
        var parts: [String] = []
        if let first = replacement.sessions.first?.date, let last = replacement.sessions.last?.date {
            let n = replacement.sessions.count
            let range = Calendar.current.isDate(first, inSameDayAs: last)
                ? rangeFormatter.string(from: first)
                : "\(rangeFormatter.string(from: first)) – \(rangeFormatter.string(from: last))"
            parts.append("\(n) cardio session\(n == 1 ? "" : "s") (\(range))")
        }
        if !replacement.cards.isEmpty {
            let n = replacement.cards.count
            parts.append("\(n) strength card\(n == 1 ? "" : "s")")
        }
        guard !parts.isEmpty else { return sentences.joined(separator: " ") }
        let backup = "Back up first to keep them as \u{201C}\(backupName)\u{201D} in My Plans."
        if let date = cardsReplacedOn, !replacement.cards.isEmpty {
            // The cards stay in the week until the plan starts.
            let cards = parts.removeLast()
            if let sessions = parts.first { sentences.append("\(sessions) will be replaced.") }
            sentences.append("\(cards) will be replaced when the plan starts \(rangeFormatter.string(from: date)). \(backup)")
        } else {
            sentences.append("\(parts.joined(separator: " and ")) will be replaced. \(backup)")
        }
        return sentences.joined(separator: " ")
    }

    /// Cached formatter for session dates in the message, e.g. "Dec 7".
    private static let rangeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMM d")
        return f
    }()

    /// Running plans (active or paused) in the given tracks, which stop to
    /// make room (one plan per track).
    /// - Parameters:
    ///   - disciplines: The tracks being taken over.
    ///   - plans: Every plan.
    public static func plansToStop(for disciplines: Set<PlanDiscipline>, in plans: [TrainingPlan]) -> [TrainingPlan] {
        plans.filter { $0.status == .active && !$0.disciplines.isDisjoint(with: disciplines) }
    }

    /// Clears the way for a plan or a restored backup: stops the running
    /// plans in its tracks (their sessions outside the span stay as the
    /// athlete's own, their cards keep this week's targets), keeps what is
    /// replaced (saved as a backup when the athlete asks, otherwise only in
    /// the result, for Undo), then removes the replaced sessions and cards.
    /// - Parameters:
    ///   - disciplines: The tracks being taken over.
    ///   - layout: The incoming plan's layout.
    ///   - firstWeekday: The athlete's week start.
    ///   - useMetricUnits: For freezing a stopped plan's targets.
    ///   - keepBackup: Whether to save what's replaced in My Plans (#52).
    ///   - keepCardsUntilStart: For a plan (not a restored backup): when it
    ///     starts after today, its strength cards stay in the week and come
    ///     back as `retiring`, for the plan to retire on its start date.
    ///   - context: The context to write to.
    ///   - now: Today.
    @discardableResult
    public static func clear(
        for disciplines: Set<PlanDiscipline>,
        layout: PlanLayout,
        firstWeekday: Int,
        useMetricUnits: Bool,
        keepBackup: Bool = true,
        keepCardsUntilStart: Bool = false,
        in context: ModelContext,
        now: Date = Date()
    ) -> ScheduleSwapResult {
        // Stop first, so the backup holds the stopped plans' cards with
        // this week's targets, as the athlete would find them.
        for plan in plansToStop(for: disciplines, in: (try? context.fetch(FetchDescriptor<TrainingPlan>())) ?? []) {
            PlanTransitions.stop(plan, keepSessions: true, now: now, useMetricUnits: useMetricUnits, in: context)
        }
        let replacement = ScheduleReplacement.make(
            disciplines: disciplines,
            layout: layout,
            sessions: (try? context.fetch(FetchDescriptor<Exercise>())) ?? [],
            cards: (try? context.fetch(FetchDescriptor<StrengthExercise>())) ?? []
        )
        let name = ScheduleBackup.nextName(in: context, now: now)
        func snapshot(_ replacement: ScheduleReplacement) -> ReplacedSchedule? {
            ScheduleBackup.preset(
                from: replacement,
                name: name,
                firstWeekday: firstWeekday,
                metric: { StrengthLiftRegistry.metric(for: $0, in: context) },
                now: now
            ).map { ReplacedSchedule(preset: $0, anchorDate: ScheduleBackup.anchorDate(for: replacement, firstWeekday: firstWeekday)) }
        }
        // The backup holds everything replaced, even cards that go later.
        let backup = keepBackup ? snapshot(replacement).map {
            CustomPlanStore.insert($0.preset, kind: .backup, anchorDate: $0.anchorDate, in: context, now: now)
        } : nil
        let deferCards = keepCardsUntilStart && layout.startsAfter(now) && !replacement.cards.isEmpty
        let removed = deferCards
            ? ScheduleReplacement(disciplines: replacement.disciplines, spanStart: replacement.spanStart,
                                  spanEnd: replacement.spanEnd, sessions: replacement.sessions, cards: [])
            : replacement
        ScheduleBackup.remove(removed, in: context)
        // Undo puts back only what is gone now.
        return ScheduleSwapResult(backup: backup, replaced: removed.isEmpty ? nil : snapshot(removed),
                                  retiring: deferCards ? replacement.cards : [])
    }
}

/// The schedule a swap replaced, held for Undo whether or not it was
/// saved as a backup.
public struct ReplacedSchedule {
    /// What was replaced, as a plan.
    public let preset: PlanPreset
    /// The first day of its first week.
    public let anchorDate: Date

    /// Memberwise.
    public init(preset: PlanPreset, anchorDate: Date) {
        self.preset = preset
        self.anchorDate = anchorDate
    }
}

/// What `ScheduleSwap.clear` did with the schedule it replaced.
public struct ScheduleSwapResult {
    /// The backup saved in My Plans, when the athlete kept one.
    public let backup: CustomPlan?
    /// What was removed (`nil` when nothing was), for Undo.
    public let replaced: ReplacedSchedule?
    /// The strength cards replaced by a plan that starts later: still in
    /// the week, to be marked for the plan to retire on its start date
    /// (`PlanApplier.apply(retiring:)`).
    public let retiring: [StrengthExercise]

    /// Memberwise.
    public init(backup: CustomPlan?, replaced: ReplacedSchedule?, retiring: [StrengthExercise] = []) {
        self.backup = backup
        self.replaced = replaced
        self.retiring = retiring
    }
}
