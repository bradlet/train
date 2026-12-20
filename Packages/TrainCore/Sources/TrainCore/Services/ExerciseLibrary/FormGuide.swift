//
//  FormGuide.swift
//  TrainCore
//
//  Rules for a library entry's step-by-step form guide (#42): how a bundled
//  guide is checked, and how the custom-exercise editor tidies the lines an
//  athlete writes.
//

import Foundation

/// The form-guide rules shared by the bundled-library tests and the custom
/// exercise editor.
public enum FormGuide {
    /// The fewest steps a bundled guide may have.
    public static let minSteps = 3
    /// The most steps a bundled guide may have.
    public static let maxSteps = 8
    /// The longest a single step, cue or mistake line may be, in characters.
    public static let maxLineLength = 160

    /// Every way `entry`'s guide breaks the bundled-guide rules, as readable
    /// messages; empty when it passes. An entry without steps has no guide
    /// and passes only when it also has no cues or mistakes.
    public static func validationProblems(_ entry: LibraryExercise) -> [String] {
        var problems: [String] = []
        if entry.steps.isEmpty {
            if !entry.cues.isEmpty || !entry.commonMistakes.isEmpty {
                problems.append("\(entry.id): cues or mistakes without steps")
            }
            return problems
        }
        if !(minSteps...maxSteps).contains(entry.steps.count) {
            problems.append("\(entry.id): \(entry.steps.count) steps (want \(minSteps)–\(maxSteps))")
        }
        let lists = [("step", entry.steps), ("cue", entry.cues), ("mistake", entry.commonMistakes)]
        for (kind, lines) in lists {
            for (index, line) in lines.enumerated() {
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.isEmpty {
                    problems.append("\(entry.id): empty \(kind) \(index + 1)")
                } else if trimmed != line {
                    problems.append("\(entry.id): \(kind) \(index + 1) has surrounding whitespace")
                }
                if line.count > maxLineLength {
                    problems.append("\(entry.id): \(kind) \(index + 1) is \(line.count) characters (max \(maxLineLength))")
                }
            }
        }
        return problems
    }

    /// `lines` trimmed, with blank lines dropped, in order — what the custom
    /// exercise editor saves.
    public static func normalized(_ lines: [String]) -> [String] {
        lines
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
}
