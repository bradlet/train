//
//  PlanMaterializer.swift
//  TrainCore
//
//  Turns a preset plus the athlete's answers (start or race date, optional
//  long-run day, their week start) into dated proposed sessions and board
//  cards. Pure. The calendar preview and Apply both use this one output, so
//  what the athlete previews is exactly what gets applied.
//
//  A fixed plan never lays a session before today. When a race is closer
//  than the plan is long, its first week falls in the past, so the athlete
//  joins mid-plan: the weeks stay numbered from the race (`firstWeek`), and
//  only today onwards is laid down. A start-anchored plan can also start
//  at a chosen week (`PlanParameters.startWeek`, #40): that week falls on
//  the start date, and the weeks before are skipped the same way.
//

import Foundation

/// The athlete's answers when applying a preset (kept to three or fewer).
public struct PlanParameters: Equatable {
    /// For a start-anchored plan: a day in its first week.
    public var startDate: Date
    /// For a race-anchored plan: the race day.
    public var raceDate: Date?
    /// Weekday (0=Sunday … 6=Saturday) the long run should fall on, or
    /// `nil` to keep the preset's layout. Ignored for race-anchored plans,
    /// whose layout is set so the race lands on race day.
    public var longRunWeekday: Int?
    /// The athlete's week start (1=Sunday … 7=Saturday).
    public var firstWeekday: Int
    /// Today, when nothing may be laid before it (preview and Apply), so a
    /// too-soon race joins mid-plan. `nil` lays out every week, as a backup
    /// restore or a test pinned to fixed dates does.
    public var now: Date?
    /// For a fixed start-anchored plan: the 0-based week the athlete starts
    /// at, which falls on `startDate`'s week (#40). Ignored for race and
    /// steady plans.
    public var startWeek: Int

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        startDate: Date,
        raceDate: Date? = nil,
        longRunWeekday: Int? = nil,
        firstWeekday: Int,
        now: Date? = nil,
        startWeek: Int = 0
    ) {
        self.startWeek = startWeek
        self.startDate = startDate
        self.raceDate = raceDate
        self.longRunWeekday = longRunWeekday
        self.firstWeekday = firstWeekday
        self.now = now
    }
}

/// One cardio session a plan would add.
public struct ProposedSession: Equatable, Identifiable {
    /// Stable within one materialization: "w<week>-d<day>-<index>".
    public let id: String
    /// 0-based plan week.
    public let week: Int
    /// Day within the plan week (0–6), after rotation.
    public let dayOffset: Int
    public let date: Date
    public let type: ExerciseType
    public let name: String
    public let distanceMiles: Double
    public let durationSeconds: Int
    public let isKey: Bool
    public let notes: String
    /// Whether the preset marks it optional (#44).
    public let isOptional: Bool

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        id: String,
        week: Int,
        dayOffset: Int,
        date: Date,
        type: ExerciseType,
        name: String,
        distanceMiles: Double,
        durationSeconds: Int,
        isKey: Bool,
        notes: String,
        isOptional: Bool = false
    ) {
        self.isOptional = isOptional
        self.id = id
        self.week = week
        self.dayOffset = dayOffset
        self.date = date
        self.type = type
        self.name = name
        self.distanceMiles = distanceMiles
        self.durationSeconds = durationSeconds
        self.isKey = isKey
        self.notes = notes
    }
}

/// One board card a plan would add.
public struct ProposedCard: Equatable, Identifiable {
    /// The preset item id.
    public let id: String
    /// Lane (0=Sunday … 6=Saturday).
    public let weekdayIndex: Int
    public let name: String
    public let libraryExerciseID: String?
    public let groupID: String?
    public let muscleGroup: MuscleGroup
    public let metric: LiftMetric
    public let sets: Int?
    public let reps: Int?
    /// A custom plan's own week-0 target (a backup keeps the athlete's).
    public let target: Double?
    /// Card notes.
    public let notes: String
    /// Whether the preset marks it optional (#44).
    public let isOptional: Bool
    /// Its superset key, if any (#41).
    public let superset: String?

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        id: String,
        weekdayIndex: Int,
        name: String,
        libraryExerciseID: String?,
        groupID: String?,
        muscleGroup: MuscleGroup,
        metric: LiftMetric,
        sets: Int?,
        reps: Int?,
        target: Double? = nil,
        notes: String = "",
        isOptional: Bool = false,
        superset: String? = nil
    ) {
        self.isOptional = isOptional
        self.superset = superset
        self.target = target
        self.notes = notes
        self.id = id
        self.weekdayIndex = weekdayIndex
        self.name = name
        self.libraryExerciseID = libraryExerciseID
        self.groupID = groupID
        self.muscleGroup = muscleGroup
        self.metric = metric
        self.sets = sets
        self.reps = reps
    }
}

/// What applying a preset would lay down.
public struct PlanLayout: Equatable {
    /// First day of plan week 0.
    public let startDate: Date
    public let lengthWeeks: Int
    /// Days every preset day is rotated by (0–6).
    public let rotation: Int
    public let sessions: [ProposedSession]
    public let cards: [ProposedCard]
    /// The plan week the athlete joins at (0-based): 0 unless the plan's
    /// first week has already passed, as when a race is too soon.
    public let firstWeek: Int
    /// The first day anything is laid on (today when applying), or `nil`
    /// when every week is laid out.
    public let earliestDate: Date?

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        startDate: Date,
        lengthWeeks: Int,
        rotation: Int,
        sessions: [ProposedSession],
        cards: [ProposedCard],
        firstWeek: Int = 0,
        earliestDate: Date? = nil
    ) {
        self.startDate = startDate
        self.lengthWeeks = lengthWeeks
        self.rotation = rotation
        self.sessions = sessions
        self.cards = cards
        self.firstWeek = firstWeek
        self.earliestDate = earliestDate
    }

    /// The first day of the part of the plan the athlete takes on: the
    /// joined week's start, or today when that's later.
    /// Whether the plan starts after `now`'s day: its first week (the one
    /// the athlete joins at) begins later. Until then it is in its implied
    /// "pre" phase (`PlanPhaseBoard`).
    public func startsAfter(_ now: Date) -> Bool {
        firstWeekStart > now.startOfDay
    }

    /// The first day of the week the athlete joins the plan at.
    public var firstWeekStart: Date {
        PlanCalendar.adding(days: 7 * firstWeek, to: startDate.startOfDay)
    }

    public var joinDate: Date {
        let joinedWeekStart = PlanCalendar.adding(days: 7 * firstWeek, to: startDate)
        guard let earliestDate else { return joinedWeekStart }
        return max(joinedWeekStart, earliestDate.startOfDay)
    }
}

public enum PlanMaterializer {

    /// How many weeks of a steady cardio plan exist ahead of today.
    public static let steadyHorizonWeeks = 8

    /// Lays a preset out on the calendar.
    /// - Parameters:
    ///   - preset: The preset.
    ///   - parameters: The athlete's answers.
    ///   - library: Library entries by id, for card names and metrics.
    ///   - groups: Movement groups by id, for group card names.
    ///   - weeks: Plan weeks to materialise; defaults to the whole plan (or
    ///     the steady horizon) from the week the athlete joins at.
    public static func layout(
        _ preset: PlanPreset,
        parameters: PlanParameters,
        library: [String: LibraryExercise],
        groups: [String: MovementGroup],
        weeks: Range<Int>? = nil
    ) -> PlanLayout {
        let rotation = rotation(for: preset, parameters: parameters)
        let start = startDate(for: preset, parameters: parameters)
        let chosen = startWeek(for: preset, parameters: parameters)
        let calendar = PlanCalendar(startDate: start, lengthWeeks: preset.lengthWeeks, firstWeek: chosen)
        let first = firstWeek(preset, calendar: calendar, now: parameters.now)
        let range = weeks ?? first..<(preset.isSteady ? steadyHorizonWeeks : preset.lengthWeeks)
        let today = parameters.now?.startOfDay
        let laid = sessions(preset, weeks: range, rotation: rotation, calendar: calendar)
            .filter { session in today.map { session.date >= $0 } ?? true }
        return PlanLayout(
            startDate: start,
            lengthWeeks: preset.lengthWeeks,
            rotation: rotation,
            sessions: laid,
            cards: cards(preset, rotation: rotation, firstWeekday: parameters.firstWeekday, library: library, groups: groups),
            firstWeek: first,
            earliestDate: today
        )
    }

    /// The week a start-anchored fixed plan starts at (#40), clamped to
    /// the plan's weeks; 0 for race and steady plans.
    public static func startWeek(for preset: PlanPreset, parameters: PlanParameters) -> Int {
        guard preset.anchor != .race, !preset.isSteady, preset.lengthWeeks > 0 else { return 0 }
        return min(max(0, parameters.startWeek), preset.lengthWeeks - 1)
    }

    /// The plan week the athlete joins at: the week containing `now` when
    /// the plan's first week has already begun, else the calendar's first
    /// week (a chosen start week, or 0). A steady plan always starts at 0;
    /// a plan already over joins past its last week.
    /// - Parameters:
    ///   - preset: The preset.
    ///   - calendar: The plan's calendar.
    ///   - now: Today, or `nil` to lay out every week.
    public static func firstWeek(_ preset: PlanPreset, calendar: PlanCalendar, now: Date?) -> Int {
        guard !preset.isSteady else { return 0 }
        guard let now else { return calendar.firstWeek }
        switch calendar.position(of: now) {
        case .before, .gap: return calendar.firstWeek
        case .week(let week): return week
        case .after: return preset.lengthWeeks
        }
    }

    /// The dated sessions of some plan weeks on an existing plan calendar
    /// (used to top up a steady plan).
    public static func sessions(_ preset: PlanPreset, weeks: Range<Int>, rotation: Int, calendar: PlanCalendar) -> [ProposedSession] {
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
                    notes: session.notes ?? "",
                    isOptional: session.optional ?? false
                )
            }
        }
        .sorted { ($0.date, $0.id) < ($1.date, $1.id) }
    }

    /// The board cards for a preset's strength base week.
    public static func cards(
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
            let ownMuscle = item.muscleGroup.flatMap(MuscleGroup.init(rawValue:))
            return ProposedCard(
                id: item.id,
                weekdayIndex: lane,
                name: group?.name ?? item.name ?? entry?.name ?? item.lift ?? item.group ?? item.id,
                libraryExerciseID: item.lift,
                groupID: item.group,
                muscleGroup: group?.muscleGroup ?? ownMuscle ?? entry?.muscleGroup ?? .other,
                metric: item.metric ?? entry?.primaryMetric ?? .weight,
                sets: item.sets,
                reps: item.reps,
                target: item.target,
                notes: item.notes ?? "",
                isOptional: item.optional ?? false,
                superset: item.superset
            )
        }
    }

    /// The first day of plan week 0: the week containing the start date
    /// (moved back by a chosen start week, so that week falls on it), or
    /// for a race plan the week `lengthWeeks - 1` before the race's week.
    public static func startDate(for preset: PlanPreset, parameters: PlanParameters) -> Date {
        if preset.anchor == .race, let race = parameters.raceDate {
            let raceWeek = race.startOfWeek(firstWeekday: parameters.firstWeekday)
            return PlanCalendar.adding(days: -7 * (preset.lengthWeeks - 1), to: raceWeek)
        }
        let week = parameters.startDate.startOfWeek(firstWeekday: parameters.firstWeekday).startOfDay
        return PlanCalendar.adding(days: -7 * startWeek(for: preset, parameters: parameters), to: week)
    }

    /// Days to rotate every preset day by: so the race lands on race day,
    /// or the long run on the chosen weekday; otherwise 0.
    public static func rotation(for preset: PlanPreset, parameters: PlanParameters) -> Int {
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
    public static func raceSessionDay(_ preset: PlanPreset) -> Int? {
        preset.cardioSessions(forWeek: preset.lengthWeeks - 1).last { $0.type == ExerciseType.race.rawValue }?.day
    }

    /// The preset day of its first week's long run, if any.
    public static func longRunDay(_ preset: PlanPreset) -> Int? {
        preset.cardioSessions(forWeek: 0).first { $0.type == ExerciseType.longRun.rawValue }?.day
    }

    /// A day offset from the week start → a lane (0=Sunday … 6=Saturday).
    public static func weekdayIndex(dayOffset: Int, firstWeekday: Int) -> Int {
        mod7(firstWeekday - 1 + dayOffset)
    }

    private static func rotated(_ day: Int, by rotation: Int) -> Int { mod7(day + rotation) }

    private static func mod7(_ value: Int) -> Int { ((value % 7) + 7) % 7 }
}
