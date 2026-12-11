//
//  SteadyMileageNudgeSheet.swift
//  Train
//
//  "More miles" for a steady plan (#49): a whole-week +5 % / +10 % choice,
//  a chip per run to leave any out, a before → after bar per day and the
//  week's total. Nothing changes until the athlete confirms; Not Yet keeps
//  it quiet for three weeks. The rules live in `SteadyMileageNudge`.
//

import SwiftUI
import Charts

struct SteadyMileageNudgeSheet: View {
    let plan: TrainingPlan
    /// Cardio sessions (the plan's are picked out when accepting).
    let sessions: [Exercise]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.useMetricUnits) private var useMetricUnits
    @Environment(\.weekStartDay) private var weekStartDay
    @State private var percent = SteadyMileageNudge.percents[0]
    @State private var excluded: Set<MileageNudgeSlot> = []

    private var proposal: MileageNudgeProposal {
        SteadyMileageNudge.proposal(plan, percent: percent, excluded: excluded, now: Date(), metric: useMetricUnits)
    }

    var body: some View {
        let proposal = proposal
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("You've done every planned run for three weeks. Add a little to your runs?")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Picker("Increase", selection: $percent) {
                        ForEach(SteadyMileageNudge.percents, id: \.self) { Text("+\($0)%").tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("moreMiles.percent")
                    chart(proposal)
                    VStack(spacing: 8) {
                        ForEach(proposal.lines) { line in chip(line) }
                    }
                    total(proposal)
                }
                .padding()
            }
            .navigationTitle("More Miles")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not Yet") {
                        SteadyMileageNudge.snooze(plan, now: Date())
                        dismiss()
                    }
                    .accessibilityIdentifier("moreMiles.notYet")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add Miles") {
                        SteadyMileageNudge.accept(plan, percent: percent, excluded: excluded, sessions: sessions,
                                                  now: Date(), metric: useMetricUnits)
                        dismiss()
                    }
                    .disabled(!proposal.changesAnything)
                    .accessibilityIdentifier("moreMiles.confirm")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    /// Before and after side by side for each run.
    private func chart(_ proposal: MileageNudgeProposal) -> some View {
        Chart {
            ForEach(proposal.lines) { line in
                BarMark(x: .value("Day", day(line)), y: .value("Distance", display(line.beforeMiles)))
                    .foregroundStyle(by: .value("Week", "Now"))
                    .position(by: .value("Week", "Now"))
                BarMark(x: .value("Day", day(line)), y: .value("Distance", display(line.afterMiles)))
                    .foregroundStyle(by: .value("Week", "New"))
                    .position(by: .value("Week", "New"))
            }
        }
        .chartForegroundStyleScale(["Now": Color.secondary.opacity(0.35), "New": Color.accentColor])
        .chartLegend(position: .top, alignment: .trailing)
        .frame(height: 160)
        .accessibilityHidden(true)
    }

    /// A run's row: tap to leave it out or bring it back.
    private func chip(_ line: MileageNudgeLine) -> some View {
        Button {
            if excluded.contains(line.slot) { excluded.remove(line.slot) } else { excluded.insert(line.slot) }
        } label: {
            HStack {
                Image(systemName: line.isIncluded ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(line.isIncluded ? Color.accentColor : .secondary)
                Text(day(line)).bold()
                Text(line.name).foregroundStyle(.secondary).lineLimit(1)
                Spacer()
                Text(change(line.beforeMiles, line.afterMiles))
                    .monospacedDigit()
                    .foregroundStyle(line.isIncluded ? .primary : .secondary)
            }
            .font(.subheadline)
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .background(.quaternary.opacity(line.isIncluded ? 0.6 : 0.25), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("moreMiles.run.\(line.dayOffset)")
    }

    /// The week's planned total, before → after.
    private func total(_ proposal: MileageNudgeProposal) -> some View {
        HStack {
            Text("Week").bold()
            Spacer()
            Text(change(proposal.beforeMiles, proposal.afterMiles)).monospacedDigit()
            let added = proposal.afterMiles - proposal.beforeMiles
            if added > 0 {
                Text("+" + added.formattedDistance(metric: useMetricUnits))
                    .foregroundStyle(.tint)
                    .monospacedDigit()
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("moreMiles.total")
    }

    private func change(_ before: Double, _ after: Double) -> String {
        after == before
            ? before.formattedDistance(metric: useMetricUnits)
            : "\(display(before).formattedDistanceNumber) → \(after.formattedDistance(metric: useMetricUnits))"
    }

    private func display(_ miles: Double) -> Double { useMetricUnits ? miles * 1.609344 : miles }

    private func day(_ line: MileageNudgeLine) -> String {
        Calendar.current.shortWeekdaySymbols[PlanMaterializer.weekdayIndex(dayOffset: line.dayOffset, firstWeekday: weekStartDay)]
    }
}
