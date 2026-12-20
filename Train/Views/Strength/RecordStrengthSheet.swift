//
//  RecordStrengthSheet.swift
//  Train
//
//  Form for recording one session of a lift from a board card: the date, the
//  lift's single number in its primary metric (weight, reps, time, distance)
//  and, for weight and reps, what that number represents. The number is
//  optional — leaving it blank logs the session as done. The record belongs
//  to the lift and remembers the card it was logged from. A group card
//  (#24) records its up-next member; picking another member is the swap
//  (nothing else is stored), and in a held block the athlete can make the
//  pick the block's held member instead.
//

import SwiftUI
import SwiftData

/// Sheet for recording a `StrengthRecord` against a board card's lift.
struct RecordStrengthSheet: View {
    /// The board card being recorded from.
    let slot: StrengthExercise
    /// Called with the lift's name when the saved record is a new best.
    var onNewBest: ([String]) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.useMetricUnits) private var useMetricUnits
    @Environment(\.weekStartDay) private var weekStartDay
    @Environment(\.isLightWeek) private var isLightWeek
    @Environment(\.strengthPlanWeek) private var planWeek

    @State private var draft: StrengthRecordDraft
    /// The lift being recorded: the card's own, or a group member.
    @State private var target: LiftTarget?
    /// The card's group, when it plans one.
    @State private var group: MovementGroup?
    /// The member rotation offered, so a swap can be told apart.
    @State private var upNextKey: String?
    /// Whether "Hold this one instead" is chosen (one-per-block groups).
    @State private var holdInstead = false
    /// Last record date per lift key, for the member picker.
    @State private var lastDone: [String: Date] = [:]
    /// Whether the lift's metric and prefill have been applied (once).
    @State private var didPrefill = false
    /// A "Track by" choice made in this sheet, saved to the lift on Save.
    @State private var metricOverride: LiftMetric?
    /// "Light session": starts on in a plan light week; the athlete decides.
    @State private var isLight = false

    /// Creates the sheet. The lift's metric and the prefill from its last
    /// session are resolved on appear.
    /// - Parameters:
    ///   - slot: The board card being recorded from.
    ///   - onNewBest: Called with the lift's name when the save is a new best.
    init(slot: StrengthExercise, onNewBest: @escaping ([String]) -> Void = { _ in }) {
        self.slot = slot
        self.onNewBest = onNewBest
        self._draft = State(initialValue: StrengthRecordDraft(metric: .weight))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if let group {
                        memberPicker(group)
                    } else {
                        LabeledContent("Exercise", value: slot.name)
                    }
                    DatePicker("Date", selection: $draft.date, displayedComponents: .date)
                    if let target {
                        NavigationLink {
                            LiftDetailView(liftKey: target.liftKey)
                        } label: {
                            Label("History", systemImage: "chart.line.uptrend.xyaxis")
                        }
                        .accessibilityIdentifier("recordStrength.history")
                        FormGuideLink(entry: target.libraryExerciseID.flatMap { LibraryLookup.entry(id: $0, in: modelContext) })
                    }
                } header: {
                    Text(group.map { "Session · \($0.name)" } ?? "Session")
                } footer: {
                    if let group, group.rotationMode == .onePerBlock, target?.liftKey != upNextKey {
                        Toggle("Hold this one for the rest of the block", isOn: $holdInstead)
                            .font(.footnote)
                            .accessibilityIdentifier("recordStrength.holdInstead")
                    }
                }
                Section {
                    trackByPicker
                    StrengthValueEditor(draft: $draft, identifierPrefix: "recordStrength")
                    if draft.metric.usesMeasurement {
                        Picker("Measurement", selection: $draft.measurement) {
                            ForEach(LiftMeasurement.allCases) { measurement in
                                Text(measurement.displayName).tag(measurement)
                            }
                        }
                        .accessibilityIdentifier("recordStrength.measurementPicker")
                    }
                } header: {
                    Text(draft.metric.displayName)
                } footer: {
                    Text(footerText)
                }
                if metricOverride == nil, let target, let goal = weekTarget(metric: draft.metric, for: target) {
                    Section {
                        LabeledContent(isLightWeek ? "Target · light week" : "Target",
                                       value: draft.metric.formatted(goal, metric: useMetricUnits))
                            .accessibilityIdentifier("recordStrength.target")
                    }
                }
                LightSessionSection(isOn: $isLight, planNote: planLightNote, identifier: "recordStrength.lightSession")
                Section("Notes") {
                    TextField("Optional notes", text: $draft.notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .onAppear {
                guard !didPrefill else { return }
                didPrefill = true
                isLight = isLightWeek
                let resolvedTarget = StrengthSlotResolver.target(for: slot, in: modelContext, firstWeekday: weekStartDay)
                if let groupID = slot.groupID {
                    group = StrengthSlotResolver.groups(in: modelContext)[groupID]
                    upNextKey = resolvedTarget.liftKey
                    lastDone = GroupRotation.lastDone((try? modelContext.fetch(FetchDescriptor<StrengthRecord>())) ?? [])
                }
                select(resolvedTarget)
            }
            .navigationTitle("Record Lift")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!draft.canSave(useMetricUnits: useMetricUnits))
                        .accessibilityIdentifier("recordStrength.save")
                }
            }
        }
    }

    /// "Track by": how this lift is recorded from now on, e.g. a dumbbell
    /// move the athlete does bodyweight switches to Reps. Applied to the
    /// lift on save; past records keep their own metric.
    private var trackByPicker: some View {
        Picker("Track by", selection: Binding(
            get: { draft.metric },
            set: { metric in
                guard metric != draft.metric, let target else { return }
                metricOverride = metric
                select(target, keepOverride: true)
            }
        )) {
            ForEach(LiftMetric.allCases) { metric in
                Label(metric.displayName, systemImage: metric.systemImage).tag(metric)
            }
        }
        .accessibilityIdentifier("recordStrength.trackBy")
    }

    /// Explains the optional number and, where relevant, the measurement.
    private var footerText: String {
        let done = "Starts from your plan or your last session; nudge it with − and +. Leave it blank to log the session as done without a number."
        guard draft.metric.usesMeasurement else { return done }
        return "Choose what the number represents so trends like a top set and an average can be tracked separately. " + done
    }

    /// The group's members, each with when it was last done; choosing one
    /// is the swap.
    private func memberPicker(_ group: MovementGroup) -> some View {
        Picker("Exercise", selection: Binding(
            get: { target?.liftKey ?? "" },
            set: { key in
                guard let member = group.member(forLiftKey: key) else { return }
                holdInstead = false
                select(LiftTarget(member: member))
            }
        )) {
            ForEach(group.members) { member in
                Text(memberLabel(member, in: group)).tag(member.liftKey)
            }
        }
        .accessibilityIdentifier("recordStrength.memberPicker")
    }

    /// "Incline Dumbbell Press · Nov 10", "… · Up next", "… · Paused".
    private func memberLabel(_ member: GroupMember, in group: MovementGroup) -> String {
        if member.liftKey == upNextKey { return "\(member.name) · Up next" }
        if group.pausedLiftKeys.contains(member.liftKey) { return "\(member.name) · Paused" }
        guard let date = lastDone[member.liftKey] else { return "\(member.name) · Never" }
        return "\(member.name) · \(Self.lastDoneFormatter.string(from: date))"
    }

    /// Cached formatter for member last-done dates, e.g. "Nov 10".
    private static let lastDoneFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f
    }()

    /// The plan's light-week line for this card ("2 sets instead of 3…"),
    /// or `nil` outside a plan light week.
    private var planLightNote: String? {
        guard isLightWeek else { return nil }
        return planWeek?.prescription(for: slot, metric: draft.metric, useMetricUnits: useMetricUnits)?.lightNote
            ?? PlanPrescription.lightWeekNote
    }

    /// The card's target this week, for the card's own lift only (#20).
    private func weekTarget(metric: LiftMetric, for lift: LiftTarget) -> Double? {
        guard lift.liftKey == slot.liftKey else { return nil }
        return StrengthTargets.weekTarget(for: slot, metric: metric, useMetricUnits: useMetricUnits, planWeek: planWeek)
    }

    /// Switches the lift being recorded and re-prefills from its history
    /// (or the card's target), keeping the chosen date. A new lift drops
    /// any "Track by" choice made for the previous one.
    private func select(_ newTarget: LiftTarget, keepOverride: Bool = false) {
        target = newTarget
        if !keepOverride { metricOverride = nil }
        let saved = StrengthPrefill.resolve(for: newTarget, in: modelContext).metric
        let metric = metricOverride ?? saved
        // The card's target is in the lift's saved metric; it only applies
        // while the athlete keeps tracking that way.
        let slotTarget = metric == saved ? weekTarget(metric: metric, for: newTarget) : nil
        let resolved = StrengthPrefill.resolve(
            for: newTarget, in: modelContext, slotTarget: slotTarget, metricOverride: metricOverride,
            planned: PlannedVolume.of(slot, planWeek: planWeek),
            freshBaseline: slot.awaitsBaseline
        )
        draft = StrengthRecordDraft(
            metric: resolved.metric,
            prefill: resolved.prefill,
            useMetricUnits: useMetricUnits,
            date: draft.date
        )
    }

    /// Resolves the lift, inserts the record, reports a new best, stores a
    /// "hold this one instead", and dismisses.
    private func save() {
        let recordTarget = target ?? LiftTarget(slot: slot)
        let lift = StrengthLiftRegistry.findOrCreate(for: recordTarget, metric: draft.metric, in: modelContext)
        StrengthLiftRegistry.setMetric(draft.metric, for: lift, in: modelContext)
        guard let record = draft.makeRecord(
            liftKey: lift.liftKey,
            slotID: slot.id,
            useMetricUnits: useMetricUnits
        ) else { return }
        record.isLight = isLight
        planWeek?.stamp(record, slot: slot)
        let previous = StrengthLiftRegistry.records(forKey: lift.liftKey, in: modelContext)
        if StrengthPersonalBest.isNewBest(record, previous: previous) {
            onNewBest([recordTarget.name])
        }
        if holdInstead, var held = group {
            held.heldLiftKey = recordTarget.liftKey
            held.heldBlockIndex = GroupRotation.blockIndex(for: held, now: Date(), firstWeekday: weekStartDay)
            MovementGroupStore.save(held, in: modelContext)
        }
        modelContext.insert(record)
        StrengthLiftRegistry.rememberDefaults(after: record, in: modelContext)
        StrengthBaseline.adopt(after: record, in: modelContext)
        dismiss()
    }
}

#Preview {
    RecordStrengthSheet(
        slot: StrengthExercise(name: "Plank", muscleGroup: .core)
    )
    .modelContainer(ModelContainerFactory.makePreviewContainer())
}
