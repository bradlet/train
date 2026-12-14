//
//  WeekEditToggle.swift
//  Train
//
//  The This Week Only lever, in the Cardio → Plan and Strength → Plan
//  toolbars. Off, it's a plain toolbar icon. On, it's a filled indigo
//  capsule that says so. Releasing it with changes staged asks first:
//  Review Changes, Discard Changes or Keep Editing.
//

import SwiftUI

/// The lever.
struct WeekEditToggle: View {
    @Environment(\.weekEdit) private var weekEdit
    @Environment(\.weekStartDay) private var weekStartDay
    @State private var confirmRelease = false

    var body: some View {
        Group {
            if weekEdit.isOn {
                Button {
                    if weekEdit.pendingCount > 0 {
                        confirmRelease = true
                    } else {
                        withAnimation { weekEdit.discard() }
                    }
                } label: {
                    Text("This week")
                        .font(.subheadline.bold())
                }
                // Filled indigo, unlike every other toolbar item.
                .buttonStyle(.borderedProminent)
                .tint(Color.weekEdit)
                .accessibilityLabel("This Week Only is on")
                .accessibilityHint("Turns This Week Only off")
            } else {
                Button {
                    withAnimation { weekEdit.turnOn(now: Date(), firstWeekday: weekStartDay) }
                } label: {
                    Label("This Week Only", systemImage: "calendar.badge.clock")
                }
                .accessibilityHint("Changes you make next apply to this week only")
            }
        }
        .accessibilityIdentifier("weekEdit.toggle")
        .confirmationDialog("You have changes for this week", isPresented: $confirmRelease, titleVisibility: .visible) {
            Button("Review Changes") { weekEdit.reviewRequested = true }
                .accessibilityIdentifier("weekEdit.release.review")
            Button("Discard Changes", role: .destructive) { withAnimation { weekEdit.discard() } }
                .accessibilityIdentifier("weekEdit.release.discard")
            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text("They haven\u{2019}t been applied yet.")
        }
    }
}
