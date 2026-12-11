//
//  PlanPreferences.swift
//  TrainCore
//
//  A plan can suggest settings that fit it (#46): which cardio types count
//  toward training, which are key by default, the week start, and which of
//  its lifts count toward training. Apply shows only the suggestions that
//  differ from the athlete's own settings; nothing changes unless they
//  confirm, and importing a plan never changes settings.
//

import Foundation
import SwiftData

/// Settings a plan suggests. Every part is optional and partial: only the
/// types, lifts and values named are suggested.
public struct PlanPreferences: Codable, Equatable {
    /// `ExerciseType` raw value → whether it counts toward training (My Training).
    public var training: [String: Bool]?
    /// `ExerciseType` raw value → whether it's a key workout by default.
    public var keyWorkouts: [String: Bool]?
    /// The week start (1 = Sunday … 7 = Saturday).
    public var weekStartDay: Int?
    /// Library lift id → whether the lift counts toward training.
    public var liftTraining: [String: Bool]?

    /// Memberwise.
    public init(training: [String: Bool]? = nil, keyWorkouts: [String: Bool]? = nil,
                weekStartDay: Int? = nil, liftTraining: [String: Bool]? = nil) {
        self.training = training
        self.keyWorkouts = keyWorkouts
        self.weekStartDay = weekStartDay
        self.liftTraining = liftTraining
    }
}

/// One suggested setting that differs from the athlete's.
public struct PlanPreferenceChange: Identifiable, Equatable {
    public enum Kind: Hashable {
        case training(ExerciseType, counts: Bool)
        case keyWorkout(ExerciseType, isKey: Bool)
        case weekStart(Int)
        case liftTraining(liftKey: String, counts: Bool)
    }

    public let kind: Kind
    /// What it's about, e.g. "Walk counts toward training".
    public let title: String
    /// The athlete's current value, e.g. "No".
    public let current: String
    /// The plan's suggestion, e.g. "Yes".
    public let suggested: String

    public var id: Kind { kind }

    /// Memberwise.
    public init(kind: Kind, title: String, current: String, suggested: String) {
        self.kind = kind
        self.title = title
        self.current = current
        self.suggested = suggested
    }
}

public enum PlanPreferenceDiff {

    /// The plan's suggestions that differ from the athlete's settings, in a
    /// steady order (training, key workouts, week start, lifts).
    /// - Parameters:
    ///   - preferences: What the plan suggests.
    ///   - excluded: Types that don't count toward training now.
    ///   - keyTypes: Types that are key by default now.
    ///   - weekStartDay: The week start now (1 = Sunday).
    ///   - lifts: The athlete's lifts (a lift they don't have counts).
    ///   - liftName: A library lift's display name.
    public static func changes(_ preferences: PlanPreferences?, excluded: Set<ExerciseType>, keyTypes: Set<ExerciseType>,
                               weekStartDay: Int, lifts: [StrengthLift], liftName: (String) -> String) -> [PlanPreferenceChange] {
        guard let preferences else { return [] }
        var changes: [PlanPreferenceChange] = []
        for (raw, counts) in (preferences.training ?? [:]).sorted(by: { $0.key < $1.key }) {
            guard let type = ExerciseType(rawValue: raw), counts == excluded.contains(type) else { continue }
            changes.append(PlanPreferenceChange(kind: .training(type, counts: counts), title: "\(type.rawValue) counts toward training",
                                                current: yesNo(!counts), suggested: yesNo(counts)))
        }
        for (raw, isKey) in (preferences.keyWorkouts ?? [:]).sorted(by: { $0.key < $1.key }) {
            guard let type = ExerciseType(rawValue: raw), isKey != keyTypes.contains(type) else { continue }
            changes.append(PlanPreferenceChange(kind: .keyWorkout(type, isKey: isKey), title: "\(type.rawValue) is a key workout",
                                                current: yesNo(!isKey), suggested: yesNo(isKey)))
        }
        if let start = preferences.weekStartDay, (1...7).contains(start), start != weekStartDay {
            let names = Calendar.current.weekdaySymbols
            changes.append(PlanPreferenceChange(kind: .weekStart(start), title: "Week starts on",
                                                current: names[weekStartDay - 1], suggested: names[start - 1]))
        }
        for (key, counts) in (preferences.liftTraining ?? [:]).sorted(by: { $0.key < $1.key }) {
            let now = StrengthLiftRegistry.lift(forKey: key, in: lifts)?.countsTowardTraining ?? true
            guard now != counts else { continue }
            changes.append(PlanPreferenceChange(kind: .liftTraining(liftKey: key, counts: counts), title: "\(liftName(key)) counts toward training",
                                                current: yesNo(now), suggested: yesNo(counts)))
        }
        return changes
    }

    /// The changes for a context's stored settings and lifts.
    public static func changes(_ preferences: PlanPreferences?, in context: ModelContext,
                               liftName: (String) -> String) -> [PlanPreferenceChange] {
        guard preferences != nil else { return [] }
        let config = try? context.fetch(FetchDescriptor<AppConfiguration>()).first
        let lifts = (try? context.fetch(FetchDescriptor<StrengthLift>())) ?? []
        return changes(preferences, excluded: config?.trainingExcludedTypes ?? TrainingInclusion.defaultExcluded,
                       keyTypes: config?.keyWorkoutTypes ?? [], weekStartDay: config?.weekStartDay ?? AppConfiguration.defaultWeekStartDay,
                       lifts: lifts, liftName: liftName)
    }

    /// Applies the settings changes (not the lift ones) through the
    /// athlete's own settings, for new workouts only (past ones keep
    /// theirs). Call before laying out the plan, so it uses the new week
    /// start.
    public static func applySettings(_ changes: [PlanPreferenceChange], in context: ModelContext) {
        let config = AppConfiguration.current(in: context)
        for change in changes {
            switch change.kind {
            case .training(let type, let counts):
                if counts { config.trainingExcludedTypes.remove(type) } else { config.trainingExcludedTypes.insert(type) }
            case .keyWorkout(let type, let isKey):
                if isKey { config.keyWorkoutTypes.insert(type) } else { config.keyWorkoutTypes.remove(type) }
            case .weekStart(let day):
                config.weekStartDay = day
            case .liftTraining:
                continue
            }
        }
    }

    /// Applies the lift changes, once the plan's lifts exist.
    public static func applyLifts(_ changes: [PlanPreferenceChange], in context: ModelContext) {
        let lifts = (try? context.fetch(FetchDescriptor<StrengthLift>())) ?? []
        for change in changes {
            guard case .liftTraining(let key, let counts) = change.kind,
                  let lift = StrengthLiftRegistry.lift(forKey: key, in: lifts) else { continue }
            lift.countsTowardTraining = counts
        }
    }

    /// The suggested week start, if the changes include one.
    public static func weekStart(in changes: [PlanPreferenceChange]) -> Int? {
        for change in changes { if case .weekStart(let day) = change.kind { return day } }
        return nil
    }

    private static func yesNo(_ value: Bool) -> String { value ? "Yes" : "No" }
}
