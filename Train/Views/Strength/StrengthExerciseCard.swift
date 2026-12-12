//
//  StrengthExerciseCard.swift
//  Train
//
//  A kanban card for one strength exercise: name, muscle group, and either a
//  ✓ with this week's value (when the card was recorded this week) or its
//  lift's most recent record. Draggable between lanes/days; tap to record a
//  session; context menu for moving, offloading, and deleting.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

// MARK: - Drag Transfer Type

/// Custom UTType for strength exercise drag-and-drop within the app.
extension UTType {
    static let strengthExerciseDragItem = UTType(exportedAs: "com.bradlet.train.strengthexercise")
}

/// Lightweight transferable payload carrying only the strength exercise's UUID.
struct StrengthExerciseDragItem: Transferable, Codable {
    let exerciseID: UUID

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .strengthExerciseDragItem)
    }
}

// MARK: - Card

/// A compact kanban card for a strength exercise.
struct StrengthExerciseCard: View {
    let exercise: StrengthExercise
    /// The latest record of this card's lift (from any card), if any.
    let latestRecord: StrengthRecord?
    /// This card's latest record in the current week, if any (see
    /// `StrengthWeek.recordsBySlot`). Shown as a ✓ in place of `latestRecord`.
    var weekRecord: StrengthRecord? = nil
    /// For a group card (#24): the member it offers (or recorded this week).
    var assignment: GroupAssignment? = nil
    /// What the card records in; time and distance show no sets × reps.
    var metric: LiftMetric = .weight
    /// Opens the group editor ("Edit Group" on a group card, "Make This a
    /// Group" on a single-lift card); `nil` hides the item.
    var onGroup: (() -> Void)? = nil
    /// Opens the lift's (or group's) history in Strength → Progress.
    var onHistory: (() -> Void)? = nil
    /// Duplicates the card onto another day's plan (#18).
    var onDuplicate: ((Int) -> Void)? = nil
    /// Opens "Replace Lift…"; offered only on the running plan's cards.
    var onReplace: (() -> Void)? = nil
    /// The card's target this week and any nudge (#20).
    var target: CardTarget? = nil
    /// Accepts the nudge's suggested target.
    var onAcceptNudge: ((Double) -> Void)? = nil
    /// "Not yet": snoozes the nudge.
    var onSnoozeNudge: (() -> Void)? = nil
    /// A plan lift whose phase started and is waiting to be added: its
    /// badge ("New in Build"), or `nil` for any other card.
    var waitingLabel: String? = nil
    /// Adds a waiting plan lift to the day's active lane.
    var onAddFromPlan: (() -> Void)? = nil
    /// The card's superset label ("A1") and where it sits in the bracket (#41).
    var supersetLabel: String? = nil
    var bracket: Superset.BracketPosition? = nil
    /// Cards in the lane this one can be paired with.
    var pairCandidates: [StrengthExercise] = []
    /// Pairs this card with another in its lane.
    var onPair: ((StrengthExercise) -> Void)? = nil
    /// Takes this card out of its superset.
    var onUnpair: (() -> Void)? = nil
    /// Called when the user taps the card to record a session.
    let onRecord: () -> Void
    /// Called when the user picks a destination day from the context menu.
    let onMoveToDay: (Int) -> Void
    /// Called when the user toggles the exercise between active and offloaded.
    let onToggleOffloaded: () -> Void
    /// Called when the user confirms deletion.
    let onDelete: () -> Void

    @Environment(\.useMetricUnits) private var useMetricUnits
    @Environment(\.strengthPlanWeek) private var planWeek
    @Environment(\.strengthPhaseWeek) private var phaseWeek

    /// The plan badge: this week's computed sets × reps for a plan card (#33).
    private var weekSummary: String? { exercise.weekSummary(planWeek, metric: metric) }
    @State private var showDeleteConfirmation = false
    @State private var showPlanEditor = false

    /// Cached formatter for the latest-workout date, e.g. "Jun 12".
    private static let workoutDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f
    }()

    var body: some View {
        Button(action: onRecord) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    if let supersetLabel {
                        Text(supersetLabel)
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundStyle(.tint)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(.tint.opacity(0.15), in: Capsule())
                            .accessibilityLabel("Superset \(supersetLabel)")
                            .accessibilityIdentifier("strengthCard.superset")
                    } else {
                        Image(systemName: "dumbbell.fill")
                            .foregroundStyle(exercise.muscleGroup.color)
                            .font(.caption)
                    }
                    Text(exercise.name)
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if exercise.isGroup {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Movement group")
                    }
                    if exercise.isOptional { OptionalTag() }
                    Spacer(minLength: 0)
                    if weekRecord != nil {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.subheadline)
                            .accessibilityLabel("Done this week")
                            .accessibilityIdentifier("strengthCard.weekCheck.\(exercise.name)")
                    }
                }
                if let assignment {
                    Text(memberLine(assignment))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(assignment.isRecorded ? Color.green : Color.primary)
                        .lineLimit(1)
                        .accessibilityIdentifier("strengthCard.member.\(exercise.name)")
                }
                // A plan lift whose phase started: it waits, highlighted,
                // for the athlete to add it (the plan never adds work).
                if let waitingLabel {
                    Label(waitingLabel, systemImage: "sparkles")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        .accessibilityIdentifier("strengthCard.waiting.\(exercise.name)")
                }
                // A phase-scoped lift outside this week's phase: it waits in
                // the offloaded section (or was pulled in early).
                else if let joins = phaseWeek?.joinsLabel(for: exercise) {
                    Label(joins, systemImage: "calendar.badge.clock")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("strengthCard.joins.\(exercise.name)")
                }
                HStack(spacing: 6) {
                    Text(exercise.muscleGroup.rawValue)
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(exercise.muscleGroup.color.opacity(0.15))
                        .foregroundStyle(exercise.muscleGroup.color)
                        .clipShape(Capsule())
                    if let target {
                        Label(target.metric.formatted(target.value, metric: useMetricUnits), systemImage: "scope")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background((target.isLight ? Color.teal : Color.orange).opacity(0.15))
                            .foregroundStyle(target.isLight ? Color.teal : Color.orange)
                            .clipShape(Capsule())
                            .accessibilityIdentifier("strengthCard.target.\(exercise.name)")
                    }
                    if let plan = weekSummary {
                        let light = exercise.isLight(in: planWeek)
                        Label(plan, systemImage: "leaf.fill")
                            .labelStyle(PlanBadgeLabelStyle(showsIcon: light))
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background((light ? Color.lightSession : Color.secondary).opacity(0.15))
                            .foregroundStyle(light ? Color.lightSession : Color.secondary)
                            .clipShape(Capsule())
                            .accessibilityLabel(light ? "Light week: \(plan)" : plan)
                            .accessibilityIdentifier("strengthCard.plan.\(exercise.name)")
                    }
                    if let thisWeek = weekRecord {
                        Text(thisWeek.summary(useMetricUnits: useMetricUnits))
                            .font(.caption2.bold())
                            .foregroundStyle(.green)
                            .lineLimit(1)
                    } else if let latest = latestRecord {
                        Text(latestSummary(latest))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else {
                        Text("No records yet")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                if let nudge = target?.nudge, let onAcceptNudge {
                    nudgeChip(nudge, accept: onAcceptNudge)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(exercise.muscleGroup.color.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(waitingLabel != nil ? Color.accentColor : exercise.muscleGroup.color.opacity(0.25),
                                  lineWidth: waitingLabel != nil ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        // The superset bracket: a bar down the leading edge; the link gap
        // below (`SupersetLinkGap`) carries it on to the next card.
        .overlay(alignment: .leading) {
            if let bracket {
                UnevenRoundedRectangle(
                    topLeadingRadius: bracket == .first ? 2 : 0,
                    bottomLeadingRadius: bracket == .last ? 2 : 0,
                    bottomTrailingRadius: bracket == .last ? 2 : 0,
                    topTrailingRadius: bracket == .first ? 2 : 0
                )
                .fill(.tint)
                .frame(width: 3)
                .padding(.top, bracket == .first ? 8 : 0)
                .padding(.bottom, bracket == .last ? 8 : 0)
                .offset(x: -6)
                .accessibilityHidden(true)
            }
        }
        // Outside the card's own button so it takes its own taps.
        .overlay(alignment: .topTrailing) {
            if let onAddFromPlan {
                Button(action: onAddFromPlan) {
                    Label("Add to week", systemImage: "plus")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .padding(8)
            }
        }
        .accessibilityIdentifier("strengthCard.\(exercise.id.uuidString)")
        .draggable(StrengthExerciseDragItem(exerciseID: exercise.id))
        .contextMenu {
            Button { onRecord() } label: {
                Label("Record", systemImage: "checkmark.circle")
            }
            Button { showPlanEditor = true } label: {
                Label("Edit Plan", systemImage: "list.number")
            }
            if let onReplace, planWeek?.owns(exercise) == true {
                Button(action: onReplace) {
                    Label(exercise.isGroup ? "Replace Group…" : "Replace Lift…", systemImage: "arrow.left.arrow.right")
                }
                .accessibilityIdentifier("strengthCard.replace")
            }
            if let onHistory {
                Button(action: onHistory) {
                    Label("History", systemImage: "chart.line.uptrend.xyaxis")
                }
            }
            if let onGroup {
                Button(action: onGroup) {
                    Label(
                        exercise.isGroup ? "Edit Group" : "Make This a Group",
                        systemImage: "arrow.triangle.2.circlepath"
                    )
                }
            }
            Menu {
                ForEach(0..<7, id: \.self) { dayIndex in
                    Button(Calendar.current.weekdaySymbols[dayIndex]) {
                        onMoveToDay(dayIndex)
                    }
                }
            } label: {
                Label("Move to Day", systemImage: "calendar")
            }
            if let onDuplicate {
                Menu {
                    ForEach(0..<7, id: \.self) { dayIndex in
                        if dayIndex != exercise.weekdayIndex {
                            Button(Calendar.current.weekdaySymbols[dayIndex]) { onDuplicate(dayIndex) }
                        }
                    }
                } label: {
                    Label("Duplicate to Day", systemImage: "plus.square.on.square")
                }
            }
            if let onPair, !pairCandidates.isEmpty {
                Menu {
                    ForEach(pairCandidates) { partner in
                        Button(partner.name) { onPair(partner) }
                    }
                } label: {
                    Label("Pair With…", systemImage: "link")
                }
                .accessibilityIdentifier("strengthCard.pairWith")
            }
            if let onUnpair, supersetLabel != nil {
                Button(action: onUnpair) {
                    Label("Unpair", systemImage: "scissors")
                }
                .accessibilityIdentifier("strengthCard.unpair")
            }
            Button { onToggleOffloaded() } label: {
                Label(
                    exercise.isOffloaded ? "Move to Active Plan" : "Offload",
                    systemImage: exercise.isOffloaded ? "tray.and.arrow.up" : "tray.and.arrow.down"
                )
            }
            Button(role: .destructive) { showDeleteConfirmation = true } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .sheet(isPresented: $showPlanEditor) {
            EditStrengthPlanSheet(exercise: exercise)
        }
        .confirmationDialog(
            "Delete \(exercise.name)?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) { onDelete() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The card is removed from the board. Its recorded history stays with the lift.")
        }
    }

    /// "↑ 190 lb?" (met twice) or "Drop to 175 lb?" (stalled): tap to
    /// accept, long-press for "Not yet".
    private func nudgeChip(_ nudge: TargetNudge, accept: @escaping (Double) -> Void) -> some View {
        let value = target?.metric.formatted(nudge.value, metric: useMetricUnits) ?? ""
        let text: String
        switch nudge {
        case .up: text = "↑ \(value)?"
        case .stall: text = "Drop to \(value)?"
        }
        return Button { accept(nudge.value) } label: {
            Text(text)
                .font(.caption.bold())
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.orange.opacity(0.18)))
                .foregroundStyle(.orange)
        }
        .buttonStyle(.borderless)
        .contextMenu {
            if let onSnoozeNudge {
                Button("Not Yet", action: onSnoozeNudge)
            }
        }
        .accessibilityIdentifier("strengthCard.nudge.\(exercise.name)")
    }

    /// The group card's member line: "Up next: Incline Dumbbell Press",
    /// "Block 2: Dumbbell Bench", or the member done this week.
    private func memberLine(_ assignment: GroupAssignment) -> String {
        if assignment.isRecorded { return assignment.member.name }
        if let block = assignment.heldBlock { return "Block \(block): \(assignment.member.name)" }
        return "Up next: \(assignment.member.name)"
    }

    /// One-line summary of the latest record, e.g. "185 lb · Max · Jun 12"
    /// or "Done · Jun 12".
    private func latestSummary(_ record: StrengthRecord) -> String {
        let date = Self.workoutDateFormatter.string(from: record.date)
        return "\(record.summary(useMetricUnits: useMetricUnits)) · \(date)"
    }
}

#Preview {
    let exercise = StrengthExercise(
        name: "Barbell Bench Press",
        muscleGroup: .chest,
        plannedSets: 3,
        plannedReps: 8
    )
    return StrengthExerciseCard(
        exercise: exercise,
        latestRecord: StrengthRecord(liftKey: exercise.liftKey, value: 185, metric: .weight, measurement: .average),
        onRecord: {},
        onMoveToDay: { _ in },
        onToggleOffloaded: {},
        onDelete: {}
    )
    .modelContainer(ModelContainerFactory.makePreviewContainer())
    .padding()
}
