//
//  OptionalTag.swift
//  Train
//
//  The quiet "Optional" tag on a session or lift a plan (or the athlete)
//  marked optional (#44). Neutral grey, never a pressure colour: skipping
//  it is never missing the plan.
//

import SwiftUI

struct OptionalTag: View {
    var body: some View {
        Text("Optional")
            .font(.caption2.bold())
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .overlay(Capsule().strokeBorder(.secondary.opacity(0.5)))
            .accessibilityIdentifier("optionalTag")
    }
}

#Preview {
    OptionalTag()
}
