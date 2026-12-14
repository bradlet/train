//
//  ExerciseCardView.swift
//  Train
//
//  Displays a single planned exercise as a compact card.
//  Supports drag-and-drop between day swimlanes, swipe-to-delete, and
//  tap-to-edit (unified workout editor when completed, plan editor otherwise).
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

// MARK: - Drag Transfer Type

/// Custom UTType for exercise drag-and-drop within the app.
extension UTType {
    static let exerciseDragItem = UTType(exportedAs: "com.bradlet.train.exercise")
}

/// Lightweight transferable payload carrying only the exercise's UUID.
struct ExerciseDragItem: Transferable, Codable {
    let exerciseID: UUID

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .exerciseDragItem)
    }
}

// MARK: - Exercise Card

/// A compact card displaying an exercise's name, type icon, distance, and duration.
struct ExerciseCardView: View {
    let exercise: Exercise
    /// Called when the user taps the card to record a workout.
    let onRecord: () -> Void
    /// Called when the user taps to edit the exercise.
    let onEdit: () -> Void
    /// Whether a workout has already been recorded for this exercise.
    var hasRecordedWorkout: Bool = false
    /// Binding to the ID of the exercise currently showing its delete button (shared across all cards).
    @Binding var swipeDeleteActiveID: UUID?
    @Environment(\.useMetricUnits) private var useMetricUnits
    @Environment(\.modelContext) private var modelContext
    @Environment(\.planCalendars) private var planCalendars
    /// This Week Only.
    @Environment(\.weekEdit) private var weekEdit
    @Environment(\.weekStartDay) private var weekStartDay
    @State private var showDeleteConfirmation = false

    /// The running plan this session belongs to (#33), if any.
    private var planCalendar: PlanCalendar? {
        exercise.planID.flatMap { planCalendars[$0] }
    }

    /// The day the plan laid this session on, when it sits somewhere else.
    private var planDayIfMoved: Date? {
        guard let planCalendar, let week = exercise.planWeekIndex, let day = exercise.planDayOffset,
              planCalendar.isMoved(date: exercise.date, week: week, dayOffset: day) else { return nil }
        return planCalendar.expectedDate(week: week, dayOffset: day)
    }

    /// Whether this card is currently in delete mode (red X visible).
    private var isInDeleteMode: Bool {
        swipeDeleteActiveID == exercise.id
    }

    /// Whether this exercise was bulk-created as part of a recurring series.
    private var isSeriesMember: Bool {
        exercise.seriesID != nil
    }

    var body: some View {
        HStack(spacing: 0) {
            cardContent
            if isInDeleteMode {
                deleteButton
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .draggable(ExerciseDragItem(exerciseID: exercise.id))
        .gesture(
            DragGesture(minimumDistance: 15)
                .onEnded { value in
                    // This Week Only skips rather than deletes.
                    guard !weekEdit.isOn else { return }
                    let horizontal = value.translation.width
                    withAnimation(.spring(response: 0.3)) {
                        if horizontal < -60 {
                            swipeDeleteActiveID = exercise.id
                        } else if swipeDeleteActiveID == exercise.id {
                            swipeDeleteActiveID = nil
                        }
                    }
                }
        )
        .onTapGesture {
            // Tap edits what you see: the unified workout editor for
            // completed exercises, the plan editor otherwise. A tap while
            // any card shows its delete button just dismisses that state.
            if swipeDeleteActiveID != nil {
                withAnimation(.spring(response: 0.3)) { swipeDeleteActiveID = nil }
            } else {
                onEdit()
            }
        }
        .contextMenu {
            // This Week Only replaces the whole menu; off, it's the
            // normal menu, untouched.
            if let items = weekMenuItems {
                WeekEditCardMenu(items: items, perform: performWeekEdit)
            } else {
            CardioCardMenu(
                hasRecordedWorkout: hasRecordedWorkout,
                onRecord: onRecord,
                onEdit: onEdit,
                onBackToPlanDay: planDayIfMoved.map { planDay in { withAnimation { exercise.date = planDay } } },
                onDelete: { showDeleteConfirmation = true }
            )
            }
        }
        .confirmationDialog(
            "Delete \(exercise.name)?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            if isSeriesMember {
                Button("Delete This Exercise", role: .destructive) { deleteExercise() }
                Button("Delete This + Future", role: .destructive) { deleteThisAndFutureInSeries() }
            } else {
                Button("Delete", role: .destructive) { deleteExercise() }
            }
            Button("Cancel", role: .cancel) {
                withAnimation(.spring(response: 0.3)) { swipeDeleteActiveID = nil }
            }
        } message: {
            if isSeriesMember {
                Text("This exercise is part of a series. Deleting this and future occurrences preserves completed workouts.")
            } else {
                Text("This will permanently delete the exercise and all associated workout records.")
            }
        }
    }

    /// The main card content (icon, name, metadata, record button). A
    /// recorded exercise reads like a done strength card: a filled green ✓
    /// and the completed distance and duration in green, with the planned
    /// distance and duration as a plain trailing label. Falling short of plan gets no special styling.
    private var cardContent: some View {
        // Read once — `exercise.workout` decodes `workoutData` on each access.
        let workout = hasRecordedWorkout ? exercise.workout : nil
        return HStack(spacing: 8) {
            Image(systemName: exercise.type.systemImage)
                .foregroundStyle(exercise.type.color)
                .font(.caption)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(exercise.name)
                        .font(.caption.bold())
                        .lineLimit(1)
                    if exercise.isOptional { OptionalTag() }
                    if weekEdit.isOn, let staged = weekEdit.draft?.change(forSession: exercise.id) {
                        PendingBadge(text: staged.badge)
                    }
                }
                HStack(spacing: 4) {
                    if let workout {
                        Group {
                            Text(workout.distanceMiles.formattedDistance(metric: useMetricUnits))
                            Text("·")
                            Text(workout.durationSeconds.formattedDuration)
                        }
                        .bold()
                        .foregroundStyle(.green)
                    } else {
                        Text(exercise.distanceMiles.formattedDistance(metric: useMetricUnits))
                        Text("·")
                        Text(exercise.durationSeconds.formattedDuration)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            Spacer()
            if planCalendar != nil {
                if planDayIfMoved != nil {
                    Text("moved")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "list.bullet.clipboard")
                    .foregroundStyle(.secondary)
                    .font(.caption2)
                    .accessibilityLabel(planDayIfMoved == nil ? "Plan session" : "Plan session, moved")
            }
            if isSeriesMember {
                Image(systemName: "repeat")
                    .foregroundStyle(.secondary)
                    .font(.caption2)
            }
            if let workout {
                plannedLabel(for: workout)
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.callout)
                    .accessibilityLabel("Recorded")
            } else {
                Button { onRecord() } label: {
                    Image(systemName: "checkmark.circle")
                        .foregroundStyle(.green)
                        .font(.callout)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(8)
        .background(exercise.type.color.opacity(0.1))
    }

    /// Trailing "plan" label shown on a completed card, before its ✓:
    /// the planned distance and duration, so a session recorded off-plan
    /// still shows what was scheduled.
    private func plannedLabel(for workout: Workout) -> some View {
        let plannedDistance = exercise.distanceMiles.formattedDistance(metric: useMetricUnits)
        let plannedDuration = exercise.durationSeconds.formattedDuration
        let completedDistance = workout.distanceMiles.formattedDistance(metric: useMetricUnits)
        let completedDuration = workout.durationSeconds.formattedDuration
        return VStack(alignment: .trailing, spacing: 0) {
            Text("PLAN")
                .font(.system(size: 8, weight: .medium))
            Text("\(plannedDistance) · \(plannedDuration)")
                .font(.caption2)
                .lineLimit(1)
        }
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .ignore)
        // No identifier: the enclosing swimlane's accessibilityIdentifier
        // overrides descendants, so UI tests match on this label instead.
        .accessibilityLabel(
            "Completed \(completedDistance) in \(completedDuration) of planned \(plannedDistance) in \(plannedDuration)"
        )
    }

    /// Red X delete button revealed by swiping left on the card.
    private var deleteButton: some View {
        Button {
            showDeleteConfirmation = true
        } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.title3)
                .foregroundStyle(.white)
        }
        .frame(width: 44)
        .frame(maxHeight: .infinity)
        .background(Color.red)
    }

    /// Deletes this exercise (its nested workout record goes with it).
    private func deleteExercise() {
        withAnimation {
            modelContext.delete(exercise)
            swipeDeleteActiveID = nil
        }
    }

    /// Deletes this exercise and every later member of its series.
    /// Completed members are preserved by the planner.
    private func deleteThisAndFutureInSeries() {
        guard let seriesID = exercise.seriesID else { return }
        withAnimation {
            ExercisePlanner.deleteSeries(seriesID, scope: .from(exercise.date), in: modelContext)
            swipeDeleteActiveID = nil
        }
    }
}

#Preview {
    let container = ModelContainerFactory.makePreviewContainer()
    let planned = Exercise(
        name: "Morning Run",
        type: .run,
        durationSeconds: 1800,
        distanceMiles: 3.0,
        date: Date()
    )
    // Completed cards below, at and above plan all read the same: a green ✓.
    let completedDistances: [(String, Double)] = [
        ("Below Plan Run", 2.2),
        ("At Plan Run", 3.0),
        ("Above Plan Run", 4.1),
    ]
    let completed = completedDistances.map { name, miles in
        let exercise = Exercise(
            name: name,
            type: .run,
            durationSeconds: 1800,
            distanceMiles: 3.0,
            date: Date()
        )
        exercise.workout = Workout(durationSeconds: 1750, distanceMiles: miles)
        return exercise
    }
    return VStack(spacing: 8) {
        ExerciseCardView(
            exercise: planned,
            onRecord: {},
            onEdit: {},
            swipeDeleteActiveID: .constant(nil)
        )
        ForEach(completed) { exercise in
            ExerciseCardView(
                exercise: exercise,
                onRecord: {},
                onEdit: {},
                hasRecordedWorkout: true,
                swipeDeleteActiveID: .constant(nil)
            )
        }
    }
    .modelContainer(container)
    .padding()
}

// MARK: - This Week Only

extension ExerciseCardView {
    /// The card's This Week Only menu, or `nil` while the lever is off.
    var weekMenuItems: [WeekEditMenuItem]? {
        guard weekEdit.isOn else { return nil }
        let staged = weekEdit.draft?.change(forSession: exercise.id)
        let now = Date()
        return WeekEditMenu.items(
            canEdit: true,
            isSkipStaged: staged?.skip == true,
            hasStagedChange: staged != nil,
            isLocked: WeekEditMenu.isLocked(day: exercise.date, isRecorded: hasRecordedWorkout, now: now,
                                            weekStart: now.startOfWeek(firstWeekday: weekStartDay))
        )
    }

    /// Stages what the This Week Only menu asked for.
    func performWeekEdit(_ item: WeekEditMenuItem) {
        switch item {
        case .editThisWeek: onEdit()
        case .skip: withAnimation { weekEdit.stage { $0.skipSession(exercise.id) } }
        case .unskip: withAnimation { weekEdit.stage { $0.skipSession(exercise.id, false) } }
        case .undoPending: withAnimation { weekEdit.stage { $0.discardSession(exercise.id) } }
        case .alreadyDone: break
        }
    }
}

/// A cardio card's long-press menu: Record, Edit, Back to Plan Day, Delete.
struct CardioCardMenu: View {
    let hasRecordedWorkout: Bool
    let onRecord: () -> Void
    let onEdit: () -> Void
    /// Puts a moved plan session back on its plan day; `nil` when it isn't moved.
    let onBackToPlanDay: (() -> Void)?
    let onDelete: () -> Void

    var body: some View {
        if !hasRecordedWorkout {
            Button { onRecord() } label: {
                Label("Record Workout", systemImage: "checkmark.circle")
            }
        }
        Button { onEdit() } label: {
            Label(hasRecordedWorkout ? "Edit Workout" : "Edit Plan", systemImage: "pencil")
        }
        if !hasRecordedWorkout, let onBackToPlanDay {
            Button {
                onBackToPlanDay()
            } label: {
                Label("Back to Plan Day", systemImage: "arrow.uturn.backward")
            }
        }
        Button(role: .destructive) { onDelete() } label: {
            Label("Delete", systemImage: "trash")
        }
    }
}
