//
//  StrengthDayColumn.swift
//  Train
//
//  One day's kanban column: the active exercise plan on top and the
//  "offloaded" holding section below. Both sections accept card drops —
//  dropping on a card inserts before it, dropping on empty section space
//  appends at the end. Order within each section matters and is preserved.
//

import SwiftUI
import SwiftData

/// A single day's column in the strength kanban board.
struct StrengthDayColumn: View {
    /// Day-of-week for this column (Sunday=0 ... Saturday=6).
    let dayIndex: Int
    /// All strength exercises (the column filters its own lanes).
    let allExercises: [StrengthExercise]
    /// This week's placements: where moved and skipped cards sit.
    var boardWeek: StrengthBoardWeek = .template
    /// Whether This Week Only is on: the lane hides its template tools
    /// (copy, log, add, placement warnings).
    var isEditingWeek: Bool = false
    /// Lifts staged for this lane this week only, shown as dashed rows.
    var pendingAdditions: [CardAddition] = []
    /// Takes back a staged addition.
    var onRemoveAddition: (UUID) -> Void = { _ in }
    /// Whether This Week Only can add to this day (today or later).
    var canAddThisWeek: Bool = false
    /// The latest record per lift key (see
    /// `StrengthLiftRegistry.latestByLiftKey`), for each card's summary.
    let latestRecords: [String: StrengthRecord]
    /// The drag across the board (`BoardDrag`): lone cards then hint that
    /// holding on them makes a superset, and the other section that a drop
    /// moves the card there.
    let drag: BoardDrag
    /// This week's latest record per card (see `StrengthWeek.recordsBySlot`),
    /// for each card's ✓.
    var weekRecords: [UUID: StrengthRecord] = [:]
    /// Each group card's member (#24, `GroupRotation.assignments`).
    var assignments: [UUID: GroupAssignment] = [:]
    /// What each card records in (`StrengthLiftRegistry.cardMetrics`), so
    /// time and distance cards don't show sets × reps.
    var metrics: [UUID: LiftMetric] = [:]
    /// Opens the group editor for a card.
    /// This lane's placement conflict, if any (#25).
    var conflict: String? = nil
    /// This day's done / rest badge, shown in the Plan header (`DayCompletion.pageBadge`).
    var dayBadge: DayCompletion.PageBadge? = nil
    /// Opens "Arrange my week".
    var onArrange: () -> Void = {}
    /// Dismisses this lane's badge for the week.
    var onDismissConflict: () -> Void = {}
    var onGroup: ((StrengthExercise) -> Void)? = nil
    /// Opens a card's history.
    var onHistory: ((StrengthExercise) -> Void)? = nil
    /// Replaces a plan card's lift or group.
    var onReplace: ((StrengthExercise) -> Void)? = nil
    /// Copies this day's active plan onto another day (#18).
    var onCopyDay: ((Int) -> Void)? = nil
    /// Each card's target and nudge (#20).
    var targets: [UUID: CardTarget] = [:]
    /// Accepts a card's nudge.
    var onAcceptNudge: ((StrengthExercise, Double) -> Void)? = nil
    /// Snoozes a card's nudge.
    var onSnoozeNudge: ((StrengthExercise) -> Void)? = nil
    /// Called when the user taps a card to record a weight entry.
    let onRecord: (StrengthExercise) -> Void
    /// Called when the user taps the add button to open the exercise library.
    let onAddExercise: () -> Void
    /// Called to log the lane's active lifts in one sheet.
    let onLogDay: () -> Void
    /// The lane's "Done as planned" button (#26), or `nil` to hide it.
    var asPlanned: AsPlannedAction? = nil
    /// Breaks the link between two neighbouring cards of a superset.
    var onUnlink: ((StrengthExercise, StrengthExercise) -> Void)? = nil
    /// A card (by id) dropped onto a lone card after holding over it:
    /// offers to make the two a superset.
    var onSupersetDrop: ((UUID, StrengthExercise) -> Void)? = nil

    /// The lone card a drag is held over, once held long enough to offer a
    /// superset on drop.
    @State private var supersetTarget: UUID?
    /// Waits out the hold before marking `supersetTarget`.
    @State private var holdTask: Task<Void, Never>?
    /// The section (`true` = Offloaded) a drag is over, for its hint.
    @State private var hoveredSection: Bool?
    /// Clears `hoveredSection` a moment after the drag leaves it, so moving
    /// between a section's cards doesn't flicker its hint.
    @State private var sectionLeaveTask: Task<Void, Never>?
    /// Plan lifts whose phase started and that wait to be added
    /// (`PlanPhaseBoard.waiting`).
    var waitingIDs: Set<UUID> = []
    /// Their badge, e.g. "New in Build".
    var waitingLabel: String? = nil
    /// Adds a waiting plan lift to the day's active lane.
    var onAddFromPlan: ((StrengthExercise) -> Void)? = nil

    /// A one-tap "as planned" log for this lane.
    struct AsPlannedAction {
        /// Button title, e.g. "Done as planned" or "Done as planned · Tue".
        let title: String
        /// Logs every pending card at once.
        let log: () -> Void
        /// Opens the whole-day sheet pre-ticked instead.
        let logWithChanges: () -> Void
    }
    /// Called when a card is dropped: move `id` to this day's section
    /// (`offloaded`), inserting before `target` (nil = append at end).
    let onDrop: (_ id: UUID, _ offloaded: Bool, _ target: StrengthExercise?) -> Void
    /// Called when the user deletes a card.
    let onDelete: (StrengthExercise) -> Void

    /// Exercises in this day's active plan, in board order.
    private var activeExercises: [StrengthExercise] {
        boardWeek.lane(allExercises, day: dayIndex, offloaded: false)
    }

    /// Exercises in this day's offloaded section, in board order.
    private var offloadedExercises: [StrengthExercise] {
        boardWeek.lane(allExercises, day: dayIndex, offloaded: true)
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 12) {
                section(
                    title: "Plan",
                    systemImage: "list.bullet",
                    exercises: activeExercises,
                    offloaded: false,
                    emptyHint: "No exercises planned.\nTap + to add from the library."
                )
                section(
                    title: "Offloaded",
                    systemImage: "tray",
                    exercises: offloadedExercises,
                    offloaded: true,
                    emptyHint: "Drag exercises here to keep them\nhandy without planning them."
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .accessibilityIdentifier("strengthDayColumn.\(dayIndex)")
    }

    /// Starts (or stops) the hold that offers a superset: a drag resting
    /// on a lone card for a moment marks it.
    private func hover(_ card: StrengthExercise, targeted: Bool, lone: Bool) {
        if targeted {
            guard onSupersetDrop != nil, lone, card.id != drag.source else { return }
            holdTask?.cancel()
            holdTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.8))
                guard !Task.isCancelled else { return }
                withAnimation(.snappy) { supersetTarget = card.id }
            }
        } else {
            holdTask?.cancel()
            // SwiftUI reports the drag leaving just before it drops, so
            // the mark lingers a moment for the drop to read it.
            holdTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.3))
                guard !Task.isCancelled, supersetTarget == card.id else { return }
                withAnimation(.snappy) { supersetTarget = nil }
            }
        }
    }

    /// Clears the hold and its mark.
    private func endHold() {
        holdTask?.cancel()
        holdTask = nil
        withAnimation(.snappy) { supersetTarget = nil }
    }

    /// Follows a drag over one of the lane's drop targets in a section
    /// (`offloaded`): keeps the board's drag on and the section's hint lit.
    private func noteDrag(targeted: Bool, offloaded: Bool) {
        drag.note(targeted: targeted)
        sectionLeaveTask?.cancel()
        if targeted {
            if hoveredSection != offloaded { withAnimation(.snappy) { hoveredSection = offloaded } }
        } else {
            sectionLeaveTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.15))
                guard !Task.isCancelled else { return }
                withAnimation(.snappy) { hoveredSection = nil }
            }
        }
    }

    /// Ends the drag on a drop: the hints go.
    private func endDrag() {
        sectionLeaveTask?.cancel()
        hoveredSection = nil
        drag.end()
    }

    /// Whether a section shows that the dragged card can drop into it: it
    /// comes from this day's other section.
    private func showsSectionHint(offloaded: Bool) -> Bool {
        guard let card = drag.dragged(in: allExercises) else { return false }
        return boardWeek.day(of: card) == dayIndex && boardWeek.isOffloaded(card) != offloaded
    }

    /// The lane's one-tap "Done as planned" button; long-press for the
    /// whole-day sheet pre-ticked. Strength only — it never touches cardio.
    private func asPlannedButton(_ action: AsPlannedAction) -> some View {
        Button(action: action.log) {
            Label(action.title, systemImage: "dumbbell.fill")
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(.green)
        .contextMenu {
            Button(action: action.logWithChanges) {
                Label("Log with changes…", systemImage: "slider.horizontal.3")
            }
        }
        .accessibilityIdentifier("strengthDayColumn.logAsPlanned.\(dayIndex)")
    }

    /// Builds one droppable section (active plan or offloaded) of the column.
    private func section(
        title: String,
        systemImage: String,
        exercises: [StrengthExercise],
        offloaded: Bool,
        emptyHint: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(title, systemImage: systemImage)
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                if !offloaded {
                    DayStatusBadge(
                        kind: dayBadge.map(DayStatusBadgeKind.init),
                        doneID: "strengthDayColumn.done.\(dayIndex)",
                        restID: "strengthDayColumn.rest.\(dayIndex)"
                    )
                    .animation(.snappy, value: dayBadge)
                }
                Spacer()
                if !offloaded && !exercises.isEmpty && !isEditingWeek, let onCopyDay {
                    Menu {
                        Section("Copy this day to") {
                            ForEach(0..<7, id: \.self) { day in
                                if day != dayIndex {
                                    Button(Calendar.current.weekdaySymbols[day]) { onCopyDay(day) }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "doc.on.doc")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityLabel("Copy day")
                    .accessibilityIdentifier("strengthDayColumn.copyDay.\(dayIndex)")
                }
                if !offloaded && !exercises.isEmpty && !isEditingWeek {
                    Button(action: onLogDay) {
                        Image(systemName: "checklist")
                            .foregroundStyle(.green)
                    }
                    .accessibilityLabel("Log day")
                    .accessibilityIdentifier("strengthDayColumn.logDay.\(dayIndex)")
                }
                if !offloaded && (!isEditingWeek || canAddThisWeek) {
                    Button(action: onAddExercise) {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(.blue)
                    }
                    .accessibilityLabel("Add exercise")
                    .accessibilityIdentifier("strengthDayColumn.add.\(dayIndex)")
                }
            }
            if !offloaded, let asPlanned {
                asPlannedButton(asPlanned)
            }
            if !offloaded && !isEditingWeek, let conflict {
                ConflictBadge(reason: conflict, onArrange: onArrange, onDismiss: onDismissConflict)
                    .accessibilityIdentifier("strengthDayColumn.conflict.\(dayIndex)")
            }
            if exercises.isEmpty && (offloaded || pendingAdditions.isEmpty) {
                Text(emptyHint)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else if !exercises.isEmpty {
                let brackets = Superset.bracket(in: exercises)
                VStack(spacing: 0) {
                ForEach(Array(exercises.enumerated()), id: \.element.id) { index, exercise in
                    if brackets[exercise.id] == .first {
                        SupersetHeader()
                    }
                    StrengthExerciseCard(
                        exercise: exercise,
                        latestRecord: latestRecords[assignments[exercise.id]?.member.liftKey ?? exercise.liftKey],
                        weekRecord: weekRecords[exercise.id],
                        assignment: assignments[exercise.id],
                        metric: metrics[exercise.id] ?? .weight,
                        onGroup: onGroup.map { handler in { handler(exercise) } },
                        onHistory: onHistory.map { handler in { handler(exercise) } },
                        onReplace: onReplace.map { handler in { handler(exercise) } },
                        target: targets[exercise.id],
                        onAcceptNudge: onAcceptNudge.map { handler in { value in handler(exercise, value) } },
                        onSnoozeNudge: onSnoozeNudge.map { handler in { handler(exercise) } },
                        waitingLabel: waitingIDs.contains(exercise.id) ? waitingLabel : nil,
                        onAddFromPlan: waitingIDs.contains(exercise.id) ? onAddFromPlan.map { handler in { handler(exercise) } } : nil,
                        bracket: brackets[exercise.id],
                        // Only which card is lifted: the hints wait for the
                        // drag to hover the lane (a long press for the menu
                        // builds the payload too, and must show nothing).
                        onDragStart: { drag.lift(exercise.id) },
                        onRecord: { onRecord(exercise) },
                        onDelete: { onDelete(exercise) }
                    )
                    .overlay {
                        if supersetTarget == exercise.id {
                            SupersetDropHint()
                        } else if drag.isDragging, let source = drag.source, source != exercise.id,
                                  onSupersetDrop != nil, brackets[exercise.id] == nil {
                            SupersetCandidateHint()
                        }
                    }
                    // Dropping on a card inserts the dragged card before it;
                    // held over a lone card first, it offers a superset.
                    .dropDestination(for: StrengthExerciseDragItem.self) { items, _ in
                        let offered = supersetTarget == exercise.id
                        endHold()
                        endDrag()
                        guard let item = items.first, item.exerciseID != exercise.id else { return false }
                        if offered, let onSupersetDrop {
                            onSupersetDrop(item.exerciseID, exercise)
                        } else {
                            onDrop(item.exerciseID, offloaded, exercise)
                        }
                        return true
                    } isTargeted: { targeted in
                        noteDrag(targeted: targeted, offloaded: offloaded)
                        hover(exercise, targeted: targeted, lone: brackets[exercise.id] == nil)
                    }
                    if index + 1 < exercises.count {
                        let next = exercises[index + 1]
                        SupersetLinkGap(
                            upper: exercise,
                            lower: next,
                            isLinked: Superset.isLinked(exercise, next, in: exercises),
                            onToggle: offloaded ? nil : onUnlink.map { handler in { handler(exercise, next) } }
                        )
                        // Dropping in the gap inserts before the card below.
                        .dropDestination(for: StrengthExerciseDragItem.self) { items, _ in
                            endDrag()
                            guard let item = items.first, item.exerciseID != next.id else { return false }
                            onDrop(item.exerciseID, offloaded, next)
                            return true
                        } isTargeted: { targeted in
                            noteDrag(targeted: targeted, offloaded: offloaded)
                        }
                        // Its link button may overlap the cards' edges.
                        .zIndex(1)
                    }
                }
                }
            }
            // This Week Only additions land at the end of the lane.
            if !offloaded {
                ForEach(pendingAdditions, id: \.id) { addition in
                    PendingAdditionRow(name: addition.name, detail: addition.planSummary) {
                        withAnimation { onRemoveAddition(addition.id) }
                    }
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(offloaded ? Color.gray.opacity(0.08) : Color.blue.opacity(0.05))
        )
        // Dragged from this day's other section, the card can drop here
        // without asking (Offloaded, or back to the plan).
        .overlay {
            if showsSectionHint(offloaded: offloaded) {
                SectionDropHint(offloaded: offloaded, isTargeted: hoveredSection == offloaded)
            }
        }
        .contentShape(Rectangle())
        // Dropping on the section background appends at the end of the lane.
        .dropDestination(for: StrengthExerciseDragItem.self) { items, _ in
            endDrag()
            guard let item = items.first else { return false }
            onDrop(item.exerciseID, offloaded, nil)
            return true
        } isTargeted: { targeted in
            noteDrag(targeted: targeted, offloaded: offloaded)
        }
    }
}

#Preview {
    StrengthDayColumn(
        dayIndex: 1,
        allExercises: [],
        latestRecords: [:],
        drag: BoardDrag(),
        onRecord: { _ in },
        onAddExercise: {},
        onLogDay: {},
        onDrop: { _, _, _ in },
        onDelete: { _ in }
    )
    .modelContainer(ModelContainerFactory.makePreviewContainer())
}

/// A lane's placement warning (#25): tap for the explanation, Arrange my
/// week, or Dismiss for this week.
private struct ConflictBadge: View {
    let reason: String
    let onArrange: () -> Void
    let onDismiss: () -> Void
    @State private var showOptions = false

    var body: some View {
        Button {
            showOptions = true
        } label: {
            Label(reason, systemImage: "exclamationmark.triangle.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.orange)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .confirmationDialog(reason, isPresented: $showOptions, titleVisibility: .visible) {
            Button("Arrange My Week", action: onArrange)
            Button("Dismiss for This Week", action: onDismiss)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(Self.explanation(reason))
        }
    }

    /// A one-line why for each reason.
    static func explanation(_ reason: String) -> String {
        switch reason {
        case PlacementRules.dayBeforeKey:
            return "Lower-body lifting the day before a key workout leaves your legs tired for it. Move the lift, or the key session."
        case PlacementRules.keyDayLiftFree:
            return "You've chosen to keep key days free of lifting. Change that under Settings → My Training."
        case PlacementRules.tooClose:
            return "Two leg days in a row leave little time to recover. Spread them at least 48 hours apart."
        default:
            return reason
        }
    }
}

// MARK: - Supersets (#54)

/// Heads a superset on the board.
struct SupersetHeader: View {
    var body: some View {
        Label("Superset", systemImage: "link")
            .font(.caption2.bold())
            .foregroundStyle(.tint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 4)
            .accessibilityIdentifier("superset.header")
    }
}

/// The gap between two neighbouring cards. Inside a superset it's tight,
/// with the bracket running through it and a link button that breaks the
/// superset there (`onToggle`; none for offloaded cards). Otherwise it's
/// plain spacing.
struct SupersetLinkGap: View {
    let upper: StrengthExercise
    let lower: StrengthExercise
    let isLinked: Bool
    var onToggle: (() -> Void)? = nil

    var body: some View {
        ZStack(alignment: .leading) {
            if isLinked {
                Rectangle()
                    .fill(.tint)
                    .frame(width: 3)
                    .offset(x: -6)
                    .accessibilityHidden(true)
                if let onToggle {
                    Button(action: onToggle) {
                        Image(systemName: "link")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.tint)
                            .frame(width: 34, height: 20)
                            .background(
                                // Solid, so it sits cleanly over the cards' edges.
                                Capsule().fill(Color(.systemBackground))
                                    .overlay(Capsule().fill(.tint.opacity(0.2)))
                            )
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Break superset")
                    .accessibilityHint("\(upper.name) and \(lower.name)")
                    .accessibilityIdentifier("superset.link.\(upper.name)")
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: isLinked && onToggle != nil ? 6 : 8)
        .contentShape(Rectangle())
    }
}

/// While a card is dragged, marks each card it could make a superset
/// with (one not in a superset yet): hold the drag on it to offer one.
struct SupersetCandidateHint: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .strokeBorder(.tint.opacity(0.6), lineWidth: 1.5)
            .overlay(alignment: .topTrailing) {
                Image(systemName: "link")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.tint)
                    .padding(5)
                    .background(Circle().fill(Color(.systemBackground)))
                    .overlay(Circle().strokeBorder(.tint.opacity(0.6), lineWidth: 1))
                    .offset(x: 6, y: -6)
            }
            .allowsHitTesting(false)
            .transition(.opacity)
            .accessibilityHidden(true)
    }
}

/// Marks the lone card a drag has rested on: dropping here offers a superset.
struct SupersetDropHint: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .strokeBorder(.tint, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            .background(RoundedRectangle(cornerRadius: 10).fill(.tint.opacity(0.08)))
            .overlay(alignment: .bottomTrailing) {
                Label("Drop to superset", systemImage: "link")
                    .font(.caption2.bold())
                    .foregroundStyle(.tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color(.systemBackground)))
                    .padding(8)
            }
            .allowsHitTesting(false)
            .sensoryFeedback(.impact(weight: .medium), trigger: true)
            .accessibilityIdentifier("superset.dropHint")
    }
}
