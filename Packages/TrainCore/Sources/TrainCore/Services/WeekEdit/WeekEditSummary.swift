//
//  WeekEditSummary.swift
//  TrainCore
//
//  The review of a This Week Only draft: one section per day in date
//  order, a line per change, and the day the week goes back to normal. It
//  describes exactly what `WeekEditCommitter.commit` does; the tests check
//  the two together.
//

import Foundation

/// A draft laid out for the athlete to confirm.
public struct WeekEditReview: Equatable, Sendable {
    /// The changes, a section per day.
    public var sections: [ChangeSection]
    /// The first day of next week, when everything is back to normal.
    public var backToNormal: Date
    /// "These changes apply Dec 14–20 only. From Monday, Dec 21 your week
    /// goes back to normal."
    public var footer: String
}

/// Builds the review of a draft.
public enum WeekEditSummary {

    /// The review.
    /// - Parameters:
    ///   - draft: The staged changes.
    ///   - cards: Every strength card.
    ///   - sessions: Cardio sessions (at least the ones the draft touches).
    ///   - boardWeek: This week's placements before the draft.
    ///   - planWeek: The running strength plan's week, for plan cards' current sets × reps.
    ///   - metric: Whether to show distances in km.
    ///   - formatTarget: Formats a card's target in its lift's unit.
    public static func review(
        _ draft: WeekEditDraft,
        cards: [StrengthExercise],
        sessions: [Exercise],
        boardWeek: StrengthBoardWeek,
        planWeek: StrengthPlanWeek?,
        metric: Bool,
        formatTarget: (StrengthExercise, Double) -> String
    ) -> WeekEditReview {
        var byDay: [Date: [ChangeLine]] = [:]
        let cardsByID = Dictionary(cards.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let sessionsByID = Dictionary(sessions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        for change in draft.cards {
            guard let card = cardsByID[change.cardID] else { continue }
            let from = boardWeek.day(of: card)
            let day = date(ofWeekday: from, weekStart: draft.weekStart)
            if change.skip {
                byDay[day, default: []].append(ChangeLine("\(card.name): skipped this week", kind: .skip))
            } else if let toDay = change.toDay {
                byDay[day, default: []].append(ChangeLine(
                    card.name, kind: .move,
                    before: dayLabel(date(ofWeekday: from, weekStart: draft.weekStart)),
                    after: dayLabel(date(ofWeekday: toDay, weekStart: draft.weekStart))
                ))
            }
            if let prescription = change.prescription, !change.skip {
                let current = planWeek?.prescription(for: card, metric: .weight, useMetricUnits: metric)
                byDay[day, default: []].append(ChangeLine(
                    card.name, kind: .edit,
                    before: prescriptionText(current.map { CardPrescription(sets: $0.sets, reps: $0.reps, target: $0.target) },
                                             card: card, formatTarget: formatTarget),
                    after: prescriptionText(prescription, card: card, formatTarget: formatTarget)
                ))
            }
        }

        for change in draft.sessions {
            guard let session = sessionsByID[change.exerciseID] else { continue }
            let day = session.date.startOfDay
            if change.skip {
                byDay[day, default: []].append(ChangeLine("\(session.name): skipped this week", kind: .skip))
                continue
            }
            if let date = change.date {
                byDay[day, default: []].append(ChangeLine(
                    session.name, kind: .move, before: dayLabel(session.date), after: dayLabel(date)
                ))
            }
            if change.editsValues {
                let name = change.name ?? session.name
                byDay[day, default: []].append(ChangeLine(
                    name, kind: .edit,
                    before: sessionText(type: session.type, miles: session.distanceMiles, seconds: session.durationSeconds, metric: metric),
                    after: sessionText(type: change.type ?? session.type,
                                       miles: change.distanceMiles ?? session.distanceMiles,
                                       seconds: change.durationSeconds ?? session.durationSeconds, metric: metric)
                ))
            }
        }

        for addition in draft.addedCards {
            let day = date(ofWeekday: addition.day, weekStart: draft.weekStart)
            let detail = addition.planSummary.map { ", \($0)" } ?? ""
            byDay[day, default: []].append(ChangeLine("\(addition.name)\(detail): added for this week only", kind: .add))
        }

        for addition in draft.addedSessions {
            let text = sessionText(type: addition.type, miles: addition.distanceMiles, seconds: addition.durationSeconds, metric: metric)
            byDay[addition.date.startOfDay, default: []].append(
                ChangeLine("\(addition.name) (\(text)): added for this week only", kind: .add)
            )
        }

        let sections = byDay.keys.sorted().map { day in
            ChangeSection(header: Self.sectionFormatter.string(from: day), lines: byDay[day] ?? [])
        }
        let backToNormal = Calendar.current.date(byAdding: .day, value: 7, to: draft.weekStart) ?? draft.weekStart
        return WeekEditReview(sections: sections, backToNormal: backToNormal,
                              footer: footer(weekStart: draft.weekStart, backToNormal: backToNormal))
    }

    /// What Restore puts back: every batch of the week, newest first.
    /// - Parameters:
    ///   - adjustments: The week's batches still in effect.
    ///   - cards: Every strength card.
    ///   - sessions: Every cardio session.
    public static func restoreLines(_ adjustments: [WeekAdjustment], cards: [StrengthExercise], sessions: [Exercise]) -> [ChangeLine] {
        let cardsByID = Dictionary(cards.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let sessionsByID = Dictionary(sessions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var lines: [ChangeLine] = []
        var seen = Set<String>()
        // The oldest batch's "before" is what the week goes back to.
        for adjustment in adjustments.sorted(by: { $0.createdAt < $1.createdAt }) {
            let snapshot = adjustment.snapshot
            for placement in snapshot.placements where seen.insert("card-\(placement.cardID)").inserted {
                guard let card = cardsByID[placement.cardID] else { continue }
                let day = placement.existed && !placement.skipped ? placement.weekdayIndex ?? card.weekdayIndex : card.weekdayIndex
                lines.append(ChangeLine(card.name, kind: .move, after: Calendar.current.weekdaySymbols[day]))
            }
            for prescription in snapshot.prescriptions where seen.insert("item-\(prescription.itemID)").inserted {
                let name = cards.first { $0.planItemID == prescription.itemID && $0.planID == prescription.planID }?.name ?? "A plan lift"
                lines.append(ChangeLine("\(name): back to the plan\u{2019}s sets × reps", kind: .edit))
            }
            for saved in snapshot.sessions where seen.insert("session-\(saved.id)").inserted {
                if let session = sessionsByID[saved.id] {
                    if session.isCompleted {
                        lines.append(ChangeLine("\(session.name): recorded, so it stays", kind: .keep))
                    } else {
                        lines.append(ChangeLine(saved.name, kind: .move, after: shortDayFormatter.string(from: saved.date)))
                    }
                } else {
                    lines.append(ChangeLine("\(saved.name) comes back on \(shortDayFormatter.string(from: saved.date))", kind: .add))
                }
            }
            for id in snapshot.addedCardIDs where seen.insert("added-\(id)").inserted {
                if let card = cardsByID[id] {
                    lines.append(ChangeLine("\(card.name): added this week, comes off", kind: .remove))
                }
            }
            for id in snapshot.addedSessionIDs where seen.insert("added-\(id)").inserted {
                guard let session = sessionsByID[id] else { continue }
                lines.append(session.isCompleted
                    ? ChangeLine("\(session.name): recorded, so it stays", kind: .keep)
                    : ChangeLine("\(session.name): added this week, comes off", kind: .remove))
            }
        }
        return lines.map { line in
            guard line.kind == .move, let day = line.after else { return line }
            return ChangeLine("\(line.text): back on \(day)", kind: .move)
        }
    }

    /// "These changes apply Dec 14–20 only. From Monday, Dec 21 your week goes back to normal."
    public static func footer(weekStart: Date, backToNormal: Date) -> String {
        "These changes apply \(weekRange(weekStart)) only. From \(longFormatter.string(from: backToNormal)) your week goes back to normal."
    }

    /// "Dec 14–20", or "Dec 28–Jan 3" across a month.
    public static func weekRange(_ weekStart: Date) -> String {
        let end = Calendar.current.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
        let sameMonth = Calendar.current.isDate(weekStart, equalTo: end, toGranularity: .month)
        return "\(monthDayFormatter.string(from: weekStart))–\(sameMonth ? dayFormatter.string(from: end) : monthDayFormatter.string(from: end))"
    }

    // MARK: Private

    /// The date of a weekday lane in the week starting `weekStart`.
    static func date(ofWeekday weekday: Int, weekStart: Date) -> Date {
        let offset = (weekday - weekStart.weekdayIndex + 7) % 7
        return Calendar.current.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
    }

    /// "Tue 15".
    private static func dayLabel(_ date: Date) -> String { shortDayFormatter.string(from: date) }

    /// "3×5 · 100 lb", "3×5", "100 lb", or "As planned".
    private static func prescriptionText(_ prescription: CardPrescription?, card: StrengthExercise,
                                         formatTarget: (StrengthExercise, Double) -> String) -> String {
        guard let prescription else { return card.plannedSummary ?? "As planned" }
        var parts: [String] = []
        if let sets = prescription.sets, let reps = prescription.reps { parts.append("\(sets)×\(reps)") }
        if let target = prescription.target { parts.append(formatTarget(card, target)) }
        return parts.isEmpty ? "No target" : parts.joined(separator: " · ")
    }

    /// "Run · 6 mi · 50:00", leaving out what's zero.
    private static func sessionText(type: ExerciseType, miles: Double, seconds: Int, metric: Bool) -> String {
        var parts = [type.rawValue]
        if miles > 0 { parts.append(miles.formattedDistance(metric: metric)) }
        if seconds > 0 { parts.append(seconds.formattedDuration) }
        return parts.joined(separator: " · ")
    }

    private static let sectionFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEEEMMMd")
        return formatter
    }()

    private static let shortDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEEd")
        return formatter
    }()

    private static let longFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEEEMMMd")
        return formatter
    }()

    private static let monthDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("MMMd")
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("d")
        return formatter
    }()
}
