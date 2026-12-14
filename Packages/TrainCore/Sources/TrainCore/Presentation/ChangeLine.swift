//
//  ChangeLine.swift
//  TrainCore
//
//  One line of a "here's exactly what will change" review (plan transitions,
//  Reset to Plan Default, Arrange, This Week Only). Summaries produce these;
//  the app's `ChangeReviewSheet` draws them, so every review reads the same.
//

import Foundation

/// What kind of change a line describes; picks its icon.
public enum ChangeKind: String, Codable, Sendable, CaseIterable {
    /// A general change, the default.
    case change
    /// Something moves to another day.
    case move
    /// A value changes (before → after).
    case edit
    /// Skipped for a while; comes back on its own.
    case skip
    /// Removed.
    case remove
    /// Added.
    case add
    /// Kept as it is.
    case keep

    /// The SF Symbol drawn beside a line of this kind.
    public var symbolName: String {
        switch self {
        case .change: return "arrow.right.circle"
        case .move: return "calendar.badge.clock"
        case .edit: return "slider.horizontal.3"
        case .skip: return "forward.end.circle"
        case .remove: return "minus.circle"
        case .add: return "plus.circle"
        case .keep: return "checkmark.circle"
        }
    }
}

/// One change, in plain words, with an optional before → after.
public struct ChangeLine: Hashable, Sendable {
    /// What changes: "Back Squat", or a whole sentence when there's no before/after.
    public var text: String
    /// Its kind, which picks the icon.
    public var kind: ChangeKind
    /// The old value, shown struck through before the arrow.
    public var before: String?
    /// The new value, shown bold after the arrow.
    public var after: String?

    /// A line of plain text.
    public init(_ text: String, kind: ChangeKind = .change, before: String? = nil, after: String? = nil) {
        self.text = text
        self.kind = kind
        self.before = before
        self.after = after
    }

    /// Whether the line shows a before → after.
    public var isDiff: Bool { before != nil && after != nil }

    /// The line as one sentence, for VoiceOver and plain-text contexts.
    public var plainText: String {
        guard let before, let after else { return text }
        return "\(text): \(before) → \(after)"
    }
}

/// A titled group of lines, such as one day's changes.
public struct ChangeSection: Hashable, Sendable {
    /// The section's header, or `nil` for none.
    public var header: String?
    /// Its lines, in order.
    public var lines: [ChangeLine]

    /// A section.
    public init(header: String? = nil, lines: [ChangeLine]) {
        self.header = header
        self.lines = lines
    }
}

extension Array where Element == String {
    /// Plain-text summary lines as change lines of one kind.
    public func changeLines(kind: ChangeKind = .change) -> [ChangeLine] {
        map { ChangeLine($0, kind: kind) }
    }
}
