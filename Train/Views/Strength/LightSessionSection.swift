//
//  LightSessionSection.swift
//  Train
//
//  The "Light session" switch shared by every strength recording surface:
//  the Record Lift sheet, the whole-day sheet ("Light day") and Edit
//  Session. The athlete decides when a session was light; target nudges
//  ignore light records (TRAINING_PLAN_RESEARCH.md §2.5). Teal + leaf, the
//  same look as a plan's light week, never a pressure colour.
//

import SwiftUI

/// The light colour: a plan's light week and light sessions.
extension Color {
    static let lightSession = Color.teal
}

/// A form section with the "Light session" toggle and what it means.
struct LightSessionSection: View {
    @Binding var isOn: Bool
    /// "Light session" or "Light day".
    var title: String = "Light session"
    /// The plan's light-week line, shown above the explanation when set.
    var planNote: String? = nil
    /// The toggle's accessibility identifier.
    var identifier: String

    var body: some View {
        Section {
            Toggle(isOn: $isOn) {
                Label(title, systemImage: isOn ? "leaf.fill" : "leaf")
                    .foregroundStyle(isOn ? Color.lightSession : Color.primary)
            }
            .tint(.lightSession)
            .accessibilityIdentifier(identifier)
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if let planNote {
                    Label(planNote, systemImage: "leaf.fill")
                        .foregroundStyle(Color.lightSession)
                }
                Text("Light sessions don't count toward target nudges, so an easy day never reads as a stall.")
            }
        }
    }
}

/// A small teal "Light" tag for a recorded session.
struct LightTag: View {
    var body: some View {
        Label("Light", systemImage: "leaf.fill")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Color.lightSession)
            .labelStyle(.titleAndIcon)
    }
}

#Preview {
    Form {
        LightSessionSection(isOn: .constant(true), planNote: "Your plan's light week: 2 sets instead of 3, same weight.", identifier: "preview")
        LightTag()
    }
}
