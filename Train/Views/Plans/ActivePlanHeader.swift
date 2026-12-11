//
//  ActivePlanHeader.swift
//  Train
//
//  The running plan's header (#33), shared by Cardio → Plan, Strength →
//  Plan and Home: "Week 3 of 8 · Build" over a phase timeline, and a menu
//  to nudge the whole plan a week later or earlier, undo a nudge, stop the
//  plan, or — from its last week — choose what comes next. Past the end
//  the board holds the last full week until the athlete chooses, so the
//  menu then offers only What next? (Settle ends the plan).
//

import SwiftUI
import SwiftData

struct ActivePlanHeader: View {
    let plan: TrainingPlan
    /// Opens the plan's page in the library, if the host offers it.
    var onViewPlan: (() -> Void)? = nil
    /// Opens the library to pick the next plan, if the host offers it.
    var onPickNext: (() -> Void)? = nil
    /// Opens the "more miles" sheet, when a steady plan offers it (#49).
    var onMoreMiles: (() -> Void)? = nil

    @Environment(\.modelContext) private var modelContext
    @Environment(\.useMetricUnits) private var useMetricUnits
    @Environment(\.weekStartDay) private var weekStartDay
    /// The Settle / Run It Again change list waiting for the athlete's OK.
    @State private var pendingChange: PlanChangeConfirmation?
    /// What stopping would do, while its confirmation shows.
    @State private var stopSummary: PlanStopSummary?
    @State private var message: String?
    /// Repeat a Week's choices, while its dialog shows (#48).
    @State private var repeatOptions: PlanRepeatOptions?

    private var state: PlanHeaderState {
        PlanHeaderState(name: plan.name, preset: plan.preset, calendar: plan.calendar, now: Date())
    }

    var body: some View {
        let state = state
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: "list.bullet.clipboard")
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 1) {
                    Text(state.title)
                        .font(.subheadline.bold())
                    Text(message ?? state.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("plan.header.detail")
                }
                Spacer()
                menu(state)
            }
            if let onMoreMiles {
                Button(action: onMoreMiles) {
                    Label("Ready for more miles?", systemImage: "chevron.right")
                        .labelStyle(TrailingIconLabelStyle())
                        .font(.caption.bold())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("plan.moreMiles")
            }
            if state.lengthWeeks > 0 {
                PhaseTimeline(
                    segments: state.segments,
                    lengthWeeks: state.lengthWeeks,
                    currentWeek: state.currentWeek,
                    lightWeeks: Set((plan.preset?.lightWeeks ?? []).map { $0 - 1 }),
                    skippedBefore: plan.joinedWeek
                )
            }
        }
        .padding(10)
        .background(.tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("plan.header")
        .sheet(item: $pendingChange) { change in
            PlanChangeConfirmationSheet(change: change) {
                withAnimation { change.perform() }
            }
        }
        .confirmationDialog(
            "Repeat a week?",
            isPresented: Binding(get: { repeatOptions != nil }, set: { if !$0 { repeatOptions = nil } }),
            titleVisibility: .visible,
            presenting: repeatOptions
        ) { options in
            ForEach(options.choices) { choice in
                Button(choice.title) { repeatWeek(choice) }
                    .accessibilityIdentifier("plan.repeat.\(choice.rawValue)")
            }
            Button("Cancel", role: .cancel) {}
        } message: { options in
            Text(options.message)
        }
        .confirmationDialog(
            "Stop \(plan.name)?",
            isPresented: Binding(get: { stopSummary != nil }, set: { if !$0 { stopSummary = nil } }),
            titleVisibility: .visible,
            presenting: stopSummary
        ) { summary in
            if summary.offersSessionChoice {
                Button(summary.keepTitle) { stop(keepSessions: true) }
                Button(summary.removeTitle, role: .destructive) { stop(keepSessions: false) }
            } else {
                Button("Stop Plan", role: .destructive) { stop(keepSessions: true) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { summary in
            Text(summary.message)
        }
    }

    private func menu(_ state: PlanHeaderState) -> some View {
        Menu {
            if state.offersWhatNext {
                Section("What next?") {
                    Button { confirmSettle() } label: { Label("Settle Into It", systemImage: "arrow.down.to.line") }
                        .accessibilityIdentifier("plan.settle")
                    Button { confirmRunAgain() } label: { Label("Run It Again", systemImage: "arrow.clockwise") }
                        .accessibilityIdentifier("plan.runAgain")
                    if let onPickNext {
                        Button { onPickNext() } label: { Label("Pick the Next Plan", systemImage: "list.bullet.rectangle") }
                    }
                }
            }
            // An attached plan (#34) follows its cardio plan's nudges.
            if state.position != .after && plan.parentPlanID == nil {
                Section {
                    if PlanRepeat.options(for: plan, now: Date()) != nil {
                        Button { repeatOptions = PlanRepeat.options(for: plan, now: Date()) } label: {
                            Label("Repeat a Week…", systemImage: "repeat")
                        }
                        .accessibilityIdentifier("plan.repeatWeek")
                    }
                    Button { nudge(7, state) } label: { Label("Nudge Plan a Week Later", systemImage: "calendar.badge.plus") }
                        .accessibilityIdentifier("plan.nudgeLater")
                    if state.canNudgeEarlier {
                        Button { nudge(-7, state) } label: { Label("Nudge Plan a Week Earlier", systemImage: "calendar.badge.minus") }
                    }
                    if state.canUndoNudge {
                        Button { undoNudge() } label: { Label("Undo Last Nudge", systemImage: "arrow.uturn.backward") }
                            .accessibilityIdentifier("plan.undoNudge")
                    }
                }
            }
            if let onViewPlan {
                Button { onViewPlan() } label: { Label("View Plan", systemImage: "doc.text") }
            }
            // Past the end, Settle Into It is how a plan ends.
            if state.position != .after {
                Button(role: .destructive) {
                    stopSummary = PlanTransitions.stopSummary(plan, now: Date(), in: modelContext)
                } label: {
                    Label("Stop Plan", systemImage: "stop.circle")
                }
                .accessibilityIdentifier("plan.stop")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.title3)
        }
        .accessibilityIdentifier("plan.menu")
    }

    private func nudge(_ days: Int, _ state: PlanHeaderState) {
        withAnimation {
            if PlanShifter.nudge(plan, fromWeek: state.nudgeFromWeek, byDays: days, in: modelContext) {
                flash(days > 0 ? "Plan moved a week later" : "Plan moved a week earlier")
            }
        }
    }

    private func repeatWeek(_ choice: PlanRepeatChoice) {
        withAnimation {
            if PlanRepeat.apply(choice, to: plan, now: Date(), in: modelContext) {
                flash(choice == .thisWeek ? "Next week repeats this one" : "Next week repeats last week")
            }
        }
    }

    private func undoNudge() {
        withAnimation { PlanShifter.undoNudge(plan, in: modelContext) }
        flash("Nudge undone")
    }

    private func stop(keepSessions: Bool) {
        withAnimation {
            PlanTransitions.stop(plan, keepSessions: keepSessions, now: Date(), useMetricUnits: useMetricUnits, in: modelContext)
        }
    }

    /// Lays out what settling changes, for the athlete to confirm.
    private func confirmSettle() {
        let summary = PlanTransitions.settleSummary(plan, now: Date(), in: modelContext)
        pendingChange = PlanChangeConfirmation(
            title: "Settle Into It?", planName: plan.name, lines: summary.lines, confirmTitle: "Settle",
            perform: { PlanTransitions.settle(plan, useMetricUnits: useMetricUnits, in: modelContext) }
        )
    }

    /// Lays out what running the plan again changes, for the athlete to confirm.
    private func confirmRunAgain() {
        let nextWeek = PlanCalendar.adding(days: 7, to: Date().startOfWeek(firstWeekday: weekStartDay))
        guard let summary = PlanTransitions.runAgainSummary(plan, startDate: nextWeek, useMetricUnits: useMetricUnits, in: modelContext) else { return }
        pendingChange = PlanChangeConfirmation(
            title: "Run It Again?", planName: plan.name, lines: summary.lines, confirmTitle: "Run Again",
            perform: {
                _ = try? PlanTransitions.runAgain(plan, startDate: nextWeek, firstWeekday: weekStartDay,
                                                  useMetricUnits: useMetricUnits, in: modelContext)
            }
        )
    }

    /// Shows a short confirmation in place of the detail line.
    private func flash(_ text: String) {
        message = text
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.5))
            message = nil
        }
    }
}

// MARK: - Plan session marks

private struct PlanCalendarsKey: EnvironmentKey {
    static let defaultValue: [UUID: PlanCalendar] = [:]
}

extension EnvironmentValues {
    /// Calendars of the running plans by id, so a plan session's card can
    /// tell whether the athlete moved it (#33).
    var planCalendars: [UUID: PlanCalendar] {
        get { self[PlanCalendarsKey.self] }
        set { self[PlanCalendarsKey.self] = newValue }
    }
}

extension Array where Element == TrainingPlan {
    /// Calendars of the active and paused plans, by id.
    var liveCalendars: [UUID: PlanCalendar] {
        Dictionary(filter { $0.status == .active }.map { ($0.id, $0.calendar) },
                   uniquingKeysWith: { first, _ in first })
    }
}

/// A plan change waiting for the athlete's OK: what it does, line by line.
struct PlanChangeConfirmation: Identifiable {
    let id = UUID()
    let title: String
    let planName: String
    let lines: [String]
    let confirmTitle: String
    let perform: () -> Void
}

/// Lists exactly what a plan change will do; nothing happens until the
/// athlete confirms.
private struct PlanChangeConfirmationSheet: View {
    let change: PlanChangeConfirmation
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(change.lines.enumerated()), id: \.offset) { _, line in
                        Label(line, systemImage: "arrow.right.circle")
                            .font(.subheadline)
                            .accessibilityIdentifier("planChange.line")
                    }
                } header: {
                    Text("\(change.planName): this will")
                }
            }
            .navigationTitle(change.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityIdentifier("planChange.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(change.confirmTitle) {
                        onConfirm()
                        dismiss()
                    }
                    .accessibilityIdentifier("planChange.confirm")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Title first, then a small icon (a disclosure chevron).
private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.title
            configuration.icon.imageScale(.small)
        }
    }
}
