//
//  TodayWidgetSummary.swift
//  TrainCore
//
//  The Today widget's wording, kept pure so every rule is tested: one cardio
//  session shows its distance and duration, several show a count in the
//  family's own noun ("2 runs", "1/2 rides"), mixed families are "sessions",
//  and strength is "lifts". Nothing here judges: recorded is done, whatever
//  the numbers, and falling short has no wording of its own.
//

import Foundation

/// One day of the snapshot, worded for the Today widget.
public struct TodayWidgetSummary: Equatable, Sendable {

    /// The day as a whole.
    public enum State: Equatable, Sendable {
        /// Nothing planned or recorded.
        case rest
        /// Something still to do.
        case inProgress
        /// Everything planned is recorded.
        case allDone
    }

    /// The cardio row.
    public enum CardioLine: Equatable, Sendable {
        /// No cardio today.
        case none
        /// One session: its main figure and a second line.
        ///
        /// `primary` is the distance, else the duration, else the type's
        /// name; `secondary` is the duration when the distance leads, else
        /// the type's name (`nil` when the name already leads). Once
        /// recorded, the figures are the recorded ones.
        case single(type: ExerciseType, primary: String, secondary: String?, isDone: Bool)
        /// Several sessions.
        ///
        /// `types` are the distinct types in order, at most
        /// `maxSymbols`; `text` reads "2 runs", "1/2 runs" or "3 sessions".
        case multiple(types: [ExerciseType], text: String, done: Int, total: Int)

        /// Whether every session in the row is recorded.
        public var isDone: Bool {
            switch self {
            case .none: false
            case .single(_, _, _, let isDone): isDone
            case .multiple(_, _, let done, let total): done == total
            }
        }

        /// Whether the row has started but isn't finished (only a count can be).
        public var isPartway: Bool {
            if case .multiple(_, _, let done, let total) = self { return done > 0 && done < total }
            return false
        }
    }

    /// The strength row.
    public enum StrengthLine: Equatable, Sendable {
        /// No lifts today.
        case none
        /// Today's lifts: "5 lifts", or "2/5 lifts" partway.
        case lifts(text: String, done: Int, total: Int)

        /// Whether every lift is done.
        public var isDone: Bool {
            if case .lifts(_, let done, let total) = self { return done == total }
            return false
        }

        /// Whether some, but not all, lifts are done.
        public var isPartway: Bool {
            if case .lifts(_, let done, let total) = self { return done > 0 && done < total }
            return false
        }
    }

    /// The most type icons a multi-session row shows.
    public static let maxSymbols = 3

    /// The day as a whole.
    public let state: State
    /// The cardio row.
    public let cardio: CardioLine
    /// The strength row.
    public let strength: StrengthLine
    /// The whole widget read aloud.
    public let accessibilityLabel: String
    /// One line recapping a finished day for the done face ("5.2 mi · 3
    /// lifts"); `nil` unless the state is `.allDone`.
    public let recap: String?

    /// Words a snapshot day.
    /// - Parameters:
    ///   - day: The day.
    ///   - metric: Whether distances show in kilometres.
    public init(day: TodayWidgetSnapshot.Day, metric: Bool) {
        let cardio = Self.cardioLine(day.cardio, metric: metric)
        let strength = Self.strengthLine(planned: day.liftsPlanned, done: day.liftsDone)
        self.cardio = cardio
        self.strength = strength

        if cardio == .none && strength == .none {
            state = .rest
        } else if (cardio == .none || cardio.isDone) && (strength == .none || strength.isDone) {
            state = .allDone
        } else {
            state = .inProgress
        }
        accessibilityLabel = Self.spoken(day: day, cardio: cardio, strength: strength, state: state, metric: metric)
        recap = state == .allDone ? Self.recap(day: day, cardio: cardio, strength: strength, metric: metric) : nil
    }

    // MARK: - Recap

    /// A finished day in one line: the cardio, then the lifts.
    ///
    /// One session leads with its recorded distance ("5.2 mi"), else its
    /// duration and noun ("45 min swim"), else its type; several read
    /// "2 runs"; lifts read "3 lifts".
    static func recap(day: TodayWidgetSnapshot.Day, cardio: CardioLine, strength: StrengthLine, metric: Bool) -> String {
        var parts: [String] = []
        switch cardio {
        case .none:
            break
        case .single(let type, _, _, _):
            let session = day.cardio[0]
            if let miles = session.doneMiles, miles > 0 {
                parts.append(miles.formattedDistance(metric: metric))
            } else if let seconds = session.doneSeconds, seconds > 0 {
                parts.append("\(shortDuration(seconds)) \(familyNoun(type.family))")
            } else {
                parts.append(type.rawValue)
            }
        case .multiple(_, let text, _, _):
            parts.append(text)
        }
        if case .lifts(let text, _, _) = strength {
            parts.append(text)
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - Cardio

    /// The cardio row for a day's sessions.
    static func cardioLine(_ sessions: [TodayWidgetSnapshot.Cardio], metric: Bool) -> CardioLine {
        guard let first = sessions.first else { return .none }
        if sessions.count == 1 {
            let miles = first.isDone ? (first.doneMiles ?? 0) : first.plannedMiles
            let seconds = first.isDone ? (first.doneSeconds ?? 0) : first.plannedSeconds
            let distance = miles > 0 ? miles.formattedDistance(metric: metric) : nil
            let duration = seconds > 0 ? shortDuration(seconds) : nil
            let name = first.type.rawValue
            switch (distance, duration) {
            case let (distance?, duration):
                return .single(type: first.type, primary: distance, secondary: duration ?? name, isDone: first.isDone)
            case let (nil, duration?):
                return .single(type: first.type, primary: duration, secondary: name, isDone: first.isDone)
            case (nil, nil):
                return .single(type: first.type, primary: name, secondary: nil, isDone: first.isDone)
            }
        }
        let done = sessions.filter(\.isDone).count
        let noun = noun(for: sessions.map(\.type), count: sessions.count)
        return .multiple(
            types: Array(distinct(sessions.map(\.type)).prefix(maxSymbols)),
            text: countText(done: done, total: sessions.count, noun: noun),
            done: done,
            total: sessions.count
        )
    }

    /// The word for several sessions: the family's own noun when they share
    /// one, else "sessions".
    /// - Parameters:
    ///   - types: The sessions' types.
    ///   - count: How many there are, for the plural.
    /// - Returns: e.g. "runs", "ride", "sessions".
    public static func noun(for types: [ExerciseType], count: Int) -> String {
        let families = Set(types.map(\.family))
        let singular = families.count == 1 ? familyNoun(families.first!) : "session"
        return count == 1 ? singular : singular + "s"
    }

    /// One family's singular noun.
    static func familyNoun(_ family: ExerciseFamily) -> String {
        switch family {
        case .running: "run"
        case .bike: "ride"
        case .swim: "swim"
        case .walk: "walk"
        case .hike: "hike"
        case .elliptical, .other: "session"
        }
    }

    // MARK: - Strength

    /// The strength row for a day's lane.
    static func strengthLine(planned: Int, done: Int) -> StrengthLine {
        guard planned > 0 else { return .none }
        let done = min(max(done, 0), planned)
        let noun = planned == 1 ? "lift" : "lifts"
        return .lifts(text: countText(done: done, total: planned, noun: noun), done: done, total: planned)
    }

    // MARK: - Shared wording

    /// "2 runs" before starting and once finished, "1/2 runs" partway.
    static func countText(done: Int, total: Int, noun: String) -> String {
        done > 0 && done < total ? "\(done)/\(total) \(noun)" : "\(total) \(noun)"
    }

    /// A glanceable duration: "45 min", "1h", "1h 30m".
    /// - Parameter seconds: A positive number of seconds.
    public static func shortDuration(_ seconds: Int) -> String {
        let minutes = Int((Double(seconds) / 60).rounded())
        if minutes < 60 { return "\(max(minutes, 1)) min" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }

    /// A duration read aloud: "45 minutes", "1 hour 30 minutes".
    static func spokenDuration(_ seconds: Int) -> String {
        let minutes = max(Int((Double(seconds) / 60).rounded()), 1)
        let hours = minutes / 60
        let rest = minutes % 60
        var parts: [String] = []
        if hours > 0 { parts.append(hours == 1 ? "1 hour" : "\(hours) hours") }
        if rest > 0 { parts.append(rest == 1 ? "1 minute" : "\(rest) minutes") }
        return parts.joined(separator: " ")
    }

    /// A distance read aloud: "5.0 miles", "8.05 kilometres".
    static func spokenDistance(_ miles: Double, metric: Bool) -> String {
        let number = miles.toDisplayDistance(metric: metric).formattedDistanceNumber
        return "\(number) \(metric ? "kilometres" : "miles")"
    }

    /// The types in first-seen order, each once.
    static func distinct(_ types: [ExerciseType]) -> [ExerciseType] {
        var seen = Set<ExerciseType>()
        return types.filter { seen.insert($0).inserted }
    }

    /// The whole widget as one sentence for VoiceOver.
    static func spoken(day: TodayWidgetSnapshot.Day, cardio: CardioLine, strength: StrengthLine, state: State, metric: Bool) -> String {
        if state == .rest { return "Today: rest day." }
        var parts: [String] = []
        switch cardio {
        case .none:
            break
        case .single(let type, _, _, let isDone):
            let session = day.cardio[0]
            let miles = isDone ? (session.doneMiles ?? 0) : session.plannedMiles
            let seconds = isDone ? (session.doneSeconds ?? 0) : session.plannedSeconds
            var words = [type.rawValue]
            if miles > 0 { words.append(spokenDistance(miles, metric: metric)) }
            if seconds > 0 { words.append(spokenDuration(seconds)) }
            if isDone { words.append("done") }
            parts.append(words.joined(separator: ", "))
        case .multiple(_, _, let done, let total):
            let noun = noun(for: day.cardio.map(\.type), count: total)
            parts.append(spokenCount(done: done, total: total, noun: noun))
        }
        if case .lifts(_, let done, let total) = strength {
            parts.append(spokenCount(done: done, total: total, noun: total == 1 ? "lift" : "lifts"))
        }
        return "Today: " + parts.joined(separator: ". ") + "."
    }

    /// "2 runs", "1 of 2 runs done", "2 runs, all done".
    static func spokenCount(done: Int, total: Int, noun: String) -> String {
        if done == 0 { return "\(total) \(noun)" }
        if done == total { return total == 1 ? "1 \(noun), done" : "\(total) \(noun), all done" }
        return "\(done) of \(total) \(noun) done"
    }
}
