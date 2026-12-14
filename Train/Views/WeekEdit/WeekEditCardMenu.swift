//
//  WeekEditCardMenu.swift
//  Train
//
//  A card's whole long-press menu while This Week Only is on. It
//  replaces the normal menu (`StrengthCardMenu`, `CardioCardMenu`) rather
//  than adding to it, so the mode stays short and focused. The items come
//  from TrainCore's `WeekEditMenu`.
//

import SwiftUI

/// The This Week Only menu for one card or session.
struct WeekEditCardMenu: View {
    let items: [WeekEditMenuItem]
    let perform: (WeekEditMenuItem) -> Void

    var body: some View {
        Section("This week only") {
            ForEach(items, id: \.self) { item in
                Button {
                    perform(item)
                } label: {
                    Label(item.title, systemImage: item.symbolName)
                }
                .disabled(item == .alreadyDone)
                .accessibilityIdentifier("weekEdit.menu.\(item.rawValue)")
            }
        }
    }
}

/// The indigo "pending" badge on a card with a staged change: "→ Thu", "Skip".
struct PendingBadge: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "clock.badge")
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.weekEdit, in: Capsule())
            .foregroundStyle(.white)
            .accessibilityLabel("Pending this week: \(text)")
            .accessibilityIdentifier("weekEdit.pendingBadge")
    }
}

/// The outlined "This week" tag on a card a confirmed batch placed:
/// "This week · usually Tue", "Skipped this week".
struct ThisWeekTag: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "calendar.badge.clock")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .overlay(Capsule().strokeBorder(Color.weekEdit.opacity(0.6)))
            .foregroundStyle(Color.weekEdit)
            .accessibilityIdentifier("weekEdit.thisWeekTag")
    }
}

/// The dashed indigo outline round the calendar or board while the lever is on.
struct WeekEditOutline: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        content.overlay {
            if isOn {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.weekEdit, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .padding(2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}

extension View {
    /// Outlines the view in This Week Only's dashed indigo while `isOn`.
    func weekEditOutline(_ isOn: Bool) -> some View {
        modifier(WeekEditOutline(isOn: isOn))
    }
}
