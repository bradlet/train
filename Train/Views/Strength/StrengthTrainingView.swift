//
//  StrengthTrainingView.swift
//  Train
//
//  Strength → Plan: a kanban-style weekly board. Hosted by `StrengthView`,
//  which owns the navigation bar. One
//  column per day (Sunday-Saturday), swipeable left/right like a project
//  management board. Each column has the day's active plan plus a lower
//  "offloaded" section for exercises kept in mind but out of the week's plan.
//  Exercises are undated slots for lifts; recorded sessions
//  (`StrengthRecord`) belong to the lift and carry dates.
//

import SwiftUI
import SwiftData

/// The strength training tab displaying the weekly kanban board.
struct StrengthTrainingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.weekStartDay) private var weekStartDay
    @Environment(\.useMetricUnits) private var useMetricUnits
    @Environment(\.isLightWeek) private var isLightWeek
    @Environment(\.strengthPlanWeek) private var planWeek
    @Query private var allExercises: [StrengthExercise]
    @Query private var allRecords: [StrengthRecord]
    @Query(sort: \UserMovementGroup.createdAt) private var userGroups: [UserMovementGroup]
    /// Cardio sessions, for run-aware placement (#25).
    @Query private var cardioExercises: [Exercise]
    @Query private var configurations: [AppConfiguration]
    @Query private var lifts: [StrengthLift]
    @Query private var targetChanges: [StrengthTargetChange]
    @Query private var plans: [TrainingPlan]
    @Environment(\.keyDayStrategy) private var keyDayStrategy
    /// Lane badges dismissed this week ("weekStart#day" tokens).
    @AppStorage("placementDismissed") private var dismissedRaw = ""
    /// Whether the Arrange sheet is shown.
    @State private var showArrange = false
    /// Whether the Movement Groups screen is shown.
    @State private var showMovementGroups = false
    /// Undo state for the last arrangement.
    @State private var arrangeUndo: [UUID: Int]?

    /// The day column currently shown (Sunday=0 ... Saturday=6).
    @State private var selectedDay: Int = Date().weekdayIndex
    /// Whether the exercise library sheet is presented.
    @State private var showLibrary = false
    /// The weekday lane being logged in the whole-day sheet (nil = hidden).
    @State private var loggingDay: LogStrengthDayRequest?
    /// The last one-tap "as planned" log, while its toast shows.
    @State private var plannedLog: PlannedDayLogResult?
    /// The card a session is being recorded from (nil = sheet hidden).
    @State private var recordingExercise: StrengthExercise?
    /// The group editor, for "Edit Group" / "Make This a Group" (#24).
    @State private var groupEdit: SlotGroupEdit?
    /// The plan card whose lift is being replaced.
    @State private var replacingCard: StrengthExercise?
    /// A card's history, pushed from its context menu (#16).
    @State private var historyRoute: StrengthProgressRoute?
    @Environment(\.planRouter) private var planRouter
    /// A copy confirmation (#18).
    @State private var notice: String?
    /// The "New best" banner after a save beats a lift's best.
    @State private var newBest: NewBestAnnouncement?

    var body: some View {
        let latestRecords = StrengthLiftRegistry.latestByLiftKey(allRecords)
        let weekRecords = StrengthWeek.recordsBySlot(allRecords, now: Date(), firstWeekday: weekStartDay)
        let groups = movementGroups
        let assignments = GroupRotation.assignments(
            slots: allExercises, groups: groups, records: allRecords, now: Date(), firstWeekday: weekStartDay
        )
        let cardio = PlacementRules.cardioClasses(cardioExercises, weekContaining: Date(), firstWeekday: weekStartDay)
        let conflicts = visibleConflicts(groups: groups, cardio: cardio)
        let targets = cardTargets(groups: groups)
        let metrics = StrengthLiftRegistry.cardMetrics(allExercises, members: assignments.mapValues(\.member), lifts: lifts)
        VStack(spacing: 0) {
            if let plan = PlanApplier.activePlan(for: .strength, in: plans) {
                ActivePlanHeader(
                    plan: plan,
                    onViewPlan: plan.presetID.map { id in { planRouter.openLibrary(for: .strength, presetID: id) } },
                    onPickNext: { planRouter.openLibrary(for: .strength) }
                )
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
            }
            dayStrip(cardio: cardio)
            if isLightWeek {
                Label("Light week · targets 90%", systemImage: "leaf.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.teal)
                    .padding(.bottom, 4)
                    .accessibilityIdentifier("strength.lightWeekBanner")
            }
            MuscleBalanceStrip(covered: MuscleBalance.covered(
                allExercises, groups: groups, library: MuscleBalance.bundledLibraryByID
            ))
            Divider()
            TabView(selection: $selectedDay) {
                ForEach(0..<7, id: \.self) { dayIndex in
                    StrengthDayColumn(
                        dayIndex: dayIndex,
                        allExercises: allExercises,
                        latestRecords: latestRecords,
                        weekRecords: weekRecords,
                        assignments: assignments,
                        metrics: metrics,
                        conflict: conflicts[dayIndex],
                        onArrange: { showArrange = true },
                        onDismissConflict: {
                            dismissedRaw = PlacementDismissals.dismiss(
                                day: dayIndex, in: dismissedRaw, now: Date(), firstWeekday: weekStartDay
                            )
                        },
                        onGroup: { slot in groupEdit = SlotGroupEdit(slot: slot, groups: groups) },
                        onHistory: { slot in
                            historyRoute = slot.groupID.map(StrengthProgressRoute.group) ?? .lift(slot.liftKey)
                        },
                        onDuplicate: { slot, day in copy([slot], toDay: day) },
                        onReplace: { replacingCard = $0 },
                        onCopyDay: { day in
                            copy(StrengthBoardPlanner.lane(allExercises, day: dayIndex, offloaded: false), toDay: day)
                        },
                        targets: targets,
                        onAcceptNudge: { slot, value in
                            let metric = targets[slot.id]?.metric ?? .weight
                            withAnimation { StrengthTargetEditor.setTarget(value, on: slot, metric: metric, in: modelContext) }
                        },
                        onSnoozeNudge: { slot in withAnimation { StrengthTargetEditor.snooze(slot) } },
                        onRecord: { recordingExercise = $0 },
                        onAddExercise: { showLibrary = true },
                        onLogDay: {
                            // Dated to that weekday's most recent occurrence,
                            // so earlier days this week can be backfilled.
                            loggingDay = LogStrengthDayRequest(
                                slots: StrengthBoardPlanner.lane(allExercises, day: dayIndex, offloaded: false),
                                date: Date().mostRecent(weekdayIndex: dayIndex)
                            )
                        },
                        asPlanned: asPlannedAction(for: dayIndex),
                        onDrop: { id, offloaded, target in
                            handleDrop(id: id, day: dayIndex, offloaded: offloaded, target: target)
                        },
                        onMoveToDay: { exercise, day in
                            moveToDay(exercise, day: day)
                        },
                        onDelete: { exercise in
                            withAnimation { modelContext.delete(exercise) }
                        }
                    )
                    .tag(dayIndex)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showLibrary = true
                } label: {
                    Label("Exercise Library", systemImage: "books.vertical")
                }
                .accessibilityIdentifier("strength.libraryButton")
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        planRouter.openLibrary(for: .strength)
                    } label: {
                        Label("Training Plans", systemImage: "list.bullet.clipboard")
                    }
                    .accessibilityIdentifier("strength.plans")
                    Button {
                        showArrange = true
                    } label: {
                        Label("Arrange My Week", systemImage: "calendar.badge.clock")
                    }
                    .accessibilityIdentifier("strength.arrangeWeek")
                    Button {
                        showMovementGroups = true
                    } label: {
                        Label("Movement Groups", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .accessibilityIdentifier("strength.movementGroups")
                    Button {
                        toggleLightWeek()
                    } label: {
                        Label(isLightWeek ? "End Light Week" : "Take a Light Week", systemImage: "leaf")
                    }
                    .accessibilityIdentifier("strength.lightWeek")
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
                .accessibilityIdentifier("strength.moreMenu")
            }
        }
        .sheet(isPresented: $showMovementGroups) {
            MovementGroupsView()
        }
        .sheet(isPresented: $showArrange) {
            ArrangeWeekSheet(
                cards: allExercises,
                exercises: cardioExercises,
                groups: movementGroups,
                pinned: configurations.first?.pinnedWeekdays ?? [],
                strategy: keyDayStrategy,
                onStrategyChange: { configurations.first?.keyDayStrategy = $0 },
                onApply: { proposal in
                    withAnimation { arrangeUndo = WeekArranger.apply(proposal, to: allExercises) }
                }
            )
        }
        .overlay(alignment: .bottom) {
            if arrangeUndo != nil {
                HStack(spacing: 12) {
                    Label("Week arranged", systemImage: "calendar.badge.checkmark")
                        .font(.subheadline.weight(.semibold))
                    Button("Undo") {
                        if let previous = arrangeUndo {
                            withAnimation { WeekArranger.undo(previous, cards: allExercises) }
                        }
                        arrangeUndo = nil
                    }
                    .font(.subheadline.weight(.semibold))
                    .accessibilityIdentifier("arrange.undo")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.regularMaterial, in: Capsule())
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task {
                    try? await Task.sleep(for: .seconds(6))
                    arrangeUndo = nil
                }
            }
        }
        .sheet(isPresented: $showLibrary) {
            ExerciseLibrarySheet(
                provider: .withUserLibrary(container: modelContext.container),
                onSelect: { entry, plan in addFromLibrary(entry, plan: plan) },
                onSelectGroup: { group, plan in addGroup(group, plan: plan) }
            )
        }
        .sheet(item: $replacingCard) { card in
            ExerciseLibrarySheet(
                provider: .withUserLibrary(container: modelContext.container),
                onSelect: { entry, _ in replace(card, with: .lift(entry)) },
                onSelectGroup: { group, _ in replace(card, with: .group(group)) },
                replacing: card
            )
        }
        .sheet(item: $groupEdit) { edit in
            MovementGroupEditorSheet(
                group: edit.group,
                title: edit.slot.isGroup ? "Edit Group" : "Make a Group",
                provider: .withUserLibrary(container: modelContext.container)
            ) { group in
                if edit.slot.isGroup {
                    MovementGroupStore.save(group, in: modelContext)
                } else {
                    MovementGroupStore.assign(group, to: edit.slot, in: modelContext)
                }
            }
        }
        .sheet(item: $recordingExercise) { exercise in
            RecordStrengthSheet(slot: exercise) { newBest = NewBestAnnouncement(liftNames: $0) }
        }
        .sheet(item: $loggingDay) { request in
            LogStrengthDaySheet(
                slots: request.slots,
                date: request.date,
                startTicked: request.startTicked
            ) { newBest = NewBestAnnouncement(liftNames: $0) }
        }
        .navigationDestination(item: $historyRoute) { route in
            StrengthProgressDestination(route: route)
        }
        .transientNotice($notice)
        .onChange(of: planRouter.strengthWeekday, initial: true) { _, weekday in
            guard let weekday else { return }
            selectedDay = weekday
            planRouter.strengthWeekday = nil
        }
        .newBestBanner($newBest)
        .plannedLogToast($plannedLog, onUndo: undoPlannedLog, onAdjust: adjustPlannedLog)
    }

    // MARK: - Done as planned (#26)

    /// The lane's "Done as planned" button, or `nil` to hide it: a day
    /// still to come this week, or nothing left to log that day.
    private func asPlannedAction(for dayIndex: Int) -> StrengthDayColumn.AsPlannedAction? {
        let now = Date()
        guard let date = PlannedDayLogger.logDate(forLane: dayIndex, now: now, firstWeekday: weekStartDay) else {
            return nil
        }
        let lane = StrengthBoardPlanner.lane(allExercises, day: dayIndex, offloaded: false)
        guard !PlannedDayLogger.pending(lane, on: date, records: allRecords).isEmpty else { return nil }
        let isToday = Calendar.current.isDate(date, inSameDayAs: now)
        return StrengthDayColumn.AsPlannedAction(
            title: isToday ? "Done as planned" : "Done as planned · \(Calendar.current.shortWeekdaySymbols[dayIndex])",
            log: {
                guard let result = PlannedDayLogger.log(lane, on: date, in: modelContext, firstWeekday: weekStartDay, isLightWeek: isLightWeek, useMetricUnits: useMetricUnits, planWeek: planWeek) else { return }
                plannedLog = result
                if !result.newBests.isEmpty { newBest = NewBestAnnouncement(liftNames: result.newBests) }
            },
            logWithChanges: {
                loggingDay = LogStrengthDayRequest(
                    slots: PlannedDayLogger.pending(lane, on: date, records: allRecords),
                    date: date,
                    startTicked: true
                )
            }
        )
    }

    /// Removes the records a one-tap log wrote.
    private func undoPlannedLog(_ result: PlannedDayLogResult) {
        withAnimation { PlannedDayLogger.undo(result, in: modelContext) }
    }

    /// Swaps a one-tap log for the whole-day sheet, pre-ticked with the
    /// same values, so one lift can be nudged or unticked.
    private func adjustPlannedLog(_ result: PlannedDayLogResult) {
        PlannedDayLogger.undo(result, in: modelContext)
        loggingDay = LogStrengthDayRequest(
            slots: result.slotIDs.compactMap { id in allExercises.first { $0.id == id } },
            date: result.date,
            startTicked: true
        )
    }

    // MARK: - Day Strip

    /// Tappable Sun-Sat chips above the board. Each chip is also a drop
    /// target, so a card can be dragged onto a chip to move it to that day,
    /// and shows that day's cardio (⚡ key, • easy) so strength is planned
    /// around the runs (#25).
    private func dayStrip(cardio: [CardioDayClass]) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { dayIndex in
                dayChip(dayIndex, cardio: cardio[dayIndex])
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    /// One day chip with the short weekday name and planned-exercise count.
    private func dayChip(_ dayIndex: Int, cardio: CardioDayClass) -> some View {
        let isSelected = selectedDay == dayIndex
        let isToday = Date().weekdayIndex == dayIndex
        let count = StrengthBoardPlanner.lane(allExercises, day: dayIndex, offloaded: false).count
        return Button {
            withAnimation { selectedDay = dayIndex }
        } label: {
            VStack(spacing: 2) {
                Text(Calendar.current.shortWeekdaySymbols[dayIndex])
                    .font(.caption.bold())
                Text("\(count)")
                    .font(.caption2)
                    .foregroundStyle(isSelected ? .white.opacity(0.8) : .secondary)
                Text(cardio.marker.isEmpty ? " " : cardio.marker)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(cardio == .key ? Color.orange : (isSelected ? Color.white.opacity(0.8) : Color.secondary))
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .topTrailing) {
                if isPinned(dayIndex) {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 8))
                        .foregroundStyle(isSelected ? .white : .secondary)
                        .padding(3)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.blue : (isToday ? Color.blue.opacity(0.12) : Color.gray.opacity(0.08)))
            )
            .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("strength.dayChip.\(dayIndex)")
        .accessibilityValue(cardio == .key ? "Key workout day" : cardio == .easy ? "Easy cardio" : "")
        .contextMenu {
            Button {
                togglePin(dayIndex)
            } label: {
                Label(
                    isPinned(dayIndex)
                        ? "Unpin \(Calendar.current.weekdaySymbols[dayIndex])"
                        : "Pin \(Calendar.current.weekdaySymbols[dayIndex])'s Plan",
                    systemImage: isPinned(dayIndex) ? "pin.slash" : "pin"
                )
            }
        }
        // Dragging a card onto a chip moves it to the end of that day's plan.
        // The board deliberately stays on the day the user is viewing — the
        // chip's count updating is the confirmation that the move landed.
        .dropDestination(for: StrengthExerciseDragItem.self) { items, _ in
            guard let item = items.first else { return false }
            handleDrop(id: item.exerciseID, day: dayIndex, offloaded: false, target: nil)
            return true
        }
    }

    // MARK: - Board Mutations

    /// Adds a library entry to the end of the selected day's active plan,
    /// carrying the sets × reps plan drafted in the library sheet, and makes
    /// sure its lift exists with the entry's primary metric.
    private func addFromLibrary(_ entry: LibraryExercise, plan: StrengthPlanDraft) {
        let exercise = StrengthExercise(
            name: entry.name,
            libraryExerciseID: entry.id,
            muscleGroup: entry.muscleGroup,
            weekdayIndex: selectedDay,
            sortOrder: StrengthBoardPlanner.nextSortOrder(allExercises, day: selectedDay, offloaded: false),
            plannedSets: plan.plannedSets,
            plannedReps: plan.plannedReps
        )
        withAnimation {
            modelContext.insert(exercise)
            StrengthLiftRegistry.findOrCreate(for: exercise, metric: entry.primaryMetric, in: modelContext)
        }
    }

    // MARK: - Targets (#20)

    /// Each single-lift card's target this week and its nudge.
    private func cardTargets(groups: [String: MovementGroup]) -> [UUID: CardTarget] {
        var result: [UUID: CardTarget] = [:]
        for card in allExercises where card.targetValue != nil {
            let lift = StrengthLiftRegistry.lift(forKey: card.liftKey, in: lifts)
            let lower = PlacementRules.isLowerBody(card, groups: groups, library: MuscleBalance.bundledLibraryByID)
            result[card.id] = StrengthTargets.cardTarget(
                card, lift: lift, records: allRecords, changes: targetChanges, lowerBody: lower,
                isLightWeek: isLightWeek, useMetricUnits: useMetricUnits, now: Date(), planWeek: planWeek
            )
        }
        return result
    }

    /// Starts or ends this week's one-off light week.
    private func toggleLightWeek() {
        guard let config = configurations.first else { return }
        config.lightWeekStart = isLightWeek ? nil : Date().startOfWeek(firstWeekday: weekStartDay)
    }

    // MARK: - Placement (#25)

    /// Lane conflicts not dismissed this week.
    private func visibleConflicts(groups: [String: MovementGroup], cardio: [CardioDayClass]) -> [Int: String] {
        let loads = PlacementRules.laneLoads(allExercises, groups: groups, library: MuscleBalance.bundledLibraryByID)
        return PlacementRules.conflicts(loads, cardio: cardio, strategy: keyDayStrategy).filter { day, _ in
            !PlacementDismissals.isDismissed(day: day, in: dismissedRaw, now: Date(), firstWeekday: weekStartDay)
        }
    }

    /// Whether Arrange leaves a weekday's lane in place.
    private func isPinned(_ day: Int) -> Bool {
        configurations.first?.pinnedWeekdays.contains(day) ?? false
    }

    /// Pins or unpins a weekday's lane.
    private func togglePin(_ day: Int) {
        guard let config = configurations.first else { return }
        var pinned = config.pinnedWeekdays
        if pinned.contains(day) { pinned.remove(day) } else { pinned.insert(day) }
        config.pinnedWeekdays = pinned
    }

    /// Copies cards onto another day, leaving the board on the current
    /// day (like a move), and confirms with a notice.
    private func copy(_ cards: [StrengthExercise], toDay day: Int) {
        let outcome = withAnimation {
            StrengthBoardCopier.copy(cards, toDay: day, all: allExercises, in: modelContext)
        }
        notice = StrengthBoardCopier.message(outcome, dayName: Calendar.current.weekdaySymbols[day])
    }

    /// Every movement group, built-in and the athlete's, by id.
    private var movementGroups: [String: MovementGroup] {
        StrengthSlotResolver.byID(StrengthSlotResolver.orderedGroups(rows: userGroups))
    }

    /// Adds a movement group to the end of the selected day's active plan.
    /// Member lifts are created when first recorded.
    /// Swaps a plan card's lift or group, keeping its place in the plan,
    /// and says what happened.
    private func replace(_ card: StrengthExercise, with replacement: PlanReplacement) {
        guard let planWeek, let plan = plans.first(where: { $0.id == planWeek.planID }) else { return }
        let oldName = card.name
        let result = withAnimation {
            PlanCardReplacer.replace(card, with: replacement, plan: plan, planWeek: planWeek,
                                     board: allExercises, useMetricUnits: useMetricUnits, in: modelContext)
        }
        switch result {
        case .replaced:
            notice = "\(replacement.name) replaces \(oldName). Same sets × reps and progression."
        case .unchanged:
            break
        case .alreadyInLane(let day, let name):
            notice = "\(name) is already on \(Calendar.current.weekdaySymbols[day])."
        }
    }

    private func addGroup(_ group: MovementGroup, plan: StrengthPlanDraft) {
        let exercise = StrengthExercise(
            name: group.name,
            muscleGroup: group.muscleGroup,
            weekdayIndex: selectedDay,
            sortOrder: StrengthBoardPlanner.nextSortOrder(allExercises, day: selectedDay, offloaded: false),
            plannedSets: plan.plannedSets,
            plannedReps: plan.plannedReps,
            groupID: group.id
        )
        withAnimation { modelContext.insert(exercise) }
    }

    /// Resolves a dropped card ID and moves it via the board planner.
    private func handleDrop(id: UUID, day: Int, offloaded: Bool, target: StrengthExercise?) {
        guard let moving = allExercises.first(where: { $0.id == id }) else { return }
        withAnimation {
            StrengthBoardPlanner.move(moving, toDay: day, offloaded: offloaded, before: target, in: allExercises)
        }
    }

    /// Context-menu move: appends the exercise to the target day's active plan.
    /// Like a drag onto a day chip, this leaves the board on the current day
    /// rather than following the exercise.
    private func moveToDay(_ exercise: StrengthExercise, day: Int) {
        withAnimation {
            StrengthBoardPlanner.move(exercise, toDay: day, offloaded: false, before: nil, in: allExercises)
        }
    }
}

#Preview {
    NavigationStack { StrengthTrainingView() }
        .modelContainer(ModelContainerFactory.makePreviewContainer())
}


/// A request to edit a card's group: its group, or a new one seeded from a
/// single-lift card ("Make This a Group").
struct SlotGroupEdit: Identifiable {
    let id = UUID()
    let slot: StrengthExercise
    let group: MovementGroup

    /// Builds the request from the card and the known groups.
    init(slot: StrengthExercise, groups: [String: MovementGroup]) {
        self.slot = slot
        if let groupID = slot.groupID, let existing = groups[groupID] {
            self.group = existing
        } else {
            let entry = MovementGroupCatalog.bundledLibrary.first { $0.id == slot.libraryExerciseID }
            self.group = MovementGroupDraft.seed(from: slot, entry: entry)
        }
    }
}
