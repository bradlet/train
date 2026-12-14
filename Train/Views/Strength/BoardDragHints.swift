//
//  BoardDragHints.swift
//  Train
//
//  While a card is dragged, the strength board shows where it can go. Each
//  destination has its own look, so none reads as another:
//  - Superset (blue link, `SupersetCandidateHint`): hold on a lone card.
//  - Another day (purple calendar, `DayChipDropHint`): drop on its chip,
//    then choose Move or Duplicate.
//  - Offloaded / back to the plan (grey tray, `SectionDropHint`): drop on
//    the section. No confirmation, because dragging it back is as easy.
//

import SwiftUI

/// Follows one drag across the whole board: the day chips and every lane's
/// drop targets. SwiftUI has no drag events, so the drag counts as on while
/// any drop target is hovered, and off a moment after none is. The lifted
/// card is the one whose drag payload was built. A long press for the menu
/// builds it too, so `source` alone never turns hints on.
@MainActor @Observable
final class BoardDrag {
    /// Whether a drag is over the board.
    private(set) var isDragging = false
    /// The card being dragged.
    private(set) var source: UUID?
    /// Ends the drag once it has left every drop target a moment.
    @ObservationIgnored private var endTask: Task<Void, Never>?

    /// Records which card a starting drag lifted.
    func lift(_ id: UUID) { source = id }

    /// Follows a drop target's hover state.
    func note(targeted: Bool) {
        endTask?.cancel()
        endTask = nil
        if targeted {
            if !isDragging { withAnimation(.snappy) { isDragging = true } }
        } else {
            endTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.4))
                guard !Task.isCancelled else { return }
                self.end()
            }
        }
    }

    /// Ends the drag (on a drop): every hint goes.
    func end() {
        endTask?.cancel()
        endTask = nil
        source = nil
        withAnimation(.snappy) { isDragging = false }
    }

    /// The dragged card, while a drag is over the board.
    func dragged(in cards: [StrengthExercise]) -> StrengthExercise? {
        guard isDragging, let source else { return nil }
        return cards.first { $0.id == source }
    }
}

/// The colours that tell the board's drop destinations apart.
enum BoardDropStyle {
    /// Another day's chip: move or duplicate there.
    static let day = Color.purple
    /// The other section of the lane: offload, or back to the plan.
    static let section = Color.gray
}

/// Marks a day chip a dragged card can go to: drop to move or duplicate it
/// there. `isTargeted` is the chip the drag is over.
struct DayChipDropHint: View {
    let isTargeted: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 8)
            .strokeBorder(BoardDropStyle.day.opacity(isTargeted ? 1 : 0.7), lineWidth: isTargeted ? 2.5 : 1.5)
            .background(
                RoundedRectangle(cornerRadius: 8).fill(BoardDropStyle.day.opacity(isTargeted ? 0.22 : 0.06))
            )
            .overlay(alignment: .bottom) {
                Image(systemName: "calendar.badge.plus")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(BoardDropStyle.day)
                    .padding(3)
                    .background(Circle().fill(Color(.systemBackground)))
                    .overlay(Circle().strokeBorder(BoardDropStyle.day.opacity(0.7), lineWidth: 1))
                    .offset(y: 8)
            }
            .scaleEffect(isTargeted ? 1.06 : 1)
            .allowsHitTesting(false)
            .transition(.opacity)
            .sensoryFeedback(.selection, trigger: isTargeted) { _, new in new }
            .accessibilityHidden(true)
    }
}

/// Marks the lane section a dragged card can drop into without asking:
/// Offloaded for a planned card, the plan for an offloaded one.
struct SectionDropHint: View {
    /// Whether the section is Offloaded (else the plan).
    let offloaded: Bool
    let isTargeted: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 12)
            .strokeBorder(
                BoardDropStyle.section.opacity(isTargeted ? 0.9 : 0.6),
                style: StrokeStyle(lineWidth: isTargeted ? 2.5 : 1.5, dash: isTargeted ? [] : [8, 5])
            )
            .background(
                RoundedRectangle(cornerRadius: 12).fill(BoardDropStyle.section.opacity(isTargeted ? 0.16 : 0))
            )
            .overlay(alignment: .bottom) {
                Label(offloaded ? "Drop to offload" : "Drop to plan",
                      systemImage: offloaded ? "tray.and.arrow.down.fill" : "tray.and.arrow.up.fill")
                    .font(.caption2.bold())
                    .foregroundStyle(isTargeted ? Color.white : Color.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(isTargeted ? BoardDropStyle.section : Color(.systemBackground)))
                    .overlay(Capsule().strokeBorder(BoardDropStyle.section.opacity(0.5), lineWidth: 1))
                    .padding(6)
            }
            .allowsHitTesting(false)
            .transition(.opacity)
            .sensoryFeedback(.selection, trigger: isTargeted) { _, new in new }
            .accessibilityIdentifier(offloaded ? "strength.offloadDropHint" : "strength.planDropHint")
    }
}
