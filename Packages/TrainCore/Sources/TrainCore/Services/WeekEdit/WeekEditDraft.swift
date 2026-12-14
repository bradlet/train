//
//  WeekEditDraft.swift
//  TrainCore
//
//  This Week Only: while the lever is on, every change is staged
//  here instead of being written. A draft holds one change per card and one
//  per session, merged as the athlete keeps editing (a move after a skip
//  replaces it; a later edit of the same session merges into it). Nothing is
//  written until `WeekEditCommitter.commit`. Codable, so the app can keep an
//  open draft across a restart.
//

import Foundation

/// A plan card's sets, reps and target for this week only.
public struct CardPrescription: Codable, Hashable, Sendable {
    public var sets: Int?
    public var reps: Int?
    /// Target in the lift's internal unit, or `nil` for none.
    public var target: Double?

    /// A prescription.
    public init(sets: Int?, reps: Int?, target: Double?) {
        self.sets = sets
        self.reps = reps
        self.target = target
    }
}

/// The staged change to one strength card.
public struct CardChange: Codable, Hashable, Sendable {
    public var cardID: UUID
    /// The day it moves to this week, or `nil` to stay.
    public var toDay: Int?
    /// Whether it's skipped this week (a skip clears any move).
    public var skip: Bool
    /// This week's sets, reps and target (plan cards only), or `nil` to keep.
    public var prescription: CardPrescription?

    /// A change.
    public init(cardID: UUID, toDay: Int? = nil, skip: Bool = false, prescription: CardPrescription? = nil) {
        self.cardID = cardID
        self.toDay = toDay
        self.skip = skip
        self.prescription = prescription
    }

    /// Whether it changes nothing.
    public var isEmpty: Bool { toDay == nil && !skip && prescription == nil }
}

/// The staged change to one cardio session: new values where set.
public struct SessionChange: Codable, Hashable, Sendable {
    public var exerciseID: UUID
    /// The day it moves to, or `nil` to stay.
    public var date: Date?
    /// Whether it's skipped (removed) this week.
    public var skip: Bool
    public var name: String?
    public var typeRaw: String?
    public var distanceMiles: Double?
    public var durationSeconds: Int?

    /// A change.
    public init(exerciseID: UUID, date: Date? = nil, skip: Bool = false, name: String? = nil,
                type: ExerciseType? = nil, distanceMiles: Double? = nil, durationSeconds: Int? = nil) {
        self.exerciseID = exerciseID
        self.date = date
        self.skip = skip
        self.name = name
        self.typeRaw = type?.rawValue
        self.distanceMiles = distanceMiles
        self.durationSeconds = durationSeconds
    }

    /// The new type, when it changes.
    public var type: ExerciseType? { typeRaw.flatMap(ExerciseType.init(rawValue:)) }

    /// Whether it edits values (not just the day).
    public var editsValues: Bool { name != nil || typeRaw != nil || distanceMiles != nil || durationSeconds != nil }

    /// Whether it changes nothing.
    public var isEmpty: Bool { date == nil && !skip && !editsValues }
}

/// A lift or movement group added for this week only.
public struct CardAddition: Codable, Hashable, Sendable {
    /// The card's id once added (stable, so Undo finds it).
    public var id: UUID
    public var name: String
    public var libraryExerciseID: String?
    public var groupID: String?
    public var muscleGroupRaw: String
    /// The lift's metric (a library entry's primary metric), `nil` for a group.
    public var metricRaw: String?
    /// The day it's added to (Sunday=0 ... Saturday=6).
    public var day: Int
    public var sets: Int?
    public var reps: Int?

    /// An addition.
    public init(id: UUID = UUID(), name: String, libraryExerciseID: String? = nil, groupID: String? = nil,
                muscleGroup: MuscleGroup, metric: LiftMetric? = nil, day: Int, sets: Int? = nil, reps: Int? = nil) {
        self.id = id
        self.name = name
        self.libraryExerciseID = libraryExerciseID
        self.groupID = groupID
        self.muscleGroupRaw = muscleGroup.rawValue
        self.metricRaw = metric?.rawValue
        self.day = day
        self.sets = sets
        self.reps = reps
    }

    /// "3×8", or `nil` without sets × reps.
    public var planSummary: String? {
        guard let sets, let reps else { return nil }
        return "\(sets)×\(reps)"
    }
}

/// A cardio session added for this week only.
public struct SessionAddition: Codable, Hashable, Sendable {
    /// The session's id once added (stable, so Undo finds it).
    public var id: UUID
    public var name: String
    public var typeRaw: String
    public var distanceMiles: Double
    public var durationSeconds: Int
    /// Midnight on its day.
    public var date: Date
    public var isKeyWorkout: Bool
    public var countsTowardTraining: Bool

    /// An addition.
    public init(id: UUID = UUID(), name: String, type: ExerciseType, distanceMiles: Double, durationSeconds: Int,
                date: Date, isKeyWorkout: Bool = false, countsTowardTraining: Bool = true) {
        self.id = id
        self.name = name
        self.typeRaw = type.rawValue
        self.distanceMiles = distanceMiles
        self.durationSeconds = durationSeconds
        self.date = date.startOfDay
        self.isKeyWorkout = isKeyWorkout
        self.countsTowardTraining = countsTowardTraining
    }

    /// Its type.
    public var type: ExerciseType { ExerciseType(rawValue: typeRaw) ?? .run }
}

/// Every staged change for one week.
public struct WeekEditDraft: Codable, Equatable, Sendable {
    /// Midnight on the week's first day.
    public var weekStart: Date
    /// Staged card changes, in the order first touched.
    public private(set) var cards: [CardChange] = []
    /// Staged session changes, in the order first touched.
    public private(set) var sessions: [SessionChange] = []
    /// Lifts and groups added for this week only.
    public private(set) var addedCards: [CardAddition] = []
    /// Cardio sessions added for this week only.
    public private(set) var addedSessions: [SessionAddition] = []

    /// An empty draft for the week starting `weekStart`.
    public init(weekStart: Date) {
        self.weekStart = weekStart
    }

    /// An empty draft for the week containing `now`.
    public init(now: Date, firstWeekday: Int) {
        self.weekStart = now.startOfWeek(firstWeekday: firstWeekday)
    }

    /// How many things the draft changes.
    public var count: Int { cards.count + sessions.count + addedCards.count + addedSessions.count }

    // MARK: Decoding

    private enum CodingKeys: String, CodingKey {
        case weekStart, cards, sessions, addedCards, addedSessions
    }

    /// Decodes a draft; a draft saved before additions existed has none.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        weekStart = try container.decode(Date.self, forKey: .weekStart)
        cards = try container.decodeIfPresent([CardChange].self, forKey: .cards) ?? []
        sessions = try container.decodeIfPresent([SessionChange].self, forKey: .sessions) ?? []
        addedCards = try container.decodeIfPresent([CardAddition].self, forKey: .addedCards) ?? []
        addedSessions = try container.decodeIfPresent([SessionAddition].self, forKey: .addedSessions) ?? []
    }

    // MARK: Additions

    /// Stages a lift or group added for this week only.
    public mutating func addCard(_ addition: CardAddition) { addedCards.append(addition) }

    /// Stages a cardio session added for this week only.
    public mutating func addSession(_ addition: SessionAddition) { addedSessions.append(addition) }

    /// Drops a staged addition (card or session) by id.
    public mutating func removeAddition(_ id: UUID) {
        addedCards.removeAll { $0.id == id }
        addedSessions.removeAll { $0.id == id }
    }

    /// The lifts added to a day, in the order added.
    public func addedCards(onDay day: Int) -> [CardAddition] { addedCards.filter { $0.day == day } }

    /// The sessions added on a date's day, in the order added.
    public func addedSessions(on date: Date) -> [SessionAddition] {
        addedSessions.filter { Calendar.current.isDate($0.date, inSameDayAs: date) }
    }

    /// Whether nothing is staged.
    public var isEmpty: Bool { count == 0 }

    /// Whether the week it was started for is over.
    public func isStale(now: Date, firstWeekday: Int) -> Bool {
        now.startOfWeek(firstWeekday: firstWeekday) != weekStart
    }

    /// The staged change to a card, if any.
    public func change(forCard id: UUID) -> CardChange? { cards.first { $0.cardID == id } }

    /// The staged change to a session, if any.
    public func change(forSession id: UUID) -> SessionChange? { sessions.first { $0.exerciseID == id } }

    // MARK: Staging cards

    /// Stages a move of a card to `day` this week. Moving it back to its
    /// usual day drops the move; a move replaces a staged skip.
    public mutating func moveCard(_ id: UUID, toDay day: Int, usualDay: Int) {
        updateCard(id) { change in
            change.skip = false
            change.toDay = day == usualDay ? nil : day
        }
    }

    /// Stages (or, with `false`, un-stages) skipping a card this week.
    public mutating func skipCard(_ id: UUID, _ skip: Bool = true) {
        updateCard(id) { change in
            change.skip = skip
            if skip { change.toDay = nil }
        }
    }

    /// Stages a plan card's sets, reps and target for this week.
    public mutating func prescribeCard(_ id: UUID, _ prescription: CardPrescription) {
        updateCard(id) { $0.prescription = prescription }
    }

    // MARK: Staging sessions

    /// Stages a move of a session to `date`'s day. Moving it back to its
    /// own day drops the move; a move replaces a staged skip.
    public mutating func moveSession(_ id: UUID, to date: Date, currentDate: Date) {
        updateSession(id) { change in
            change.skip = false
            change.date = Calendar.current.isDate(date, inSameDayAs: currentDate) ? nil : date.startOfDay
        }
    }

    /// Stages (or, with `false`, un-stages) skipping a session this week.
    public mutating func skipSession(_ id: UUID, _ skip: Bool = true) {
        updateSession(id) { change in
            change.skip = skip
            if skip { change.date = nil }
        }
    }

    /// Stages an edit of a session's values (and day). `edit` is the whole
    /// edit as entered, already reduced to what differs from the session.
    public mutating func editSession(_ edit: SessionChange) {
        updateSession(edit.exerciseID) { change in
            change.skip = false
            change.date = edit.date
            change.name = edit.name
            change.typeRaw = edit.typeRaw
            change.distanceMiles = edit.distanceMiles
            change.durationSeconds = edit.durationSeconds
        }
    }

    // MARK: Removing

    /// Drops everything staged for a card.
    public mutating func discardCard(_ id: UUID) { cards.removeAll { $0.cardID == id } }

    /// Drops everything staged for a session.
    public mutating func discardSession(_ id: UUID) { sessions.removeAll { $0.exerciseID == id } }

    // MARK: Private

    private mutating func updateCard(_ id: UUID, _ update: (inout CardChange) -> Void) {
        var change = self.change(forCard: id) ?? CardChange(cardID: id)
        update(&change)
        if let index = cards.firstIndex(where: { $0.cardID == id }) {
            if change.isEmpty { cards.remove(at: index) } else { cards[index] = change }
        } else if !change.isEmpty {
            cards.append(change)
        }
    }

    private mutating func updateSession(_ id: UUID, _ update: (inout SessionChange) -> Void) {
        var change = self.change(forSession: id) ?? SessionChange(exerciseID: id)
        update(&change)
        if let index = sessions.firstIndex(where: { $0.exerciseID == id }) {
            if change.isEmpty { sessions.remove(at: index) } else { sessions[index] = change }
        } else if !change.isEmpty {
            sessions.append(change)
        }
    }
}

// MARK: - Pending badge

extension CardChange {
    /// The card's short "pending" badge: "→ Thu", "Skip", "2×5", or
    /// "→ Thu · 2×5" for both.
    public var badge: String {
        if skip { return "Skip" }
        var parts: [String] = []
        if let toDay { parts.append("→ \(Calendar.current.shortWeekdaySymbols[toDay])") }
        if let prescription {
            if let sets = prescription.sets, let reps = prescription.reps {
                parts.append("\(sets)×\(reps)")
            } else {
                parts.append("Edited")
            }
        }
        return parts.joined(separator: " · ")
    }
}

extension SessionChange {
    /// The session's short "pending" badge: "→ Thu", "Skip", "Edited", or both.
    public var badge: String {
        if skip { return "Skip" }
        var parts: [String] = []
        if let date { parts.append("→ \(Calendar.current.shortWeekdaySymbols[date.weekdayIndex])") }
        if editsValues { parts.append("Edited") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Card menu

/// One item of a card's long-press menu while This Week Only is on.
public enum WeekEditMenuItem: String, CaseIterable, Sendable {
    /// Edit this week's values (a plan card's prescription, a session's targets).
    case editThisWeek
    /// Skip it this week.
    case skip
    /// Take back a staged skip.
    case unskip
    /// Drop everything staged for it.
    case undoPending
    /// Recorded, or on a day that's gone: nothing to change.
    case alreadyDone

    /// The item's title.
    public var title: String {
        switch self {
        case .editThisWeek: return "Edit This Week…"
        case .skip: return "Skip This Week"
        case .unskip: return "Don\u{2019}t Skip"
        case .undoPending: return "Undo Pending Change"
        case .alreadyDone: return "Already done"
        }
    }

    /// The item's SF Symbol.
    public var symbolName: String {
        switch self {
        case .editThisWeek: return "slider.horizontal.3"
        case .skip: return "forward.end.circle"
        case .unskip: return "arrow.uturn.backward.circle"
        case .undoPending: return "arrow.uturn.backward"
        case .alreadyDone: return "checkmark.circle"
        }
    }
}

/// The This Week Only card menu: short, and only what the mode does.
public enum WeekEditMenu {
    /// The items for a card or session.
    /// - Parameters:
    ///   - canEdit: Whether "Edit This Week…" applies (a plan card in a
    ///     running week, or any cardio session).
    ///   - isSkipStaged: Whether a skip is staged.
    ///   - hasStagedChange: Whether anything is staged for it.
    ///   - isLocked: Recorded, or on a day before today.
    public static func items(canEdit: Bool, isSkipStaged: Bool, hasStagedChange: Bool, isLocked: Bool) -> [WeekEditMenuItem] {
        if isLocked { return [.alreadyDone] }
        var items: [WeekEditMenuItem] = []
        if canEdit && !isSkipStaged { items.append(.editThisWeek) }
        items.append(isSkipStaged ? .unskip : .skip)
        if hasStagedChange && !isSkipStaged { items.append(.undoPending) }
        return items
    }

    /// Whether a card or session can't change this week: it's recorded, its
    /// day has gone, or it isn't in the week at all.
    /// - Parameters:
    ///   - day: The day it sits on.
    ///   - isRecorded: Whether it's been recorded.
    ///   - now: The current moment.
    ///   - weekStart: Midnight on the week's first day.
    public static func isLocked(day: Date, isRecorded: Bool, now: Date, weekStart: Date) -> Bool {
        if isRecorded { return true }
        let end = Calendar.current.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        return day.startOfDay < now.startOfDay || day >= end || day < weekStart
    }

    /// Whether a day can take a moved card or session: today or later, this week.
    public static func acceptsMove(to day: Date, now: Date, weekStart: Date) -> Bool {
        !isLocked(day: day, isRecorded: false, now: now, weekStart: weekStart)
    }
}
