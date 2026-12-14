//
//  WeekEditBar.swift
//  Train
//
//  This Week Only's banner, shown at the top of Cardio → Plan,
//  Strength → Plan and Home. While the lever is on it's an indigo bar,
//  "Editing this week only · Dec 14–20 · 3 pending", with Review and
//  Discard. Review lists every staged change by day and the date the week
//  goes back to normal (`WeekEditSummary`), and confirming writes the batch
//  (`WeekEditCommitter`), and the bar offers Undo for a few seconds. Once a week has been adjusted,
//  a slim "Week altered" bar on the Plan segments says when it goes back to
//  normal and offers Restore. Home leaves that bar out (`showsAdjusted`).
//
//  It owns its queries, like `LiftDetailView`, so it stays live wherever
//  it's placed.
//

import SwiftUI
import SwiftData

/// The This Week Only banner, review and undo.
struct WeekEditBar: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.weekEdit) private var weekEdit
    @Environment(\.strengthBoardWeek) private var boardWeek
    @Environment(\.strengthPlanWeek) private var planWeek
    @Environment(\.useMetricUnits) private var useMetricUnits
    @Environment(\.weekStartDay) private var weekStartDay
    @Query private var cards: [StrengthExercise]
    @Query private var sessions: [Exercise]
    @Query private var lifts: [StrengthLift]
    @Query private var adjustments: [WeekAdjustment]

    /// Whether to show the "Week altered" bar with Restore. Only the Plan
    /// segments show it; Home keeps the lever's banner but not this.
    var showsAdjusted = true

    @State private var review: ChangeReview?
    @State private var showPending = false
    /// The batch just applied, offering Undo in the bar for a few seconds.
    @State private var justApplied: WeekAdjustment?
    /// A one-time note in the bar, such as a dropped stale draft.
    @State private var note: String?

    /// This week's batches still in effect, newest first.
    private var activeAdjustments: [WeekAdjustment] {
        WeekEditCommitter.activeAdjustments(adjustments, now: Date(), firstWeekday: weekStartDay)
    }

    var body: some View {
        Group {
            if weekEdit.isOn, let draft = weekEdit.draft {
                editingBar(draft)
            } else if let applied = justApplied, !applied.isReverted {
                appliedBar(applied)
            } else if showsAdjusted, !activeAdjustments.isEmpty {
                adjustedBar
            } else if let note {
                noteBar(note)
            }
        }
        .animation(.snappy, value: weekEdit.isOn)
        .changeReview($review)
        .sheet(isPresented: $showPending) {
            PendingEditsSheet(cards: cards, sessions: sessions, onReview: openReview)
        }
        .onChange(of: weekEdit.reviewRequested, initial: true) { _, requested in
            guard requested else { return }
            weekEdit.reviewRequested = false
            openReview()
        }
        .onAppear {
            weekEdit.dropIfStale(now: Date(), firstWeekday: weekStartDay)
            if weekEdit.droppedStaleDraft {
                weekEdit.droppedStaleDraft = false
                note = "Last week\u{2019}s unapplied changes were dropped"
            }
        }
        // Undo and the one-time note go after a few seconds.
        .task(id: justApplied?.id) {
            guard justApplied != nil else { return }
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            withAnimation { justApplied = nil }
        }
        .task(id: note) {
            guard note != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation { note = nil }
        }
    }

    /// Straight after Apply: what happened, and Undo.
    private func appliedBar(_ adjustment: WeekAdjustment) -> some View {
        slimBar {
            Image(systemName: "calendar.badge.checkmark")
            Text("This week updated")
                .font(.caption.bold())
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Undo") {
                withAnimation {
                    _ = WeekEditCommitter.revert(adjustment, sessions: sessions, in: modelContext)
                    justApplied = nil
                }
            }
            .font(.caption.bold())
            .accessibilityIdentifier("weekEdit.undo")
        }
        .accessibilityIdentifier("weekEdit.appliedBanner")
    }

    /// A one-time note.
    private func noteBar(_ text: String) -> some View {
        slimBar {
            Image(systemName: "calendar.badge.clock")
            Text(text).font(.caption).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The slim indigo-on-tint bar the adjusted, applied and note states share.
    private func slimBar<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 8) { content() }
            .foregroundStyle(Color.weekEdit)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.weekEdit.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 12)
            .padding(.vertical, 2)
            .accessibilityElement(children: .contain)
    }

    // MARK: Bars

    private func editingBar(_ draft: WeekEditDraft) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "calendar.badge.clock")
                .font(.title3)
            Button {
                showPending = true
            } label: {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Editing this week only")
                        .font(.subheadline.bold())
                    Text("\(WeekEditSummary.weekRange(draft.weekStart)) · \(pendingText(draft.count))")
                        .font(.caption)
                        .opacity(0.9)
                        .accessibilityIdentifier("weekEdit.pendingCount")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Lists the pending changes")
            Button("Discard") { withAnimation { weekEdit.discard() } }
                .font(.caption.bold())
                .accessibilityIdentifier("weekEdit.discard")
            Button("Review") { openReview() }
                .font(.caption.bold())
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(Color.weekEdit)
                .disabled(draft.isEmpty)
                .accessibilityIdentifier("weekEdit.review")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.weekEdit, in: RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("weekEdit.banner")
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    private var adjustedBar: some View {
        let weekStart = Date().startOfWeek(firstWeekday: weekStartDay)
        let backToNormal = Calendar.current.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        return slimBar {
            Image(systemName: "calendar.badge.clock")
            Text("Week altered · back to normal \(backToNormal.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))")
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Restore") { openRestore() }
                .font(.caption.bold())
                .accessibilityIdentifier("weekEdit.restore")
        }
        .accessibilityIdentifier("weekEdit.adjustedBanner")
    }

    // MARK: Actions

    private func pendingText(_ count: Int) -> String {
        count == 1 ? "1 pending" : "\(count) pending"
    }

    /// Lays the draft out for the athlete to confirm.
    private func openReview() {
        guard let draft = weekEdit.draft, !draft.isEmpty else { return }
        if showPending {
            // One sheet at a time: let the pending list go first.
            showPending = false
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.45))
                openReview()
            }
            return
        }
        let summary = WeekEditSummary.review(
            draft, cards: cards, sessions: sessions, boardWeek: boardWeek, planWeek: planWeek,
            metric: useMetricUnits, formatTarget: formatTarget
        )
        review = ChangeReview(
            title: "This Week Only",
            sections: summary.sections,
            footer: summary.footer,
            confirmTitle: "Apply",
            identifier: "weekEdit.reviewSheet",
            perform: apply
        )
    }

    /// Writes the draft, releases the lever and offers Undo.
    private func apply() {
        guard let draft = weekEdit.draft else { return }
        let adjustment = withAnimation {
            WeekEditCommitter.commit(draft, cards: cards, sessions: sessions, planWeek: planWeek, in: modelContext)
        }
        weekEdit.finish()
        withAnimation { justApplied = adjustment }
    }

    /// Lays out what Restore puts back, for the athlete to confirm.
    private func openRestore() {
        let batches = activeAdjustments
        review = ChangeReview(
            title: "Restore This Week?",
            sections: [ChangeSection(header: "Back to your usual week",
                                     lines: WeekEditSummary.restoreLines(batches, cards: cards, sessions: sessions))],
            footer: "Recorded workouts stay as they are.",
            confirmTitle: "Restore",
            identifier: "weekEdit.restoreSheet",
            perform: {
                withAnimation {
                    for batch in batches {
                        _ = WeekEditCommitter.revert(batch, sessions: sessions, in: modelContext)
                    }
                }
            }
        )
    }

    /// A card's target in its lift's unit.
    private func formatTarget(_ card: StrengthExercise, _ value: Double) -> String {
        let metric = StrengthLiftRegistry.lift(forKey: card.liftKey, in: lifts)?.primaryMetric ?? .weight
        return metric.formatted(value, metric: useMetricUnits)
    }
}

/// Every staged change, each removable, with Review.
struct PendingEditsSheet: View {
    let cards: [StrengthExercise]
    let sessions: [Exercise]
    let onReview: () -> Void
    @Environment(\.weekEdit) private var weekEdit
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let draft = weekEdit.draft {
                    Section {
                        ForEach(draft.cards, id: \.cardID) { change in
                            row(name: cards.first { $0.id == change.cardID }?.name ?? "Lift",
                                icon: "dumbbell.fill", badge: change.badge)
                                .swipeActions {
                                    Button("Remove", role: .destructive) {
                                        weekEdit.stage { $0.discardCard(change.cardID) }
                                    }
                                }
                        }
                        ForEach(draft.sessions, id: \.exerciseID) { change in
                            row(name: sessions.first { $0.id == change.exerciseID }?.name ?? "Session",
                                icon: "figure.run", badge: change.badge)
                                .swipeActions {
                                    Button("Remove", role: .destructive) {
                                        weekEdit.stage { $0.discardSession(change.exerciseID) }
                                    }
                                }
                        }
                        ForEach(draft.addedCards, id: \.id) { addition in
                            row(name: addition.name, icon: "dumbbell.fill", badge: "Added")
                                .swipeActions {
                                    Button("Remove", role: .destructive) {
                                        weekEdit.stage { $0.removeAddition(addition.id) }
                                    }
                                }
                        }
                        ForEach(draft.addedSessions, id: \.id) { addition in
                            row(name: addition.name, icon: "figure.run", badge: "Added")
                                .swipeActions {
                                    Button("Remove", role: .destructive) {
                                        weekEdit.stage { $0.removeAddition(addition.id) }
                                    }
                                }
                        }
                    } footer: {
                        Text(draft.isEmpty
                             ? "Nothing pending. Drag cards to other days, tap + to add something for this week only, or long-press a card to skip or edit it."
                             : "Nothing changes until you review and apply. Swipe to remove one.")
                    }
                }
            }
            .navigationTitle("Pending This Week")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Review") { onReview() }
                        .disabled(weekEdit.pendingCount == 0)
                        .accessibilityIdentifier("weekEdit.pending.review")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func row(name: String, icon: String, badge: String) -> some View {
        HStack {
            Label(name, systemImage: icon)
            Spacer()
            PendingBadge(text: badge)
        }
        .accessibilityIdentifier("weekEdit.pending.row")
    }
}
