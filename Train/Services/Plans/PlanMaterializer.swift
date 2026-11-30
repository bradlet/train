//
//  PlanMaterializer.swift
//  Train
//
//  Turns a preset plus the athlete's answers (start or race date, optional
//  long-run day, their week start) into dated proposed sessions and board
//  cards. Pure. The calendar preview and Apply both use this one output, so
//  what the athlete previews is exactly what gets applied.
//

import Foundation

/// The athlete's answers when applying a preset (kept to three or fewer).
struct PlanParameters: Equatable {
    /// For a start-anchored plan: a day in its first week.
    var startDate: Date
    /// For a race-anchored plan: the race day.
    var raceDate: Date?
    /// Weekday (0=Sunday … 6=Saturday) the long run should fall on, or
    /// `nil` to keep the preset's layout. Ignored for race-anchored plans,
    /// whose layout is set so the race lands on race day.
    var longRunWeekday: Int?
    /// The athlete's week start (1=Sunday … 7=Saturday).
    var firstWeekday: Int
}

/// One cardio session a plan would add.
struct ProposedSession: Equatable, Identifiable {
    /// Stable within one materialization: "w<week>-d<day>-<index>".
    let id: String
    /// 0-based plan week.
    let week: Int
    /// Day within the plan week (0–6), after rotation.
    let dayOffset: Int
    let date: Date
    let type: ExerciseType
    let name: String
    let distanceMiles: Double
    let durationSeconds: Int
    let isKey: Bool
    let notes: String
}

/// One board card a plan would add.
struct ProposedCard: Equatable, Identifiable {
    /// The preset item id.
    let id: String
    /// Lane (0=Sunday … 6=Saturday).
    let weekdayIndex: Int
    let name: String
    let libraryExerciseID: String?
    let groupID: String?
    let muscleGroup: MuscleGroup
    let metric: LiftMetric
    let sets: Int?
    let reps: Int?
}

/// What applying a preset would lay down.
struct PlanLayout: Equatable {
    /// First day of plan week 0.
    let startDate: Date
    let lengthWeeks: Int
    /// Days every preset day is rotated by (0–6).
    let rotation: Int
    let sessions: [ProposedSession]
    let cards: [ProposedCard]
}

enum PlanMaterializer {

    /// How many weeks of a steady cardio plan exist ahead of today.
    static let steadyHorizonWeeks = 8

    /// Lays a preset out on the calendar.
    /// - Parameters:
    ///   - preset: The preset.
    ///   - parameters: The athlete's answers.
    ///   - library: Library entries by id, for card names and metrics.
    ///   - groups: Movement groups by id, for group card names.
    ///   - weeks: Plan weeks to materialise; defaults to the whole plan (or
    ///     the steady horizon).
    static func layout(
        _ preset: PlanPreset,
        parameters: PlanParameters,
        library: [String: LibraryExercise],
        groups: [String: MovementGroup],
        weeks: Range<Int>? = nil
    ) -> PlanLayout {
        let rotation = rotation(for: preset, parameters: parameters)
        let start = startDate(for: preset, parameters: parameters)
        let calendar = PlanCalendar(startDate: start, lengthWeeks: preset.lengthWeeks)
        let range = weeks ?? 0..<(preset.isSteady ? steadyHorizonWeeks : preset.lengthWeeks)
        return PlanLayout(
            startDate: start,
            lengthWeeks: preset.lengthWeeks,
            rotation: rotation,
            sessions: sessions(preset, weeks: range, rotation: rotation, calendar: calendar),
            cards: cards(preset, rotation: rotation, firstWeekday: parameters.firstWeekday, library: library, groups: groups)
        )
    }

    /// The dated sessions of some plan weeks on an existing plan calendar
    /// (used to top up a steady plan).
    static func sessions(_ preset: PlanPreset, weeks: Range<Int>, rotation: Int, calendar: PlanCalendar) -> [ProposedSession] {
        weeks.flatMap { week in
            preset.cardioSessions(forWeek: week).enumerated().compactMap { index, session -> ProposedSession? in
                guard let type = ExerciseType(rawValue: session.type) else { return nil }
                let day = rotated(session.day, by: rotation)
                return ProposedSession(
                    id: "w\(week)-d\(day)-\(index)",
                    week: week,
                    dayOffset: day,
                    date: calendar.expectedDate(week: week, dayOffset: day),
                    type: type,
                    name: session.name ?? type.rawValue,
                    distanceMiles: (session.distance ?? 0) * preset.milesPerUnit,
                    durationSeconds: Int(((session.duration ?? 0) * 60).rounded()),
                    isKey: session.key ?? false,
                    notes: session.notes ?? ""
                )
            }
        }
        .sorted { ($0.date, $0.id) < ($1.date, $1.id) }
    }

    /// The board cards for a preset's strength base week.
    static func cards(
        _ preset: PlanPreset,
        rotation: Int,
        firstWeekday: Int,
        library: [String: LibraryExercise],
        groups: [String: MovementGroup]
    ) -> [ProposedCard] {
        (preset.strength?.base ?? []).map { item in
            let lane = weekdayIndex(dayOffset: rotated(item.day, by: rotation), firstWeekday: firstWeekday)
            let entry = item.lift.flatMap { library[$0] }
            let group = item.group.flatMap { groups[$0] }
            return ProposedCard(
                id: item.id,
                weekdayIndex: lane,
                name: group?.name ?? entry?.name ?? item.lift ?? item.group ?? item.id,
                libraryExerciseID: item.lift,
                groupID: item.group,
                muscleGroup: group?.muscleGroup ?? entry?.muscleGroup ?? .other,
                metric: entry?.primaryMetric ?? .weight,
                sets: item.sets,
                reps: item.reps
            )
        }
    }

    /// The first day of plan week 0: the week containing the start date, or
    /// for a race plan the week `lengthWeeks - 1` before the race's week.
    static func startDate(for preset: PlanPreset, parameters: PlanParameters) -> Date {
        if preset.anchor == .race, let race = parameters.raceDate {
            let raceWeek = race.startOfWeek(firstWeekday: parameters.firstWeekday)
            return PlanCalendar.adding(days: -7 * (preset.lengthWeeks - 1), to: raceWeek)
        }
        return parameters.startDate.startOfWeek(firstWeekday: parameters.firstWeekday).startOfDay
    }

    /// Days to rotate every preset day by: so the race lands on race day,
    /// or the long run on the chosen weekday; otherwise 0.
    static func rotation(for preset: PlanPreset, parameters: PlanParameters) -> Int {
        if preset.anchor == .race, let race = parameters.raceDate {
            guard let raceDay = raceSessionDay(preset) else { return 0 }
            let raceOffset = PlanCalendar.days(from: race.startOfWeek(firstWeekday: parameters.firstWeekday), to: race)
            return mod7(raceOffset - raceDay)
        }
        guard let weekday = parameters.longRunWeekday, let longRunDay = longRunDay(preset) else { return 0 }
        let wanted = mod7(weekday - (parameters.firstWeekday - 1))
        return mod7(wanted - longRunDay)
    }

    /// The preset day of its race session (final week), if any.
    static func raceSessionDay(_ preset: PlanPreset) -> Int? {
        preset.cardioSessions(forWeek: preset.lengthWeeks - 1).last { $0.type == ExerciseType.race.rawValue }?.day
    }

    /// The preset day of its first week's long run, if any.
    static func longRunDay(_ preset: PlanPreset) -> Int? {
        preset.cardioSessions(forWeek: 0).first { $0.type == ExerciseType.longRun.rawValue }?.day
    }

    /// A day offset from the week start → a lane (0=Sunday … 6=Saturday).
    static func weekdayIndex(dayOffset: Int, firstWeekday: Int) -> Int {
        mod7(firstWeekday - 1 + dayOffset)
    }

    private static func rotated(_ day: Int, by rotation: Int) -> Int { mod7(day + rotation) }

    private static func mod7(_ value: Int) -> Int { ((value % 7) + 7) % 7 }
}
