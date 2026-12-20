//
//  PlanDetailView.swift
//  Train
//
//  One plan's page (#38): the promo (who it's for and not for, what you
//  need before starting, its weekly shape by phase, what it's built on),
//  then a preview of the plan over the athlete's own calendar — their
//  sessions and lifts beside the plan's dashed ghosts, with neutral notes
//  where they meet — and Apply, with Undo.
//
//  A race plan counts back from race day. When the race is closer than the
//  plan is long, the athlete joins mid-plan: the page says where, what is
//  skipped and what the joined week asks for, and nothing is laid before
//  today. A fixed start-anchored plan can start at a chosen week (#40),
//  each shown with what it asks for, so an athlete who's already partway
//  fit joins where the load matches theirs; that week falls on the start
//  date and the same join note shows.
//
//  Applying replaces the schedule in the plan's tracks within its span.
//  When that would replace anything (or stop a running plan) the athlete
//  confirms first, choosing whether what's replaced is saved as a
//  "Schedule backup" custom plan; Undo restores it either way. On the
//  athlete's running plan there's nothing to apply: the page says so and,
//  once they've edited it, offers Reset to Plan Default (#51). A backup's own page restores it instead
//  of applying it. Every plan can be shared as a `.trainplan` file and
//  duplicated; the athlete's own plans can be edited and deleted.
//

import SwiftUI
import SwiftData
import Charts

struct PlanDetailView: View {
    let preset: PlanPreset
    let exercises: [Exercise]
    let cards: [StrengthExercise]
    let plans: [TrainingPlan]
    let groups: [String: MovementGroup]
    /// The athlete's own plan this page shows, or `nil` for a built-in.
    var customPlan: CustomPlan? = nil
    /// Called when the athlete is done after applying.
    let onApplied: () -> Void

    @Environment(\.dismiss) private var dismiss

    @Environment(\.modelContext) private var modelContext
    @Environment(\.weekStartDay) private var settingsWeekStart
    @Environment(\.keyDayStrategy) private var keyDayStrategy
    @Environment(\.useMetricUnits) private var useMetricUnits

    @State private var startDate = Date()
    @State private var raceDate = Date()
    @State private var longRunWeekday: Int?
    /// The 0-based week a fixed start-anchored plan starts at (#40).
    @State private var startWeek = 0
    @State private var previewWeek = 0
    @State private var previewMonth = Date()
    @State private var applied: PlanApplyOutcome?
    /// What a backup's restore put back.
    @State private var restored: ScheduleRestoreOutcome?
    /// The backup made by the last apply or restore, for Undo and copy
    /// (`nil` when the athlete applied without one).
    @State private var backup: CustomPlan?
    /// What the last apply or restore replaced, for Undo, backed up or not.
    @State private var replaced: ReplacedSchedule?
    /// The Reset to Plan Default review while it's showing (#51).
    @State private var pendingReset: ChangeReview?
    /// Whether the plan was just reset to its default.
    @State private var didReset = false
    /// The pending confirmation's message, when one is showing.
    @State private var confirmation: String?
    /// The plan's suggested settings that differ from the athlete's, while
    /// the sheet asking about them shows (#46).
    @State private var suggestedChanges: [PlanPreferenceChange]?
    /// The suggested settings the athlete accepted, applied with the plan.
    @State private var acceptedChanges: [PlanPreferenceChange] = []

    /// The week start the plan is laid out with: an accepted suggestion
    /// wins, so the preview, backup and plan all use it.
    private var weekStartDay: Int {
        PlanPreferenceDiff.weekStart(in: acceptedChanges) ?? settingsWeekStart
    }
    /// The plan being edited (a fresh duplicate, or this custom plan).
    @State private var editing: CustomPlan?
    @State private var confirmDelete = false
    @State private var didLoad = false
    /// Whether a strength plan lines up with the running cardio plan (#34).
    @State private var attachToCardio = true
    /// The form guide opened from the strength week (#42).
    @State private var guide: LibraryExercise?

    /// The running cardio-only plan a strength preset could line up with.
    private var runningCardioPlan: TrainingPlan? {
        guard !isBackup, preset.disciplines == [.strength],
              let cardio = PlanApplier.activePlan(for: .cardio, in: plans),
              cardio.disciplines == [.cardio], cardio.preset?.cardio != nil else { return nil }
        return cardio
    }

    /// The running cardio-only plan a strength preset can attach to. A plan
    /// with phase-scoped lifts keeps its own phases, so it never attaches.
    private var attachableParent: TrainingPlan? {
        preset.hasPhaseChanges ? nil : runningCardioPlan
    }

    /// The parent the plan will attach to, when the athlete keeps it lined up.
    private var parent: TrainingPlan? { attachToCardio ? attachableParent : nil }

    private var pinnedWeekdays: Set<Int> {
        (try? modelContext.fetch(FetchDescriptor<AppConfiguration>()))?.first?.pinnedWeekdays ?? []
    }

    private var parameters: PlanParameters {
        PlanParameters(
            startDate: startDate,
            raceDate: preset.anchor == .race ? raceDate : nil,
            longRunWeekday: preset.anchor == .race ? nil : longRunWeekday,
            firstWeekday: weekStartDay,
            // A backup goes back exactly where it was; a plan starts today
            // at the earliest.
            now: isBackup ? nil : Date(),
            startWeek: isBackup ? 0 : startWeek
        )
    }

    private var layout: PlanLayout {
        if let parent, let attached = HybridPlanCoupling.attachedLayout(
            strength: preset, parent: parent, firstWeekday: weekStartDay, strategy: keyDayStrategy,
            pinned: pinnedWeekdays, groups: groups, library: MuscleBalance.bundledLibraryByID
        ) {
            return attached.layout
        }
        return PlanMaterializer.layout(preset, parameters: parameters, library: MuscleBalance.bundledLibraryByID, groups: groups)
    }

    var body: some View {
        let layout = layout
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                promo
                if preset.cardio != nil { volumeChart }
                if !preset.isSteady { phases }
                if let strength = preset.strength { strengthWeek(strength) }
                sources
                Divider()
                preview(layout)
            }
            .padding()
        }
        .navigationTitle(preset.name)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { applyBar(layout) }
        .onAppear(perform: loadDefaults)
        .toolbar { planMenu }
        .confirmationDialog("Delete \(preset.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Plan", role: .destructive) {
                if let customPlan { CustomPlanStore.delete(customPlan, in: modelContext) }
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("A plan you've already applied keeps running.")
        }
        .sheet(isPresented: $suggestedChanges.isPresent()) {
            PlanPreferencesSheet(
                changes: suggestedChanges ?? [],
                onApplyWith: { continueApply(accepting: suggestedChanges ?? []) },
                onApplyWithout: { continueApply(accepting: []) }
            )
        }
        .sheet(item: $guide) { entry in
            FormGuideSheet(entry: entry)
        }
        .sheet(item: $editing) { plan in
            CustomPlanEditorView(plan: plan)
        }
    }

    /// Whether this page is a schedule backup (restored, not applied).
    private var isBackup: Bool { customPlan?.isBackup ?? false }

    /// The athlete's running plan, when it's this one (#51): a built-in
    /// applied from this page, or this custom plan.
    private var activePlan: TrainingPlan? {
        guard !isBackup else { return nil }
        return plans.first { $0.status == .active && $0.presetID == preset.id }
    }

    private var overrides: [PlanWeekOverride] {
        (try? modelContext.fetch(FetchDescriptor<PlanWeekOverride>())) ?? []
    }

    /// What the athlete changed in their running copy of this plan, which
    /// Reset to Plan Default puts back. Empty when it's as applied.
    private func editLines(_ plan: TrainingPlan) -> [String] {
        PlanEdits.summary(plan: plan, sessions: exercises, cards: cards, overrides: overrides, groups: groups)
    }

    /// Share and Duplicate for every plan; Edit and Delete for the
    /// athlete's own. Built-ins are never edited in place.
    @ToolbarContentBuilder
    private var planMenu: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                ShareLink(item: SharedPlanFile(file: PlanFile.make(preset, in: modelContext)),
                          preview: SharePreview(preset.name)) {
                    Label("Share Plan File", systemImage: "square.and.arrow.up")
                }
                .accessibilityIdentifier("plans.share")
                Button {
                    editing = CustomPlanStore.duplicate(preset, in: modelContext)
                } label: {
                    Label("Duplicate", systemImage: "plus.square.on.square")
                }
                .accessibilityIdentifier("plans.duplicate")
                if let customPlan {
                    Button { editing = customPlan } label: { Label("Edit", systemImage: "pencil") }
                        .accessibilityIdentifier("plans.edit")
                    Button(role: .destructive) { confirmDelete = true } label: { Label("Delete", systemImage: "trash") }
                        .accessibilityIdentifier("plans.delete")
                }
            } label: {
                Label("More", systemImage: "ellipsis.circle")
            }
            .accessibilityIdentifier("plans.menu")
        }
    }

    // MARK: Promo

    private var promo: some View {
        VStack(alignment: .leading, spacing: 10) {
            PlanFacts(preset: preset, badge: customPlan.map { $0.isBackup ? "Backup" : "Custom" })
            if let activePlan, applied == nil {
                HStack(spacing: 6) {
                    Label("You\u{2019}re on this plan", systemImage: "checkmark.circle.fill")
                        .font(.caption.bold())
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.green.opacity(0.15), in: Capsule())
                        .foregroundStyle(.green)
                        .accessibilityIdentifier("plans.onThisPlan")
                    if !editLines(activePlan).isEmpty {
                        Text("Edited")
                            .font(.caption.bold())
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(.secondary.opacity(0.12), in: Capsule())
                            .accessibilityIdentifier("plans.edited")
                    }
                }
            }
            if !preset.tagline.isEmpty {
                Text(preset.tagline)
                    .font(.title3.weight(.semibold))
            }
            if let persona = preset.personaLine {
                Label(persona, systemImage: "person")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("plans.persona")
            }
            if let audience = preset.audience, !audience.isEmpty {
                Label("Suits: " + audience.map(\.displayName).joined(separator: " · "), systemImage: "person.2")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("plans.audience")
            }
            if let needs = PlanCopy.equipmentSummary(PlanFacets(preset, groups: groups).equipment, hasStrength: preset.strength != nil) {
                Label("What you'll need: \(needs)", systemImage: "dumbbell")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("plans.equipment")
            }
            if !preset.summary.isEmpty {
                Text(preset.summary)
                    .font(.body)
            }
            bulletList("A good fit if", items: preset.goodFit, symbol: "checkmark.circle")
            bulletList("Not the plan for you if", items: preset.notFor, symbol: "arrow.uturn.right.circle")
            bulletList("Before you start", items: preset.prerequisites, symbol: "figure.run.circle")
        }
        .accessibilityIdentifier("plans.promo")
    }

    private func bulletList(_ title: String, items: [String], symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.bold())
            ForEach(items, id: \.self) { item in
                Label(item, systemImage: symbol)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .opacity(items.isEmpty ? 0 : 1)
    }

    private var volumeChart: some View {
        let weeks = preset.isSteady ? 4 : preset.lengthWeeks
        let byDistance = (0..<weeks).contains { preset.cardioMiles(forWeek: $0) > 0 }
        return VStack(alignment: .leading, spacing: 6) {
            Text(byDistance ? "Weekly distance" : "Weekly time").font(.subheadline.bold())
            Chart(0..<weeks, id: \.self) { week in
                let value = byDistance
                    ? preset.cardioMiles(forWeek: week).toDisplayDistance(metric: useMetricUnits)
                    : preset.cardioMinutes(forWeek: week)
                BarMark(x: .value("Week", week + 1), y: .value(byDistance ? "Distance" : "Minutes", value))
                    .foregroundStyle((preset.phase(forWeek: week)?.name ?? .steady).tint.opacity(preset.isLightWeek(week) ? 0.4 : 0.85))
            }
            .chartXAxisLabel("Week")
            .frame(height: 140)
            Text(byDistance ? (useMetricUnits ? "Kilometres per week" : "Miles per week") : "Minutes of time-based sessions per week")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var phases: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Phases").font(.subheadline.bold())
            PhaseTimeline(
                segments: PlanHeaderState.segments(preset: preset, lengthWeeks: preset.lengthWeeks),
                lengthWeeks: preset.lengthWeeks,
                currentWeek: nil,
                lightWeeks: Set((preset.lightWeeks ?? []).map { $0 - 1 })
            )
            HStack(spacing: 10) {
                ForEach(Array(preset.phases.enumerated()), id: \.offset) { _, phase in
                    Label("\(phase.name.displayName) \(phase.to - phase.from + 1)w", systemImage: "circle.fill")
                        .font(.caption)
                        .foregroundStyle(phase.name.tint)
                }
            }
        }
    }

    /// A strength item's name: a custom plan's own, else its group's or lift's.
    private func itemName(_ item: PresetStrengthItem) -> String {
        item.name ?? item.group.flatMap { groups[$0]?.name } ?? item.lift.flatMap { MuscleBalance.bundledLibraryByID[$0]?.name } ?? item.id
    }

    /// A strength item's form guides: one lift's, or each group member's.
    private struct GuideChoice: Identifiable {
        let id: String
        let name: String
        let entries: [LibraryExercise]
    }

    /// The day's items that have at least one guide, in plan order.
    private func guideChoices(_ items: [PresetStrengthItem]) -> [GuideChoice] {
        items.compactMap { item in
            let ids = item.lift.map { [$0] } ?? item.group.flatMap { groups[$0] }.map { $0.members.map(\.libraryID) } ?? []
            let entries = ids.compactMap { LibraryLookup.entry(id: $0, in: modelContext) }.filter(\.hasGuide)
            return entries.isEmpty ? nil : GuideChoice(id: item.id, name: itemName(item), entries: entries)
        }
    }

    /// Menu items opening each choice's guide; a group lists its members.
    @ViewBuilder
    private func guideMenu(_ choices: [GuideChoice]) -> some View {
        ForEach(choices) { choice in
            if choice.entries.count == 1, let entry = choice.entries.first {
                Button(choice.name) { guide = entry }
            } else {
                Menu(choice.name) {
                    ForEach(choice.entries) { entry in
                        Button(entry.name) { guide = entry }
                    }
                }
            }
        }
    }

    private func strengthWeek(_ strength: PresetStrength) -> some View {
        let byDay = Dictionary(grouping: strength.base, by: \.day)
        return VStack(alignment: .leading, spacing: 6) {
            Text("Strength week").font(.subheadline.bold())
            ForEach(byDay.keys.sorted(), id: \.self) { day in
                let names = (byDay[day] ?? []).map { item in
                    let name = itemName(item)
                    return item.sets.flatMap { sets in item.reps.map { "\(name) \(sets)×\($0)" } } ?? name
                }
                let row = HStack(alignment: .top) {
                    Text(dayName(offset: day)).font(.caption.bold()).frame(width: 36, alignment: .leading)
                    Text(names.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                }
                let guides = guideChoices(byDay[day] ?? [])
                if guides.isEmpty {
                    row
                } else {
                    Menu {
                        Section("Form guides") { guideMenu(guides) }
                    } label: {
                        HStack(alignment: .top) {
                            row
                            Spacer(minLength: 4)
                            Image(systemName: "text.book.closed").font(.caption).foregroundStyle(.tint)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("plans.strengthDay.\(day)")
                }
            }
            ForEach(PlanCopy.phaseStrengthLines(preset, name: itemName), id: \.self) { line in
                Text(line)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("plans.phaseStrength")
            }
            if let rules = strength.phaseRules, !rules.isEmpty, !preset.isSteady {
                Text(rules.sorted { $0.key < $1.key }.map { "\($0.key.capitalized): \(ruleText($0.value))" }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(preset.freshStart == true
                 ? "Targets start fresh: your first full session of each lift sets its target, not what you lifted before."
                 : "Targets start from your own recent lifts. Lifts with no history stay trend-only until you log them.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var sources: some View {
        if let sources = preset.sources, !sources.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Built on").font(.subheadline.bold())
                ForEach(sources, id: \.url) { source in
                    if let url = URL(string: source.url) {
                        Link(source.title, destination: url).font(.caption)
                    } else {
                        Text(source.title).font(.caption)
                    }
                }
            }
        }
    }

    // MARK: Preview

    private func preview(_ layout: PlanLayout) -> some View {
        let weeks = PlanPreview.weekStarts(layout)
        let index = min(previewWeek, max(0, weeks.count - 1))
        let days = weeks.isEmpty ? [] : PlanPreview.week(
            starting: weeks[index], layout: layout, existing: exercises, board: cards,
            strategy: keyDayStrategy, groups: groups, library: MuscleBalance.bundledLibraryByID
        )
        let busy = PlanPreview.busyDays(layout, existing: exercises)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Preview on my calendar").font(.headline)
            if let attachableParent {
                Toggle("Line up with \(attachableParent.name)", isOn: $attachToCardio)
                    .accessibilityIdentifier("plans.attach")
                Text(attachToCardio
                     ? "Follows its weeks and phases: lifts ease off at its peak and taper, and lift days steer clear of its key sessions."
                     : "Runs on its own dates.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if let runningCardioPlan, preset.hasPhaseChanges {
                Text("This plan keeps its own phases, so it runs on its own dates rather than lining up with \(runningCardioPlan.name).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("plans.ownPhases")
            }
            if parent != nil {
                EmptyView()
            } else if preset.anchor == .race {
                DatePicker("\(preset.event?.displayName ?? "Race") day", selection: $raceDate, in: Date()..., displayedComponents: .date)
                    .accessibilityIdentifier("plans.raceDate")
            } else {
                let startWeeks = isBackup ? [] : PlanStartWeek.options(preset)
                if !startWeeks.isEmpty {
                    LabeledContent("Start at") {
                        Picker("Start at", selection: $startWeek) {
                            ForEach(startWeeks) { option in
                                Text(PlanCopy.startWeekLabel(option, metric: useMetricUnits)).tag(option.week)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .accessibilityIdentifier("plans.startWeek")
                    }
                }
                DatePicker(startWeek > 0 ? "Week \(startWeek + 1) starts week of" : "Start week of",
                           selection: $startDate, displayedComponents: .date)
                    .accessibilityIdentifier("plans.startDate")
                if PlanMaterializer.longRunDay(preset) != nil {
                    Picker("Long run on", selection: $longRunWeekday) {
                        Text("Plan's day").tag(Int?.none)
                        ForEach(0..<7, id: \.self) { Text(Calendar.current.weekdaySymbols[$0]).tag(Int?.some($0)) }
                    }
                }
            }
            if parent == nil, let join = PlanJoin.make(preset: preset, layout: layout) {
                Label(PlanCopy.joinNote(join, metric: useMetricUnits), systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("plans.joinNote")
            }
            Text(summaryLine(layout, busyDays: busy))
                .font(.caption)
                .foregroundStyle(.secondary)
            MonthlyCalendarView(
                selectedMonth: $previewMonth,
                items: monthItems(layout),
                onDayTap: { day in
                    if let week = weeks.lastIndex(where: { $0 <= day.startOfDay }) { previewWeek = week }
                }
            )
            HStack {
                Button { previewWeek = max(0, index - 1) } label: { Image(systemName: "chevron.left") }
                    .disabled(index == 0)
                Spacer()
                Text(weekLabel(index: index, weeks: weeks, layout: layout))
                    .font(.subheadline.bold())
                Spacer()
                Button { previewWeek = min(weeks.count - 1, index + 1) } label: { Image(systemName: "chevron.right") }
                    .disabled(index >= weeks.count - 1)
                    .accessibilityIdentifier("plans.preview.nextWeek")
            }
            VStack(spacing: 0) {
                ForEach(days) { day in
                    PlanPreviewDayRow(day: day, useMetricUnits: useMetricUnits)
                    if day.id != days.last?.id { Divider() }
                }
            }
            .background(.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
            legend
        }
        // Open on the month and week the athlete joins in (a too-soon race
        // or a chosen start week starts mid-plan).
        .onChange(of: layout.joinDate, initial: true) { _, start in
            previewMonth = start
            previewWeek = 0
        }
    }

    private var legend: some View {
        HStack(spacing: 14) {
            Label("Yours", systemImage: "circle.fill").foregroundStyle(.secondary)
            Label("From the plan", systemImage: "circle.dashed").foregroundStyle(.tint)
            Label("Worth a look", systemImage: "info.circle").foregroundStyle(.secondary)
        }
        .font(.caption)
    }

    private func monthItems(_ layout: PlanLayout) -> [any CalendarDisplayable] {
        let start = previewMonth.startOfMonth
        let end = previewMonth.endOfMonth
        let own: [any CalendarDisplayable] = exercises.filter { $0.date >= start && $0.date <= end }
        let proposed: [any CalendarDisplayable] = layout.sessions.filter { $0.date >= start && $0.date <= end }
        return own + proposed
    }

    private func summaryLine(_ layout: PlanLayout, busyDays: Int) -> String {
        let last = PlanCalendar.adding(days: 7 * layout.lengthWeeks - 1, to: layout.startDate)
        let end = preset.isSteady ? "and repeats" : "to \(Self.dayFormatter.string(from: last))"
        var line = layout.firstWeek > 0 && !preset.isSteady
            ? "Joins at week \(layout.firstWeek + 1) of \(layout.lengthWeeks) on \(Self.dayFormatter.string(from: layout.joinDate)) and runs \(end)."
            : "Runs from \(Self.dayFormatter.string(from: layout.startDate)) \(end)."
        if busyDays > 0 { line += " \(busyDays) plan day\(busyDays == 1 ? "" : "s") already hold one of your sessions." }
        return line
    }

    private func weekLabel(index: Int, weeks: [Date], layout: PlanLayout) -> String {
        guard !weeks.isEmpty else { return "" }
        // The preview pages from the week the athlete joins at.
        let week = index + layout.firstWeek
        let phase = preset.phase(forWeek: week).map { " · \($0.name.displayName)" } ?? ""
        let light = preset.isLightWeek(week) && !preset.isSteady ? " · light" : ""
        return preset.isSteady ? "Week of \(Self.dayFormatter.string(from: weeks[index]))"
            : "Week \(week + 1) of \(layout.lengthWeeks)\(phase)\(light)"
    }

    // MARK: Apply

    @ViewBuilder
    private func applyBar(_ layout: PlanLayout) -> some View {
        VStack(spacing: 6) {
            if let applied {
                Text(appliedText(applied))
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("plans.applied")
                HStack {
                    Button("Undo") { undo(applied) }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("plans.undo")
                    Button("Done") { onApplied() }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("plans.done")
                }
            } else if let restored {
                Text(restoredText(restored))
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("plans.restored")
                Button("Done") { onApplied() }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("plans.done")
            } else if didReset {
                Text("Back to the plan\u{2019}s default.")
                    .font(.subheadline)
                    .accessibilityIdentifier("plans.resetDone")
                Button("Done") { onApplied() }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("plans.done")
            } else if let activePlan {
                onThisPlanBar(activePlan)
            } else {
                Button {
                    startApply(layout)
                } label: {
                    Text(isBackup ? "Restore Schedule" : "Apply Plan").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityIdentifier("plans.apply")
                .confirmationDialog(
                    "Replace your schedule?",
                    isPresented: $confirmation.isPresent(),
                    titleVisibility: .visible
                ) {
                    Button(isBackup ? "Back Up & Restore" : "Back Up & Apply") { perform(layout, keepBackup: true) }
                        .accessibilityIdentifier("plans.confirmApply")
                    Button(isBackup ? "Restore Without Backup" : "Apply Without Backup") { perform(layout, keepBackup: false) }
                        .accessibilityIdentifier("plans.confirmApplyNoBackup")
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text(confirmation ?? "")
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.bar)
    }

    /// The bar on the athlete's own running plan: nothing to apply, or,
    /// once they've changed it, Reset to Plan Default (confirmed with
    /// exactly what goes back).
    @ViewBuilder
    private func onThisPlanBar(_ plan: TrainingPlan) -> some View {
        let lines = editLines(plan)
        if lines.isEmpty {
            Text("You\u{2019}re on this plan.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("plans.onThisPlanNote")
        } else {
            Button {
                pendingReset = ChangeReview(
                    title: "Reset to Plan Default?",
                    sections: [ChangeSection(header: "This puts back", lines: lines.changeLines())],
                    footer: "Your recorded workouts and targets stay.",
                    confirmTitle: "Reset", identifier: "plans.resetReview",
                    perform: {
                        PlanReset.apply(plan, sessions: exercises, cards: cards, overrides: overrides, groups: groups,
                                        useMetricUnits: useMetricUnits, in: modelContext)
                        withAnimation { didReset = true }
                    }
                )
            } label: {
                Text("Reset to Plan Default").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .accessibilityIdentifier("plans.reset")
            .changeReview($pendingReset)
        }
    }

    /// The tracks this page takes over: a plan lined up with the running
    /// cardio plan only touches strength.
    private var disciplines: Set<PlanDiscipline> {
        parent != nil ? [.strength] : Set(preset.disciplines)
    }

    /// Asks about the plan's suggested settings first, when any differ from
    /// the athlete's (#46); otherwise goes straight on.
    private func startApply(_ layout: PlanLayout) {
        acceptedChanges = []
        let changes = isBackup ? [] : PlanPreferenceDiff.changes(preset.preferences, in: modelContext) { id in
            MuscleBalance.bundledLibraryByID[id]?.name ?? id
        }
        if changes.isEmpty {
            requestApply(layout)
        } else {
            suggestedChanges = changes
        }
    }

    /// Carries on after the settings sheet: with the suggestions (laid out
    /// with their week start) or without.
    private func continueApply(accepting changes: [PlanPreferenceChange]) {
        suggestedChanges = nil
        acceptedChanges = changes
        requestApply(layout)
    }

    /// Applies (or restores) straight away when nothing would be replaced;
    /// otherwise asks first, naming what's replaced and the backup.
    private func requestApply(_ layout: PlanLayout) {
        let stopping = ScheduleSwap.plansToStop(for: disciplines, in: plans)
        let replacement = ScheduleReplacement.make(
            disciplines: disciplines, layout: layout, sessions: exercises, cards: cards,
            stoppingPlanIDs: Set(stopping.map(\.id))
        )
        let names = stopping.map(\.name)
        if ScheduleSwap.needsConfirmation(replacement, stopping: names) {
            // A plan that starts later keeps the athlete's lifts until then.
            let cardsReplacedOn = !isBackup && layout.startsAfter(Date()) ? layout.firstWeekStart : nil
            confirmation = ScheduleSwap.confirmationMessage(replacement, stopping: names, backupName: ScheduleBackup.nextName(in: modelContext),
                                                            cardsReplacedOn: cardsReplacedOn)
        } else {
            perform(layout, keepBackup: false)
        }
    }

    /// Clears what's replaced (backing it up when the athlete chose to),
    /// then applies the plan — or, on a backup's page, puts the backup's
    /// schedule back.
    private func perform(_ layout: PlanLayout, keepBackup: Bool) {
        confirmation = nil
        let swap = ScheduleSwap.clear(for: disciplines, layout: layout, firstWeekday: weekStartDay,
                                      useMetricUnits: useMetricUnits, keepBackup: keepBackup,
                                      keepCardsUntilStart: !isBackup, in: modelContext)
        if isBackup {
            let outcome = ScheduleBackup.restore(preset, startDate: startDate, firstWeekday: weekStartDay, groups: groups, in: modelContext)
            withAnimation { backup = swap.backup; replaced = swap.replaced; restored = outcome }
            return
        }
        do {
            // Accepted settings change with the plan, before it's laid
            // out, so its walks (say) count from the start.
            PlanPreferenceDiff.applySettings(acceptedChanges, in: modelContext)
            let outcome: PlanApplyOutcome
            if let parent {
                outcome = try PlanApplier.attach(preset, to: parent, firstWeekday: weekStartDay, strategy: keyDayStrategy,
                                                 pinned: pinnedWeekdays, in: modelContext, useMetricUnits: useMetricUnits,
                                                 retiring: swap.retiring)
            } else {
                outcome = try PlanApplier.apply(preset, parameters: parameters, in: modelContext, useMetricUnits: useMetricUnits,
                                                retiring: swap.retiring)
            }
            PlanPreferenceDiff.applyLifts(acceptedChanges, in: modelContext)
            withAnimation { backup = swap.backup; replaced = swap.replaced; applied = outcome }
        } catch {
            // ScheduleSwap stopped any plan in these tracks; nothing else
            // can fail here, but never leave the schedule half-cleared.
            if let gone = swap.replaced {
                ScheduleBackup.restore(gone.preset, startDate: gone.anchorDate, firstWeekday: weekStartDay, groups: groups, in: modelContext)
            }
            if let made = swap.backup { CustomPlanStore.delete(made, in: modelContext) }
        }
    }

    /// Takes the plan off and puts back what it replaced (its backup, which
    /// is then no longer needed).
    private func undo(_ outcome: PlanApplyOutcome) {
        withAnimation {
            PlanRemover.undoApply(outcome.plan, in: modelContext)
            if let replaced {
                ScheduleBackup.restore(replaced.preset, startDate: replaced.anchorDate, firstWeekday: weekStartDay, groups: groups, in: modelContext)
            }
            if let backup { CustomPlanStore.delete(backup, in: modelContext) }
            backup = nil
            replaced = nil
            applied = nil
        }
    }

    private func restoredText(_ outcome: ScheduleRestoreOutcome) -> String {
        var parts: [String] = []
        if outcome.sessionsAdded > 0 { parts.append("\(outcome.sessionsAdded) session\(outcome.sessionsAdded == 1 ? "" : "s")") }
        if !outcome.cardsAdded.isEmpty { parts.append("\(outcome.cardsAdded.count) lift\(outcome.cardsAdded.count == 1 ? "" : "s")") }
        var text = "Restored" + (parts.isEmpty ? "." : ": \(parts.joined(separator: " and ")).")
        if let backup { text += " What it replaced is saved as \u{201C}\(backup.name)\u{201D}." }
        return text
    }

    private func appliedText(_ outcome: PlanApplyOutcome) -> String {
        var parts: [String] = []
        if outcome.sessionsAdded > 0 { parts.append("\(outcome.sessionsAdded) sessions") }
        let lifts = outcome.cardsAdded.count + outcome.cardsAdopted.count
        if lifts > 0 { parts.append("\(lifts) lift\(lifts == 1 ? "" : "s")") }
        var text = "\(preset.name) is on your calendar" + (parts.isEmpty ? "." : ": \(parts.joined(separator: " and ")).")
        if outcome.plan.joinedWeek > 0 && !outcome.plan.isSteady {
            text += " You join at week \(outcome.plan.joinedWeek + 1) of \(outcome.plan.lengthWeeks)."
        }
        if !outcome.cardsSkipped.isEmpty { text += " \(outcome.cardsSkipped.count) already on your board." }
        if let backup { text += " Your previous schedule is saved as \u{201C}\(backup.name)\u{201D}." }
        return text
    }

    // MARK: Helpers

    private func loadDefaults() {
        guard !didLoad else { return }
        didLoad = true
        let nextWeek = PlanCalendar.adding(days: 7, to: Date().startOfWeek(firstWeekday: weekStartDay))
        // A backup goes back where it was.
        startDate = isBackup ? customPlan?.anchorDate ?? nextWeek : nextWeek
        raceDate = UITestFixtures.raceSoonDate ?? PlanCalendar.adding(days: 7 * max(1, preset.lengthWeeks) - 1, to: nextWeek)
    }

    private func dayName(offset: Int) -> String {
        Calendar.current.shortWeekdaySymbols[PlanMaterializer.weekdayIndex(dayOffset: offset, firstWeekday: weekStartDay)]
    }

    private func ruleText(_ rule: PhaseStrengthRule) -> String {
        switch rule {
        case .full: return "full"
        case .maintain: return "maintain"
        case .lightOnce: return "one light day"
        case .primerOnly: return "primer only"
        case .off: return "off"
        }
    }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMM d")
        return f
    }()
}

/// One previewed day: the athlete's own items solid, the plan's dashed.
private struct PlanPreviewDayRow: View {
    let day: PlanPreviewDay
    let useMetricUnits: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 0) {
                Text(day.date.shortWeekdayName).font(.caption2.bold())
                Text("\(Calendar.current.component(.day, from: day.date))").font(.caption)
            }
            .frame(width: 32)
            .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(day.existing) { exercise in
                    chip(icon: exercise.type.systemImage, text: "\(exercise.name) · \(exercise.distanceMiles > 0 ? exercise.distanceMiles.formattedDistance(metric: useMetricUnits) : exercise.durationSeconds.formattedDuration)",
                         color: exercise.type.color, proposed: false)
                }
                if !day.existingLifts.isEmpty {
                    chip(icon: "dumbbell", text: day.existingLifts.map(\.name).joined(separator: ", "), color: .secondary, proposed: false)
                }
                ForEach(day.proposed) { session in
                    chip(icon: session.type.systemImage, text: proposedText(session), color: session.type.color, proposed: true)
                        .accessibilityIdentifier("plans.preview.ghost")
                }
                if !day.proposedLifts.isEmpty {
                    chip(icon: "dumbbell", text: day.proposedLifts.map(\.name).joined(separator: ", "), color: .accentColor, proposed: true)
                        .accessibilityIdentifier("plans.preview.ghostLifts")
                }
                ForEach(day.notes, id: \.self) { note in
                    Label(note, systemImage: "info.circle")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                if day.existing.isEmpty && day.existingLifts.isEmpty && day.proposed.isEmpty && day.proposedLifts.isEmpty {
                    Text("Rest").font(.caption).foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
    }

    private func proposedText(_ session: ProposedSession) -> String {
        let size = session.distanceMiles > 0 ? session.distanceMiles.formattedDistance(metric: useMetricUnits) : session.durationSeconds.formattedDuration
        return "\(session.isKey ? "⚡ " : "")\(session.name) · \(size)"
    }

    private func chip(icon: String, text: String, color: Color, proposed: Bool) -> some View {
        Label(text, systemImage: icon)
            .font(.caption)
            .lineLimit(2)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background {
                if proposed {
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(color, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                } else {
                    RoundedRectangle(cornerRadius: 6).fill(color.opacity(0.12))
                }
            }
    }
}
