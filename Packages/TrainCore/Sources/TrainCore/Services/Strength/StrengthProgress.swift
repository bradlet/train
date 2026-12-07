//
//  StrengthProgress.swift
//  TrainCore
//
//  The pure rules behind Strength → Progress (#16): one summary per lift
//  with history (sparkline, latest, best, last done), the lift list's
//  sections and search, per-measurement chart series with personal-best
//  markers, the week's headline, a movement group's rotation strip, and
//  record edits. Unit-tested; views only lay these out.
//

import Foundation
import SwiftData

/// One lift in the Progress list.
public struct LiftSummary: Identifiable, Equatable {
    public let liftKey: String
    public let name: String
    public let muscleGroup: MuscleGroup
    /// The lift's metric (its latest record's when the lift row is missing).
    public let metric: LiftMetric
    /// The measurement the summary is about: the lift's default, else its
    /// latest valued record's. `nil` for time and distance.
    public let measurement: LiftMeasurement?
    /// The most recent valued record's value in that metric and measurement.
    public let latestValue: Double?
    /// Whether that latest record was a light session, so a dip reads as
    /// the athlete's easy day, not a regression.
    public var latestIsLight: Bool = false
    /// The best value in that metric and measurement.
    public let bestValue: Double?
    /// The most recent record of any kind (a "done" counts).
    public let lastDone: Date
    /// How many records the lift has.
    public let recordCount: Int
    /// Recent values in that metric and measurement, oldest first (at most
    /// `StrengthProgress.sparklineLength`).
    public let sparkline: [Double]
    /// Whether the lift counts toward training (#17).
    public var countsTowardTraining: Bool = true

    public var id: String { liftKey }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        liftKey: String,
        name: String,
        muscleGroup: MuscleGroup,
        metric: LiftMetric,
        measurement: LiftMeasurement?,
        latestValue: Double?,
        bestValue: Double?,
        lastDone: Date,
        recordCount: Int,
        sparkline: [Double],
        countsTowardTraining: Bool = true,
        latestIsLight: Bool = false
    ) {
        self.liftKey = liftKey
        self.name = name
        self.muscleGroup = muscleGroup
        self.metric = metric
        self.measurement = measurement
        self.latestValue = latestValue
        self.bestValue = bestValue
        self.lastDone = lastDone
        self.recordCount = recordCount
        self.sparkline = sparkline
        self.countsTowardTraining = countsTowardTraining
        self.latestIsLight = latestIsLight
    }
}

/// One point of a lift chart.
public struct LiftChartPoint: Identifiable, Equatable {
    public let id: UUID
    public let date: Date
    public let value: Double
    /// Whether this record set a new best when it was logged.
    public let isPersonalBest: Bool
    /// Whether the athlete logged it as a light session (drawn hollow).
    public var isLight: Bool = false

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        id: UUID,
        date: Date,
        value: Double,
        isPersonalBest: Bool,
        isLight: Bool = false
    ) {
        self.id = id
        self.date = date
        self.value = value
        self.isPersonalBest = isPersonalBest
        self.isLight = isLight
    }
}

/// One line of a lift chart: a measurement's valued records, oldest first.
public struct LiftChartSeries: Identifiable, Equatable {
    /// `nil` for time and distance, which have one series.
    public let measurement: LiftMeasurement?
    public let points: [LiftChartPoint]

    public var id: String { measurement?.rawValue ?? "value" }
    /// Legend label.
    public var label: String { measurement?.displayName ?? "Value" }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        measurement: LiftMeasurement?,
        points: [LiftChartPoint]
    ) {
        self.measurement = measurement
        self.points = points
    }
}

/// Pure Strength → Progress rules.
public enum StrengthProgress {

    /// Points in a list row's sparkline.
    public static let sparklineLength = 12

    // MARK: Lift list

    /// A summary for every lift with at least one record — including lifts
    /// no longer on the board — most recently done first.
    /// - Parameters:
    ///   - lifts: All lifts (duplicates resolve to the oldest).
    ///   - records: All records.
    public static func summaries(lifts: [StrengthLift], records: [StrengthRecord]) -> [LiftSummary] {
        let byKey = Dictionary(grouping: records, by: \.liftKey)
        return byKey.compactMap { key, history -> LiftSummary? in
            let newestFirst = history.sorted { $0.date > $1.date }
            guard let newest = newestFirst.first else { return nil }
            let lift = StrengthLiftRegistry.lift(forKey: key, in: lifts)
            let metric = lift?.primaryMetric ?? newest.metric
            let measurement: LiftMeasurement? = metric.usesMeasurement
                ? (lift?.defaultMeasurement
                   ?? newestFirst.first { $0.metric == metric && $0.value != nil }?.measurement
                   ?? .starting)
                : nil
            let matching = newestFirst.filter { record in
                record.metric == metric && record.value != nil
                    && (!metric.usesMeasurement || record.measurement == measurement)
            }
            let values = matching.compactMap(\.value)
            return LiftSummary(
                liftKey: key,
                name: lift?.name ?? displayName(forKey: key),
                muscleGroup: lift?.muscleGroup ?? .other,
                metric: metric,
                measurement: measurement,
                latestValue: values.first,
                bestValue: values.max(),
                lastDone: newest.date,
                recordCount: history.count,
                sparkline: Array(values.prefix(sparklineLength).reversed()),
                countsTowardTraining: lift?.countsTowardTraining ?? true,
                latestIsLight: matching.first?.isLight ?? false
            )
        }
        .sorted { $0.lastDone > $1.lastDone }
    }

    /// A readable name for a key with no lift row: the library entry's name,
    /// or the name a "name:" key was made from.
    public static func displayName(forKey key: String) -> String {
        if key.hasPrefix(StrengthLiftKey.namePrefix) {
            return String(key.dropFirst(StrengthLiftKey.namePrefix.count)).capitalized
        }
        return MovementGroupCatalog.bundledLibrary.first { $0.id == key }?.name ?? key
    }

    /// The list's sections: lifts matching the search and muscle-group
    /// filter, grouped by muscle group in `MuscleGroup` order, each section
    /// by name.
    /// - Parameters:
    ///   - summaries: All summaries.
    ///   - searchText: Name filter (case-insensitive); empty matches all.
    ///   - muscleGroup: Group filter; `nil` matches all.
    public static func sections(
        _ summaries: [LiftSummary],
        searchText: String,
        muscleGroup: MuscleGroup?
    ) -> [(group: MuscleGroup, lifts: [LiftSummary])] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        let shown = summaries.filter { summary in
            (muscleGroup == nil || summary.muscleGroup == muscleGroup)
                && (query.isEmpty || summary.name.localizedCaseInsensitiveContains(query))
        }
        return MuscleGroup.allCases.compactMap { group in
            let lifts = shown.filter { $0.muscleGroup == group }.sorted { $0.name < $1.name }
            return lifts.isEmpty ? nil : (group, lifts)
        }
    }

    // MARK: Lift detail

    /// The ids of records that set a new best when logged: walking records
    /// in date order, a valued record beating every earlier valued record
    /// of its metric and measurement (the first value is not a best — the
    /// same rule as the save-time "New best" banner).
    /// - Parameter records: One lift's records.
    public static func personalBests(_ records: [StrengthRecord]) -> Set<UUID> {
        var best: [String: Double] = [:]
        var result = Set<UUID>()
        for record in records.sorted(by: { $0.date < $1.date }) {
            guard let value = record.value else { continue }
            let key = record.metric.rawValue + "|" + (record.measurement?.rawValue ?? "")
            if let previous = best[key] {
                if value > previous {
                    result.insert(record.id)
                    best[key] = value
                }
            } else {
                best[key] = value
            }
        }
        return result
    }

    /// Chart series for a lift in one metric: a line per measurement (in
    /// `LiftMeasurement` order), valued records only — a "done" record is a
    /// gap, never 0. Records since `since` only, when given.
    /// - Parameters:
    ///   - records: One lift's records.
    ///   - metric: The metric to chart.
    ///   - since: The earliest date to include, or `nil` for all.
    public static func series(_ records: [StrengthRecord], metric: LiftMetric, since: Date? = nil) -> [LiftChartSeries] {
        let bests = personalBests(records)
        let shown = records
            .filter { $0.metric == metric && $0.value != nil && (since == nil || $0.date >= since!) }
            .sorted { $0.date < $1.date }
        let measurements: [LiftMeasurement?] = metric.usesMeasurement ? LiftMeasurement.allCases.map { $0 } : [nil]
        return measurements.compactMap { measurement in
            let points = shown
                .filter { !metric.usesMeasurement || $0.measurement == measurement }
                .map { LiftChartPoint(id: $0.id, date: $0.date, value: $0.value!, isPersonalBest: bests.contains($0.id), isLight: $0.isLight) }
            return points.isEmpty ? nil : LiftChartSeries(measurement: measurement, points: points)
        }
    }

    // MARK: Summary

    /// This week's strength headline: lift records and distinct training
    /// days, leaving out lifts opted out of training (#17).
    /// - Parameters:
    ///   - records: All records.
    ///   - now: The current moment.
    ///   - firstWeekday: Calendar weekday convention (1=Sunday ... 7=Saturday).
    ///   - excludedLiftKeys: Lifts that don't count toward training.
    public static func thisWeek(
        _ records: [StrengthRecord],
        now: Date,
        firstWeekday: Int,
        excludedLiftKeys: Set<String> = []
    ) -> (lifts: Int, days: Int) {
        let week = StrengthWeek.interval(containing: now, firstWeekday: firstWeekday)
        let inWeek = records.filter {
            $0.date >= week.start && $0.date < week.end && !excludedLiftKeys.contains($0.liftKey)
        }
        let days = Set(inWeek.map { Calendar.current.startOfDay(for: $0.date) })
        return (inWeek.count, days.count)
    }

    // MARK: Groups

    /// How often each member of a group was done in the last `weeks` weeks,
    /// in member order — the group's rotation strip. A zero highlights a
    /// member the rotation hasn't reached.
    /// - Parameters:
    ///   - group: The group.
    ///   - records: All records.
    ///   - now: The current moment.
    ///   - weeks: How far back to count.
    public static func rotationCounts(
        _ group: MovementGroup,
        records: [StrengthRecord],
        now: Date,
        weeks: Int = 8
    ) -> [(member: GroupMember, count: Int)] {
        let since = Calendar.current.date(byAdding: .day, value: -weeks * 7, to: now) ?? now
        let recent = records.filter { $0.date >= since && $0.date <= now }
        let counts = Dictionary(grouping: recent, by: \.liftKey).mapValues(\.count)
        return group.members.map { ($0, counts[$0.liftKey] ?? 0) }
    }

    /// Groups any of whose members have history, for the list's Groups
    /// section, by name.
    public static func groupsWithHistory(_ groups: [MovementGroup], records: [StrengthRecord]) -> [MovementGroup] {
        let keys = Set(records.map(\.liftKey))
        return groups.filter { group in group.members.contains { keys.contains($0.liftKey) } }
            .sorted { $0.name < $1.name }
    }
}

// MARK: - Editing

/// The one mutation path for an existing strength record (mirrors
/// `WorkoutEditor`): edits go through a `StrengthRecordDraft`, so the
/// record sheet and the edit sheet parse values the same way.
public enum StrengthRecordEditor {

    /// A draft holding a record's current values, for the edit form.
    /// - Parameters:
    ///   - record: The record to edit.
    ///   - useMetricUnits: Whether values show in metric units.
    public static func draft(for record: StrengthRecord, useMetricUnits: Bool) -> StrengthRecordDraft {
        var draft = StrengthRecordDraft(metric: record.metric, date: record.date)
        if let value = record.value { draft.setValue(stored: value, useMetricUnits: useMetricUnits) }
        draft.measurement = record.measurement ?? .starting
        draft.setsText = record.sets.map(String.init) ?? ""
        draft.notes = record.notes
        draft.isLight = record.isLight
        return draft
    }

    /// Writes a valid draft back onto the record. Returns `false` (and
    /// changes nothing) when the draft's value is invalid. The lift, card
    /// and metric are never changed.
    /// - Parameters:
    ///   - draft: The edited values.
    ///   - record: The record to update.
    ///   - useMetricUnits: Whether values were entered in metric units.
    @discardableResult
    public static func apply(_ draft: StrengthRecordDraft, to record: StrengthRecord, useMetricUnits: Bool) -> Bool {
        guard draft.canSave(useMetricUnits: useMetricUnits) else { return false }
        let value: Double?
        switch draft.entry(useMetricUnits: useMetricUnits) {
        case .invalid: return false
        case .done: value = nil
        case .value(let parsed): value = parsed
        }
        record.date = draft.date
        record.value = value
        record.measurement = value != nil && record.metric.usesMeasurement ? draft.measurement : nil
        record.sets = value != nil && record.metric == .reps ? draft.sets : nil
        record.notes = draft.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        record.isLight = draft.isLight
        return true
    }

    /// Deletes a record.
    public static func delete(_ record: StrengthRecord, in context: ModelContext) {
        context.delete(record)
    }
}
