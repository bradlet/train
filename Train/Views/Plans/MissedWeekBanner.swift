//
//  MissedWeekBanner.swift
//  Train
//
//  One dismissible Home banner when a plan week went mostly undone (#33):
//  repeat the week (the rest of the plan moves a week later), carry on, or
//  make this week light. Worded gently and never in pressure colours.
//

import SwiftUI

struct MissedWeekBanner: View {
    let planName: String
    let missed: MissedPlanWeek
    let choices: [MissedWeekChoice]
    let onChoose: (MissedWeekChoice) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Image(systemName: "calendar.badge.exclamationmark")
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Life happens")
                        .font(.subheadline.bold())
                    Text("Week \(missed.week + 1) of \(planName): \(missed.done) of \(missed.planned) done. How should the plan carry on?")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                ForEach(choices, id: \.self) { choice in
                    Button(title(choice)) { onChoose(choice) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .accessibilityIdentifier("plan.missed.\(choice)")
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityIdentifier("plan.missedBanner")
    }

    private func title(_ choice: MissedWeekChoice) -> String {
        switch choice {
        case .repeatWeek: return "Repeat It"
        case .carryOn: return "Carry On"
        case .makeLight: return "Make This Week Light"
        }
    }
}
