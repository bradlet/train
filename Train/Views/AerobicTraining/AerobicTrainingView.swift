//
//  AerobicTrainingView.swift
//  Train
//
//  Cardio → Plan (formerly the Training tab, #12). Hosted by `CardioView`,
//  which owns the navigation bar.
//  Shows a monthly calendar with exercise dots, a weekly calendar with
//  planned exercises, mileage stats, and sheets for adding/recording.
//

import SwiftUI
import SwiftData

/// The aerobic training tab displaying a monthly overview and weekly exercise plan.
struct AerobicTrainingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.useMetricUnits) private var useMetricUnits
    @Environment(\.weekStartDay) private var weekStartDay
    @Environment(\.planRouter) private var planRouter
    @Query private var allExercises: [Exercise]
    @Query private var plans: [TrainingPlan]
    /// The strength board, only to tell a lift day from a rest day.
    @Query private var strengthCards: [StrengthExercise]
    @Query private var strengthRecords: [StrengthRecord]
    @Query private var strengthOverrides: [StrengthWeekOverride]
    @Query(sort: [SortDescriptor(\FavoriteWorkout.sortOrder), SortDescriptor(\FavoriteWorkout.createdAt)])
    private var favorites: [FavoriteWorkout]

    /// The month displayed in the monthly calendar.
    @State private var selectedMonth: Date = Date()
    /// A date within the currently displayed week (normalized to the user's
    /// configured week start on navigation). Week boundaries always derive
    /// from `weekStart`/`weekEnd` since the environment isn't available here.
    @State private var selectedWeek: Date = Date().startOfDay
    /// The request passed to the schedule exercise sheet (nil = hidden).
    @State private var addExerciseRequest: AddExerciseRequest?
    /// The exercise selected for recording a workout.
    @State private var recordingExercise: Exercise?
    /// The exercise selected for editing its plan (uncompleted).
    @State private var editingExercise: Exercise?
    /// A session being edited for this week only.
    @State private var stagingExercise: Exercise?
    /// A day a session is being added to for this week only.
    @State private var stagingAddRequest: AddExerciseRequest?
    @Environment(\.weekEdit) private var weekEdit
    /// The completed exercise opened in the unified planned + completed editor.
    @State private var detailExercise: Exercise?
    /// Quick-add request (records a workout directly without scheduling first).
    @State private var quickAddRequest: QuickAddRequest?
    /// Navigation request from monthly calendar tap to highlight a day in the weekly view.
    @State private var exerciseNavigationRequest: ExerciseNavigationRequest?
    /// The edge new content slides in from during a weekly swipe transition.
    @State private var weekSlideEdge: Edge = .trailing
    /// The steady plan whose "more miles" sheet is open (#49).
    @State private var mileageNudgePlan: TrainingPlan?

    /// Midnight on the first day of the displayed week per the user's week-start preference.
    private var weekStart: Date {
        selectedWeek.startOfWeek(firstWeekday: weekStartDay)
    }

    /// 23:59:59 on the last day of the displayed week per the user's week-start preference.
    private var weekEnd: Date {
        selectedWeek.endOfWeek(firstWeekday: weekStartDay)
    }

    /// Exercises scheduled within the currently displayed week.
    private var weekExercises: [Exercise] {
        let start = weekStart
        let end = weekEnd
        return allExercises.filter { $0.date >= start && $0.date <= end }
    }

    /// Each displayed day's badge (`DayCompletion.pageBadge`): done once its
    /// cardio is all recorded, rest when it has neither cardio nor lifts.
    private var dayBadges: [Date: DayCompletion.PageBadge] {
        let now = Date()
        let days = selectedWeek.daysInWeek(firstWeekday: weekStartDay)
        guard let first = days.first else { return [:] }
        let weekRecords = StrengthWeek.recordsBySlot(strengthRecords, now: first, firstWeekday: weekStartDay)
        var badges: [Date: DayCompletion.PageBadge] = [:]
        for day in days {
            let cardio = DayCompletion.cardio(weekExercises.filter { $0.date.isSameDay(as: day) })
            let week = StrengthBoardWeek(overrides: strengthOverrides, now: day, firstWeekday: weekStartDay)
            let lifts = DayCompletion.strength(TodayTraining.strength(strengthCards, on: day, week: week), weekRecords: weekRecords)
            if let badge = DayCompletion.pageBadge(own: cardio, other: lifts, date: day, now: now) {
                badges[day.startOfDay] = badge
            }
        }
        return badges
    }

    /// Calendar display items for the monthly overview.
    private var monthCalendarItems: [any CalendarDisplayable] {
        let start = selectedMonth.startOfMonth
        let end = selectedMonth.endOfMonth
        return allExercises.filter { $0.date >= start && $0.date <= end }
    }

    /// Sum of planned exercise distances for the current week, excluding
    /// exercises opted out of mileage totals.
    private var plannedMiles: Double {
        WeekMileage.planned(weekExercises)
    }

    /// Sum of recorded (actual) distances for the current week, excluding
    /// exercises opted out of mileage totals.
    private var completedMiles: Double {
        WeekMileage.completed(weekExercises)
    }

    /// Sum of planned exercise distances for the current week, including
    /// exercises opted out of mileage totals.
    private var allPlannedMiles: Double {
        WeekMileage.planned(weekExercises, includeNonTracked: true)
    }

    /// Sum of recorded (actual) distances for the current week, including
    /// exercises opted out of mileage totals.
    private var allCompletedMiles: Double {
        WeekMileage.completed(weekExercises, includeNonTracked: true)
    }

    /// The days a This Week Only edit can move a session to: today
    /// through the end of this week.
    private var stageDays: ClosedRange<Date> {
        let now = Date()
        let start = now.startOfWeek(firstWeekday: weekStartDay)
        let last = Calendar.current.date(byAdding: .day, value: 6, to: start) ?? now
        return now.startOfDay...max(now.startOfDay, last)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                MonthlyCalendarView(
                    selectedMonth: $selectedMonth,
                    items: monthCalendarItems,
                    onDayTap: handleMonthDayTap
                )
                .padding(.bottom, 8)
                if let plan = PlanApplier.activePlan(for: .cardio, in: plans) {
                    ActivePlanHeader(
                        plan: plan,
                        onViewPlan: plan.presetID.map { id in { planRouter.openLibrary(for: .cardio, presetID: id) } },
                        onPickNext: { planRouter.openLibrary(for: .cardio) },
                        onMoreMiles: SteadyMileageNudge.isOffered(plan, sessions: allExercises, now: Date())
                            ? { mileageNudgePlan = plan } : nil
                    )
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                }
                Divider()
                weekHeader
                Divider()
                WeeklyCalendarView(
                    days: selectedWeek.daysInWeek(firstWeekday: weekStartDay),
                    exercises: weekExercises,
                    dayBadges: dayBadges,
                    onAdd: { date in
                        if weekEdit.isOn {
                            stagingAddRequest = AddExerciseRequest(date: date)
                        } else {
                            addExerciseRequest = AddExerciseRequest(date: date)
                        }
                    },
                    onQuickAdd: { date in
                        quickAddRequest = QuickAddRequest(date: date)
                    },
                    onRecord: { exercise in
                        recordingExercise = exercise
                    },
                    onEdit: { exercise in
                        // This Week Only: an editable session opens
                        // the staged editor; anything else waits.
                        if weekEdit.isOn {
                            let now = Date()
                            let weekStart = now.startOfWeek(firstWeekday: weekStartDay)
                            if !WeekEditMenu.isLocked(day: exercise.date, isRecorded: exercise.isCompleted, now: now, weekStart: weekStart) {
                                stagingExercise = exercise
                            }
                            return
                        }
                        // Completed exercises open the unified planned +
                        // completed editor; planned-only ones open the
                        // plan editor.
                        if exercise.isCompleted {
                            detailExercise = exercise
                        } else {
                            editingExercise = exercise
                        }
                    },
                    navigationRequest: exerciseNavigationRequest
                )
                .id(selectedWeek)
                .transition(.push(from: weekSlideEdge))
                .environment(\.planCalendars, plans.liveCalendars)
                .weekEditOutline(weekEdit.isOn)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            WeekEditBar()
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                WeekEditToggle()
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    planRouter.openLibrary(for: .cardio)
                } label: {
                    Label("Training Plans", systemImage: "list.bullet.clipboard")
                }
                .accessibilityIdentifier("cardio.plans")
            }
        }
        // A day opened from Home's week strip (#19) shows its week.
        .onChange(of: planRouter.cardioDay, initial: true) { _, day in
            guard let day else { return }
            selectedWeek = day.startOfDay
            selectedMonth = day
            planRouter.cardioDay = nil
        }
        .sheet(item: $mileageNudgePlan) { plan in
            SteadyMileageNudgeSheet(plan: plan, sessions: allExercises)
        }
        .sheet(item: $addExerciseRequest) { request in
            AddExerciseSheet(exercise: nil, defaultDate: request.date, favorites: favorites)
                .onDisappear {
                    // After scheduling, navigate to and highlight the day so the
                    // user sees their new exercise in the weekly view.
                    exerciseNavigationRequest = ExerciseNavigationRequest(targetDate: request.date)
                }
        }
        .sheet(item: $recordingExercise) { exercise in
            RecordWorkoutSheet(exercise: exercise, defaultDate: exercise.date)
        }
        .sheet(item: $editingExercise) { exercise in
            AddExerciseSheet(exercise: exercise, defaultDate: exercise.date)
        }
        .sheet(item: $stagingAddRequest) { request in
            AddExerciseSheet(
                exercise: nil, defaultDate: request.date, favorites: favorites,
                stageDays: stageDays,
                onStageNew: { addition in weekEdit.stage { $0.addSession(addition) } }
            )
        }
        .sheet(item: $stagingExercise) { exercise in
            AddExerciseSheet(
                exercise: exercise, defaultDate: exercise.date,
                onStageThisWeek: { change in weekEdit.stage { $0.editSession(change) } },
                staged: weekEdit.draft?.change(forSession: exercise.id),
                stageDays: stageDays
            )
        }
        .sheet(item: $detailExercise) { exercise in
            WorkoutDetailSheet(exercise: exercise)
        }
        .sheet(item: $quickAddRequest) { request in
            RecordWorkoutSheet(exercise: nil, defaultDate: request.date, favorites: favorites)
        }
        .onChange(of: exerciseNavigationRequest) { _, newValue in
            guard let request = newValue else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(2.5))
                if exerciseNavigationRequest?.id == request.id {
                    withAnimation(.easeInOut(duration: 0.4)) {
                        exerciseNavigationRequest = nil
                    }
                }
            }
        }
    
    }

    // MARK: - Month Calendar Navigation

    /// Navigates the weekly view to the week containing the tapped day.
    /// Days with existing items get highlighted; empty days open the schedule sheet.
    private func handleMonthDayTap(_ day: Date) {
        withAnimation {
            selectedWeek = day.startOfWeek(firstWeekday: weekStartDay)
        }
        if !day.isSameMonth(as: selectedMonth) {
            selectedMonth = day.startOfMonth
        }

        let hasItems = monthCalendarItems.contains {
            Calendar.current.isDate($0.displayDate, inSameDayAs: day)
        }
        if hasItems {
            exerciseNavigationRequest = ExerciseNavigationRequest(targetDate: day)
        } else {
            addExerciseRequest = AddExerciseRequest(date: day)
        }
    }

    /// Header showing week navigation and the Training / All mileage rings.
    private var weekHeader: some View {
        VStack(spacing: 8) {
            // Week navigation
            HStack {
                Button { changeWeek(by: -1) } label: {
                    Image(systemName: "chevron.left")
                }
                Spacer()
                Text(weekLabel)
                    .font(.subheadline.bold())
                Spacer()
                Button { changeWeek(by: 1) } label: {
                    Image(systemName: "chevron.right")
                }
            }
            // Week rings: training mileage, then every cardio mile.
            HStack(spacing: 24) {
                WeekMileageRing(
                    label: "Training",
                    completedMiles: completedMiles,
                    plannedMiles: plannedMiles,
                    metric: useMetricUnits
                )
                .accessibilityIdentifier("cardio.ring.training")
                WeekMileageRing(
                    label: "All mileage",
                    completedMiles: allCompletedMiles,
                    plannedMiles: allPlannedMiles,
                    metric: useMetricUnits
                )
                .accessibilityIdentifier("cardio.ring.all")
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    let horizontal = value.translation.width
                    let vertical = value.translation.height
                    guard abs(horizontal) > abs(vertical),
                          abs(horizontal) > 50 else { return }
                    if horizontal < 0 {
                        weekSlideEdge = .trailing
                        withAnimation(.easeInOut(duration: 0.25)) {
                            changeWeek(by: 1)
                        }
                    } else {
                        weekSlideEdge = .leading
                        withAnimation(.easeInOut(duration: 0.25)) {
                            changeWeek(by: -1)
                        }
                    }
                }
        )
    }

    /// Formatted label for the current week, e.g. "Apr 7 - Apr 13, 2026".
    private var weekLabel: String {
        let start = weekStart
        let end = Calendar.current.date(byAdding: .day, value: 6, to: start) ?? start
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        let endFormatter = DateFormatter()
        endFormatter.dateFormat = "MMM d, yyyy"
        return "\(formatter.string(from: start)) - \(endFormatter.string(from: end))"
    }

    /// Navigates forward or backward by one week.
    private func changeWeek(by weeks: Int) {
        if let newWeek = Calendar.current.date(byAdding: .weekOfYear, value: weeks, to: weekStart) {
            selectedWeek = newWeek.startOfWeek(firstWeekday: weekStartDay)
        }
    }
}

// MARK: - Sheet Requests

/// Identifiable wrapper for the add-exercise sheet presentation.
private struct AddExerciseRequest: Identifiable {
    let id = UUID()
    let date: Date
}

/// Identifiable wrapper for the quick-add sheet presentation.
private struct QuickAddRequest: Identifiable {
    let id = UUID()
    let date: Date
}

#Preview {
    NavigationStack { AerobicTrainingView() }
        .modelContainer(ModelContainerFactory.makePreviewContainer())
}
