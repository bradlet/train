//
//  HealthImportReview.swift
//  TrainCore
//
//  What confirming the Apple Health import sheet will do, line by line:
//  the planned sessions it fills (#55), the workouts it adds as new, and the
//  ones it hides. The sheet shows it in a `ChangeReview` whenever it fills
//  or hides anything, and its footer says where hidden workouts are found
//  later. It must describe exactly what the sheet's commit writes.
//

import Foundation

/// The review shown before an Apple Health import fills or hides anything.
public struct HealthImportReview: Equatable, Sendable {
    /// The sheet's title.
    public static let title = "Review Import"
    /// Where hidden workouts are found again, shown whenever any are hidden.
    public static let hiddenFooter = "Hidden workouts won't show here or notify you again. To bring one back, go to Settings → Connections → Import from Apple Health and turn on Show Hidden."

    /// Section headers.
    public enum Header {
        public static let fill = "Fill planned sessions"
        public static let add = "Add as new workouts"
        public static let hide = "Hide"
    }

    /// What changes, grouped: fills, then new workouts, then hidden ones.
    public var sections: [ChangeSection]
    /// The closing note, set when anything is hidden.
    public var footer: String?
    /// The confirm button's title, e.g. "Import 3 & Hide 2".
    public var confirmTitle: String

    /// Day labels, e.g. "Tue Dec 15".
    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEE MMM d")
        return formatter
    }()

    /// The review for a commit, or `nil` when it neither fills nor hides
    /// anything (a plain import applies straight away).
    /// - Parameters:
    ///   - importing: The ticked workouts.
    ///   - fills: External ID → the planned session it fills, as committed.
    ///   - hiding: The workouts the commit hides.
    ///   - sessions: Exercises to look the filled sessions up in.
    ///   - metric: Whether to show kilometres.
    public static func make(
        importing: [TrainingRecord.Cardio],
        fills: [String: UUID],
        hiding: [TrainingRecord.Cardio],
        sessions: [Exercise],
        metric: Bool
    ) -> HealthImportReview? {
        let byID = Dictionary(sessions.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var fillLines: [ChangeLine] = []
        var addLines: [ChangeLine] = []
        for workout in importing.sorted(by: { $0.date < $1.date }) {
            if let id = workout.externalID, let sessionID = fills[id], let session = byID[sessionID], !session.isCompleted {
                fillLines.append(ChangeLine(
                    "\(day(session.date)) · \(session.name)",
                    kind: .edit,
                    before: "plan \(plannedSummary(session, metric: metric))",
                    after: actualSummary(workout, metric: metric)
                ))
            } else {
                addLines.append(ChangeLine(line(workout, metric: metric), kind: .add))
            }
        }
        let hideLines = hiding.sorted { $0.date < $1.date }.map { ChangeLine(line($0, metric: metric), kind: .skip) }
        guard !fillLines.isEmpty || !hideLines.isEmpty else { return nil }

        var sections: [ChangeSection] = []
        if !fillLines.isEmpty { sections.append(ChangeSection(header: Header.fill, lines: fillLines)) }
        if !addLines.isEmpty { sections.append(ChangeSection(header: Header.add, lines: addLines)) }
        if !hideLines.isEmpty { sections.append(ChangeSection(header: Header.hide, lines: hideLines)) }
        return HealthImportReview(
            sections: sections,
            footer: hideLines.isEmpty ? nil : hiddenFooter,
            confirmTitle: confirmTitle(importing: importing.count, hiding: hiding.count)
        )
    }

    /// The confirm button's title: "Import 3 & Hide 2", "Import 3" or "Hide 2".
    /// - Parameters:
    ///   - importing: How many workouts are ticked.
    ///   - hiding: How many will be hidden.
    public static func confirmTitle(importing: Int, hiding: Int) -> String {
        switch (importing, hiding) {
        case (0, let hide): return "Hide \(hide)"
        case (let count, 0): return "Import \(count)"
        default: return "Import \(importing) & Hide \(hiding)"
        }
    }

    /// "Tue Dec 15".
    public static func day(_ date: Date) -> String {
        dayFormatter.string(from: date)
    }

    /// A planned session's target: its distance, else its duration.
    public static func plannedSummary(_ session: Exercise, metric: Bool) -> String {
        session.distanceMiles > 0 ? session.distanceMiles.formattedDistance(metric: metric) : session.durationSeconds.formattedDuration
    }

    /// An import's actuals: "6.2 mi · 52:10", or just the duration.
    public static func actualSummary(_ workout: TrainingRecord.Cardio, metric: Bool) -> String {
        guard workout.distanceMiles > 0 else { return workout.durationSeconds.formattedDuration }
        return "\(workout.distanceMiles.formattedDistance(metric: metric)) · \(workout.durationSeconds.formattedDuration)"
    }

    /// "Tue Dec 15 · Run · 6.2 mi · 52:10".
    public static func line(_ workout: TrainingRecord.Cardio, metric: Bool) -> String {
        "\(day(workout.date)) · \(workout.type.rawValue) · \(actualSummary(workout, metric: metric))"
    }
}
