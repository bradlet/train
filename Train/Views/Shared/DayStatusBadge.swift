//
//  DayStatusBadge.swift
//  Train
//
//  The small "Done" / "Rest day" capsule beside a day's title: Home's Today
//  header and each Plan page's day. What it shows comes from
//  `DayCompletion`; partway is never labelled, so there's nothing to fall
//  short of. Done celebrates the moment it happens (a bounce and a success
//  haptic), never again on every appearance.
//

import SwiftUI

/// What a day's badge shows.
enum DayStatusBadgeKind: Equatable {
    /// Everything owed is recorded.
    case done
    /// Nothing scheduled.
    case rest

    /// Home's kind for a day's status (`nil` while open).
    init?(_ status: DayCompletion.Status) {
        switch status {
        case .done: self = .done
        case .rest: self = .rest
        case .open: return nil
        }
    }

    /// A Plan page's kind.
    init(_ badge: DayCompletion.PageBadge) {
        switch badge {
        case .done: self = .done
        case .rest: self = .rest
        }
    }
}

/// A green "Done" or grey "Rest day" capsule; nothing while the day is open.
struct DayStatusBadge: View {
    /// What to show, or `nil` for nothing.
    let kind: DayStatusBadgeKind?
    /// Icon only (the strength day chips).
    var compact: Bool = false
    /// Accessibility identifier while done.
    var doneID: String
    /// Accessibility identifier on a rest day.
    var restID: String

    /// Bumps when the day turns done while on screen, to play the bounce.
    @State private var celebration = 0

    var body: some View {
        Group {
            switch kind {
            case .done:
                capsule(text: "Done", symbol: "checkmark.seal.fill", tint: CompletionStyle.complete.color)
                    .symbolEffect(.bounce, value: celebration)
                    .accessibilityLabel("All planned training done")
                    .accessibilityIdentifier(doneID)
            case .rest:
                capsule(text: "Rest day", symbol: "moon.zzz.fill", tint: .secondary)
                    .accessibilityLabel("Rest day")
                    .accessibilityIdentifier(restID)
            case nil:
                EmptyView()
            }
        }
        .onChange(of: kind) { old, new in
            if new == .done, old != .done { celebration += 1 }
        }
        .sensoryFeedback(.success, trigger: celebration)
        .transition(.scale.combined(with: .opacity))
    }

    /// The capsule (or just the icon when compact).
    @ViewBuilder
    private func capsule(text: String, symbol: String, tint: Color) -> some View {
        if compact {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(tint)
        } else {
            Label(text, systemImage: symbol)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(tint)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(
                    Capsule().fill(kind == .done ? tint.opacity(0.15) : Color(.tertiarySystemFill))
                )
                .fixedSize()
        }
    }
}

#Preview {
    VStack(spacing: 12) {
        DayStatusBadge(kind: .done, doneID: "d", restID: "r")
        DayStatusBadge(kind: .rest, doneID: "d", restID: "r")
        DayStatusBadge(kind: .done, compact: true, doneID: "d", restID: "r")
    }
    .padding()
}
