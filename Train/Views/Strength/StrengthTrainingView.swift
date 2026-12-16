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
    /// The week that places phase-scoped plan lifts (`PlanPhaseBoard`).
    @Environment(\.strengthPhaseWeek) private var phaseWeek
    /// This Week Only: the lever and this week's placements.
    @Environment(\.weekEdit) private var weekEdit
    @Environment(\.strengthBoardWeek) private var boardWeek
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
    /// The board's toast: a superset Undo, an Arrange Undo or a short notice.
    @State private var boardToast: BoardToast?
    /// A card dropped onto a lone card after holding there: asks before
    /// making the two a superset.
    @State private var pendingSuperset: PendingSuperset?
    /// A card dropped on another day's chip, waiting for Move or Duplicate.
    @State private var pendingDayDrop: PendingDayDrop?
    /// The drag across the board, for the drop hints.
    @State private var drag = BoardDrag()
    /// The day chip a drag is over.
    @State private var hoveredChip: Int?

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
        let waiting = PlanPhaseBoard.waiting(allExercises, planWeek: phaseWeek)
        let waitingIDs = Set(waiting.map(\.id))
        let badges = dayBadges(weekRecords: weekRecords)
        VStack(spacing: 0) {
            WeekEditBar()
            if let plan = PlanApplier.activePlan(for: .strength, in: plans) {
                ActivePlanHeader(
                    plan: plan,
                    onViewPlan: plan.presetID.map { id in { planRouter.openLibrary(for: .strength, presetID: id) } },
                    onPickNext: { planRouter.openLibrary(for: .strength) }
                )
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
            }
            dayStrip(cardio: cardio, waiting: waiting, badges: badges)
            if let message = PlanPhaseBoard.waitingMessage(count: waiting.count, planWeek: phaseWeek) {
                PlanPhaseWaitingBanner(
                    message: message,
                    showsReview: waiting.contains { $0.weekdayIndex != selectedDay },
                    onAddAll: { addFromPlan(waiting) },
                    onReview: {
                        if let day = waiting.first(where: { $0.weekdayIndex >= selectedDay })?.weekdayIndex ?? waiting.first?.weekdayIndex {
                            withAnimation { selectedDay = day }
                        }
                    }
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 4)
            }
            if isLightWeek {
                PlanLightWeekBanner()
                    .padding(.horizontal, 12)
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
                        boardWeek: boardWeek,
                        isEditingWeek: weekEdit.isOn,
                        pendingAdditions: weekEdit.isOn ? weekEdit.draft?.addedCards(onDay: dayIndex) ?? [] : [],
                        onRemoveAddition: { id in weekEdit.stage { $0.removeAddition(id) } },
                        canAddThisWeek: canAddThisWeek(day: dayIndex),
                        latestRecords: latestRecords,
                        drag: drag,
                        weekRecords: weekRecords,
                        assignments: assignments,
                        metrics: metrics,
                        conflict: conflicts[dayIndex],
                        dayBadge: badges[dayIndex],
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
                        onReplace: { replacingCard = $0 },
                        onCopyDay: copyDayHandler(for: dayIndex),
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
                                slots: boardWeek.lane(allExercises, day: dayIndex, offloaded: false),
                                date: Date().mostRecent(weekdayIndex: dayIndex)
                            )
                        },
                        asPlanned: weekEdit.isOn ? nil : asPlannedAction(for: dayIndex),
                        onUnlink: unlinkHandler,
                        onSupersetDrop: supersetDropHandler(for: dayIndex),
                        waitingIDs: waitingIDs,
                        waitingLabel: PlanPhaseBoard.waitingLabel(planWeek: phaseWeek),
                        onAddFromPlan: { addFromPlan([$0]) },
                        onDrop: { id, offloaded, target in
                            handleDrop(id: id, day: dayIndex, offloaded: offloaded, target: target)
                        },
                        onDelete: { exercise in
                            withAnimation { modelContext.delete(exercise) }
                        }
                    )
                    .tag(dayIndex)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .weekEditOutline(weekEdit.isOn)
        }
        // Between the lane and the chips a drag crosses no drop target, so
        // the board itself keeps the drag (and its hints) on. It takes no drop.
        .dropDestination(for: StrengthExerciseDragItem.self) { _, _ in
            drag.end()
            return false
        } isTargeted: { drag.note(targeted: $0) }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                WeekEditToggle()
            }
            if !weekEdit.isOn {
            // The library lives in More: a third toolbar icon crowded the
            // Plan | Progress picker.
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        showLibrary = true
                    } label: {
                        Label("Exercise Library", systemImage: "books.vertical")
                    }
                    .accessibilityIdentifier("strength.libraryButton")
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
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
                .accessibilityIdentifier("strength.moreMenu")
            }
            }
        }
        .modifier(DayDropDialog(pending: $pendingDayDrop, allExercises: allExercises, onMove: { pending in
            handleDrop(id: pending.card.id, day: pending.day, offloaded: false, target: nil)
        }, onDuplicate: { pending in
            copy([pending.card], toDay: pending.day)
        }))
        .modifier(SupersetDropDialog(pending: $pendingSuperset, allExercises: allExercises, onJustMove: { pending in
            handleDrop(id: pending.card.id, day: pending.day, offloaded: pending.target.isOffloaded, target: pending.target)
        }))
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
                    withAnimation { boardToast = .arranged(WeekArranger.apply(proposal, to: allExercises)) }
                }
            )
        }
        .toast($boardToast) { toast in
            ToastCapsule {
                switch toast {
                case .supersetLeft(let card, let key):
                    Label("\(card.name) left its superset", systemImage: "link").lineLimit(1)
                    Button("Undo") {
                        withAnimation { Superset.rejoin(card, key: key, in: allExercises) }
                        boardToast = nil
                    }
                    .accessibilityIdentifier("superset.undo")
                case .arranged(let previous):
                    Label("Week arranged", systemImage: "calendar.badge.checkmark")
                    Button("Undo") {
                        withAnimation { WeekArranger.undo(previous, cards: allExercises) }
                        boardToast = nil
                    }
                    .accessibilityIdentifier("arrange.undo")
                case .notice(let text, _):
                    Text(text).accessibilityIdentifier("transientNotice")
                }
            }
        }
        .sheet(isPresented: $showLibrary) {
            ExerciseLibrarySheet(
                provider: .withUserLibrary(container: modelContext.container),
                onSelect: { entry, plan in
                    if weekEdit.isOn { stageAddition(entry: entry, plan: plan) } else { addFromLibrary(entry, plan: plan) }
                },
                onSelectGroup: { group, plan in
                    if weekEdit.isOn { stageAddition(group: group, plan: plan) } else { addGroup(group, plan: plan) }
                }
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
                startTicked: request.startTicked,
                startsLight: request.startsLight
            ) { newBest = NewBestAnnouncement(liftNames: $0) }
        }
        .navigationDestination(item: $historyRoute) { route in
            StrengthProgressDestination(route: route)
        }
        .onChange(of: planRouter.strengthWeekday, initial: true) { _, weekday in
            guard let weekday else { return }
            selectedDay = weekday
            planRouter.strengthWeekday = nil
        }
        .newBestBanner($newBest)
        .plannedLogToast($plannedLog, onUndo: undoPlannedLog, onAdjust: adjustPlannedLog) { result, light in
            plannedLog = PlannedDayLogger.setLight(light, for: result, in: modelContext)
        }
    }

    // MARK: - Done as planned (#26)

    /// The lane's "Done as planned" button, or `nil` to hide it: a day
    /// still to come this week, or nothing left to log that day.
    private func asPlannedAction(for dayIndex: Int) -> StrengthDayColumn.AsPlannedAction? {
        let now = Date()
        guard let date = PlannedDayLogger.logDate(forLane: dayIndex, now: now, firstWeekday: weekStartDay) else {
            return nil
        }
        let lane = boardWeek.lane(allExercises, day: dayIndex, offloaded: false)
        guard !PlannedDayLogger.pending(lane, on: date, records: allRecords).isEmpty else { return nil }
        let isToday = Calendar.current.isDate(date, inSameDayAs: now)
        return StrengthDayColumn.AsPlannedAction(
            title: isToday ? "Done as planned" : "Done as planned · \(Calendar.current.shortWeekdaySymbols[dayIndex])",
            log: {
                guard let result = PlannedDayLogger.log(lane, on: date, in: modelContext, firstWeekday: weekStartDay, isLight: isLightWeek, useMetricUnits: useMetricUnits, planWeek: planWeek) else { return }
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
            startTicked: true,
            startsLight: result.isLight
        )
    }

    // MARK: - Day Strip

    /// Tappable Sun-Sat chips above the board. Each chip is also a drop
    /// target: a card dragged onto another day's chip asks Move or
    /// Duplicate (`StrengthDayDrop`). Each chip shows that day's cardio (⚡ key, • easy) so strength is planned
    /// around the runs (#25).
    /// This week's badge per weekday (Sunday=0): done once the day's lifts
    /// all have their ✓ (today or earlier), rest when the day has neither
    /// lifts nor cardio (`DayCompletion.pageBadge`).
    private func dayBadges(weekRecords: [UUID: StrengthRecord]) -> [Int: DayCompletion.PageBadge] {
        let now = Date()
        var badges: [Int: DayCompletion.PageBadge] = [:]
        for date in now.daysInWeek(firstWeekday: weekStartDay) {
            let lifts = DayCompletion.strength(TodayTraining.strength(allExercises, on: date, week: boardWeek), weekRecords: weekRecords)
            let cardio = DayCompletion.cardio(TodayTraining.aerobic(cardioExercises, on: date))
            badges[date.weekdayIndex] = DayCompletion.pageBadge(own: lifts, other: cardio, date: date, now: now)
        }
        return badges
    }

    private func dayStrip(cardio: [CardioDayClass], waiting: [StrengthExercise], badges: [Int: DayCompletion.PageBadge]) -> some View {
        let waitingDays = Set(waiting.map(\.weekdayIndex))
        return HStack(spacing: 4) {
            ForEach(0..<7, id: \.self) { dayIndex in
                dayChip(dayIndex, cardio: cardio[dayIndex], hasWaiting: waitingDays.contains(dayIndex), badge: badges[dayIndex])
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    /// One day chip with the short weekday name and planned-exercise count.
    private func dayChip(_ dayIndex: Int, cardio: CardioDayClass, hasWaiting: Bool, badge: DayCompletion.PageBadge?) -> some View {
        let isSelected = selectedDay == dayIndex
        let isToday = Date().weekdayIndex == dayIndex
        let count = boardWeek.lane(allExercises, day: dayIndex, offloaded: false).count
        return Button {
            withAnimation { selectedDay = dayIndex }
        } label: {
            VStack(spacing: 2) {
                Text(Calendar.current.shortWeekdaySymbols[dayIndex])
                    .font(.caption.bold())
                    .foregroundStyle(isSelected ? AnyShapeStyle(Color.white) : badge == .rest ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
                Text("\(count)")
                    .font(.caption2)
                    .foregroundStyle(isSelected ? .white.opacity(0.8) : .secondary)
                Text(cardio.marker.isEmpty ? " " : cardio.marker)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(cardio == .key ? Color.orange : (isSelected ? Color.white.opacity(0.8) : Color.secondary))
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            // Corner marks sit on the chip, not its text, so they line up on
            // every day whatever the weekday name's width.
            .overlay(alignment: .topLeading) {
                // A plan lift whose phase started waits on this day.
                if hasWaiting {
                    Circle()
                        .fill(isSelected ? Color.white : Color.accentColor)
                        .frame(width: 6, height: 6)
                        .padding(4)
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                // This day's lifts are all recorded.
                if badge == .done {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.white : CompletionStyle.complete.color)
                        .padding(3)
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityIdentifier("strength.dayChip.done.\(dayIndex)")
                }
            }
            .overlay(alignment: .topTrailing) {
                if isPinned(dayIndex) {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 8))
                        .foregroundStyle(isSelected ? .white : .secondary)
                        .padding(3)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.blue : (isToday ? Color.blue.opacity(0.12) : Color.gray.opacity(0.08)))
            )
            .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
        // While a card is dragged, every other day's chip invites the drop.
        .overlay {
            if let card = drag.dragged(in: allExercises), boardWeek.day(of: card) != dayIndex {
                DayChipDropHint(isTargeted: hoveredChip == dayIndex)
            }
        }
        .accessibilityIdentifier("strength.dayChip.\(dayIndex)")
        .accessibilityValue([
            cardio == .key ? "Key workout day" : cardio == .easy ? "Easy cardio" : "",
            badge == .done ? "Done" : badge == .rest ? "Rest day" : "",
            hasWaiting ? "Plan lift ready to add" : "",
        ].filter { !$0.isEmpty }.joined(separator: ", "))
        .contextMenu {
            // Pinning shapes the template, so This Week Only hides it.
            if !weekEdit.isOn {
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
        }
        // Dropping a card on another day's chip asks Move or Duplicate; on
        // its own day's chip it just moves to the end of the plan. Either
        // way the board deliberately stays on the day the user is viewing:
        // the chip's count updating confirms the change landed.
        .dropDestination(for: StrengthExerciseDragItem.self) { items, _ in
            drag.end()
            hoveredChip = nil
            guard let item = items.first, let card = allExercises.first(where: { $0.id == item.exerciseID }) else { return false }
            if weekEdit.isOn {
                return stageMove(card, toDay: dayIndex)
            }
            if StrengthDayDrop.asks(card, toDay: dayIndex) {
                pendingDayDrop = PendingDayDrop(card: card, day: dayIndex)
            } else {
                handleDrop(id: card.id, day: dayIndex, offloaded: false, target: nil)
            }
            return true
        } isTargeted: { targeted in
            drag.note(targeted: targeted)
            if targeted {
                withAnimation(.snappy) { hoveredChip = dayIndex }
            } else if hoveredChip == dayIndex {
                withAnimation(.snappy) { hoveredChip = nil }
            }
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
                useMetricUnits: useMetricUnits, now: Date(), planWeek: planWeek
            )
        }
        return result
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
        boardToast = .notice(StrengthBoardCopier.message(outcome, dayName: Calendar.current.weekdaySymbols[day]), id: UUID())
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
            boardToast = .notice("\(replacement.name) replaces \(oldName). Same sets × reps and progression.", id: UUID())
        case .unchanged:
            break
        case .alreadyInLane(let day, let name):
            boardToast = .notice("\(name) is already on \(Calendar.current.weekdaySymbols[day]).", id: UUID())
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
    /// A card dropped onto a lone card after holding there: asks before
    /// making the two a superset, or just moves it when they can't be.
    private func offerSuperset(_ id: UUID, onto target: StrengthExercise, day: Int) {
        if let card = allExercises.first(where: { $0.id == id }), Superset.canPairByDrop(card, onto: target, in: allExercises) {
            pendingSuperset = PendingSuperset(card: card, target: target, day: day)
        } else {
            handleDrop(id: id, day: day, offloaded: target.isOffloaded, target: target)
        }
    }

    /// Breaks the link between two neighbouring cards of a superset.
    private func unlink(_ upper: StrengthExercise, _ lower: StrengthExercise) {
        withAnimation { Superset.unlink(upper, lower, in: allExercises) }
    }

    private func handleDrop(id: UUID, day: Int, offloaded: Bool, target: StrengthExercise?) {
        guard let moving = allExercises.first(where: { $0.id == id }) else { return }
        if weekEdit.isOn {
            stageSectionDrop(moving, day: day, offloaded: offloaded)
            return
        }
        withAnimation {
            let partners = Superset.partners(of: moving, in: allExercises)
            // A superset moves together; dragged away from its partners
            // within the lane, a card leaves it (with Undo).
            if case .leftSuperset(let key) = Superset.move(moving, toDay: day, offloaded: offloaded, before: target, in: allExercises) {
                boardToast = .supersetLeft(moving, key: key)
            }
            for card in [moving] + partners where card.weekdayIndex == day {
                PlanPhaseBoard.settle(card, planWeek: phaseWeek)
            }
            // A template move takes effect this week too.
            for card in [moving] + partners {
                WeekEditCommitter.clearPlacement(of: card, now: Date(), firstWeekday: weekStartDay, in: modelContext)
            }
        }
    }

    // MARK: - This Week Only

    /// Whether This Week Only can add a lift to a day: today or later this week.
    private func canAddThisWeek(day: Int) -> Bool {
        let now = Date()
        let date = StrengthWeek.date(ofLane: day, now: now, firstWeekday: weekStartDay)
        return WeekEditMenu.acceptsMove(to: date, now: now, weekStart: now.startOfWeek(firstWeekday: weekStartDay))
    }

    /// Stages a library lift for the selected day, this week only.
    private func stageAddition(entry: LibraryExercise, plan: StrengthPlanDraft) {
        guard canAddThisWeek(day: selectedDay) else { return }
        let addition = CardAddition(name: entry.name, libraryExerciseID: entry.id, muscleGroup: entry.muscleGroup,
                                    metric: entry.primaryMetric, day: selectedDay,
                                    sets: plan.plannedSets, reps: plan.plannedReps)
        withAnimation { weekEdit.stage { $0.addCard(addition) } }
    }

    /// Stages a movement group for the selected day, this week only.
    private func stageAddition(group: MovementGroup, plan: StrengthPlanDraft) {
        guard canAddThisWeek(day: selectedDay) else { return }
        let addition = CardAddition(name: group.name, groupID: group.id, muscleGroup: group.muscleGroup, day: selectedDay,
                                    sets: plan.plannedSets, reps: plan.plannedReps)
        withAnimation { weekEdit.stage { $0.addCard(addition) } }
    }

    /// Copy Day, or `nil` while This Week Only is on.
    private func copyDayHandler(for dayIndex: Int) -> ((Int) -> Void)? {
        guard !weekEdit.isOn else { return nil }
        return { day in
            copy(StrengthBoardPlanner.lane(allExercises, day: dayIndex, offloaded: false), toDay: day)
        }
    }

    /// Breaking a superset, or `nil` while This Week Only is on.
    private var unlinkHandler: ((StrengthExercise, StrengthExercise) -> Void)? {
        guard !weekEdit.isOn else { return nil }
        return { upper, lower in unlink(upper, lower) }
    }

    /// Making a superset by drop, or `nil` while This Week Only is on.
    private func supersetDropHandler(for dayIndex: Int) -> ((UUID, StrengthExercise) -> Void)? {
        guard !weekEdit.isOn else { return nil }
        return { id, target in offerSuperset(id, onto: target, day: dayIndex) }
    }

    /// Stages a card (and its superset partners) onto another day this
    /// week. Only today and later take a card, and a recorded one stays.
    @discardableResult
    private func stageMove(_ card: StrengthExercise, toDay day: Int) -> Bool {
        let now = Date()
        let weekStart = now.startOfWeek(firstWeekday: weekStartDay)
        let weekRecords = StrengthWeek.recordsBySlot(allRecords, now: now, firstWeekday: weekStartDay)
        let from = StrengthWeek.date(ofLane: boardWeek.day(of: card), now: now, firstWeekday: weekStartDay)
        let to = StrengthWeek.date(ofLane: day, now: now, firstWeekday: weekStartDay)
        guard !WeekEditMenu.isLocked(day: from, isRecorded: weekRecords[card.id] != nil, now: now, weekStart: weekStart),
              WeekEditMenu.acceptsMove(to: to, now: now, weekStart: weekStart) else {
            boardToast = .notice("Only today and later days can change this week.", id: UUID())
            return false
        }
        let cards = [card] + Superset.partners(of: card, in: allExercises)
        withAnimation {
            weekEdit.stage { draft in
                for moving in cards {
                    draft.moveCard(moving.id, toDay: day, usualDay: boardWeek.day(of: moving))
                }
            }
        }
        return true
    }

    /// A drop into a lane section in This Week Only: into Offloaded skips
    /// the card this week, back into the plan un-skips it. Reordering
    /// within a section isn't a this-week change, so it does nothing.
    private func stageSectionDrop(_ card: StrengthExercise, day: Int, offloaded: Bool) {
        guard boardWeek.day(of: card) == day else {
            stageMove(card, toDay: day)
            return
        }
        let staged = weekEdit.draft?.change(forCard: card.id)?.skip == true
        let isOut = boardWeek.isOffloaded(card) || staged
        guard offloaded != isOut else { return }
        if offloaded {
            withAnimation { weekEdit.stage { $0.skipCard(card.id) } }
        } else if staged {
            withAnimation { weekEdit.stage { $0.skipCard(card.id, false) } }
        } else if boardWeek.isSkipped(card) {
            // Skipped by an earlier batch: moving it back onto its day undoes that.
            withAnimation { weekEdit.stage { $0.moveCard(card.id, toDay: day, usualDay: -1) } }
        }
    }

    /// Adds waiting plan lifts to their days' active lanes.
    private func addFromPlan(_ cards: [StrengthExercise]) {
        withAnimation {
            for card in cards { PlanPhaseBoard.add(card, in: allExercises, planWeek: phaseWeek) }
        }
    }

}

/// "Build starts: 2 lifts are ready to add", with Add All and, when some
/// wait on other days, Review (shows the next such day).
private struct PlanPhaseWaitingBanner: View {
    let message: String
    let showsReview: Bool
    let onAddAll: () -> Void
    let onReview: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.title3)
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(message)
                    .font(.subheadline.weight(.semibold))
                Text("They're in Offloaded until you add them.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if showsReview {
                Button("Review", action: onReview)
                    .font(.caption.weight(.semibold))
                    .accessibilityIdentifier("strength.phaseWaiting.review")
            }
            Button("Add All", action: onAddAll)
                .font(.caption.weight(.semibold))
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .accessibilityIdentifier("strength.phaseWaiting.addAll")
        }
        .padding(10)
        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("strength.phaseWaiting")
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

/// A card dropped onto a lone card, waiting for the athlete's OK to make
/// them a superset (#54).
private struct PendingSuperset {
    let card: StrengthExercise
    let target: StrengthExercise
    let day: Int
}

/// Asks before making a superset of a card dropped onto a lone card.
private struct SupersetDropDialog: ViewModifier {
    @Binding var pending: PendingSuperset?
    let allExercises: [StrengthExercise]
    let onJustMove: (PendingSuperset) -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog(
            "Make a superset?",
            isPresented: $pending.isPresent(),
            titleVisibility: .visible,
            presenting: pending
        ) { pending in
            Button("Make Superset") {
                withAnimation { Superset.pairByDrop(pending.card, onto: pending.target, in: allExercises) }
            }
            .accessibilityIdentifier("superset.confirmDrop")
            Button("Just Move") { onJustMove(pending) }
            Button("Cancel", role: .cancel) {}
        } message: { pending in
            Text("\(pending.card.name) and \(pending.target.name), done back to back.")
        }
    }
}

/// A card dropped on another day's chip, waiting for Move or Duplicate.
private struct PendingDayDrop {
    let card: StrengthExercise
    let day: Int
}

/// Asks whether a card dropped on another day's chip moves there or is
/// duplicated there (`StrengthDayDrop`).
private struct DayDropDialog: ViewModifier {
    @Binding var pending: PendingDayDrop?
    let allExercises: [StrengthExercise]
    let onMove: (PendingDayDrop) -> Void
    let onDuplicate: (PendingDayDrop) -> Void

    func body(content: Content) -> some View {
        let dayName = pending.map { Calendar.current.weekdaySymbols[$0.day] } ?? ""
        content.confirmationDialog(
            pending.map { StrengthDayDrop.title($0.card, dayName: dayName) } ?? "",
            isPresented: $pending.isPresent(),
            titleVisibility: .visible,
            presenting: pending
        ) { pending in
            Button("Move to \(dayName)") { onMove(pending) }
                .accessibilityIdentifier("dayDrop.move")
            if StrengthDayDrop.canDuplicate(pending.card, toDay: pending.day, in: allExercises) {
                Button("Duplicate to \(dayName)") { onDuplicate(pending) }
                    .accessibilityIdentifier("dayDrop.duplicate")
            }
            Button("Cancel", role: .cancel) {}
        } message: { pending in
            Text(StrengthDayDrop.message(pending.card, toDay: pending.day, dayName: dayName, in: allExercises))
        }
    }
}

/// The board's one toast, so its messages never stack.
private enum BoardToast: Identifiable {
    /// A card left its superset; Undo rejoins it (#41).
    case supersetLeft(StrengthExercise, key: String)
    /// Arrange moved whole days; Undo puts them back.
    case arranged([UUID: Int])
    /// A short confirmation, such as a copied day.
    case notice(String, id: UUID)

    var id: String {
        switch self {
        case .supersetLeft(let card, let key): return "superset-\(card.id)-\(key)"
        case .arranged(let previous): return "arranged-\(previous.hashValue)"
        case .notice(_, let id): return "notice-\(id)"
        }
    }
}
