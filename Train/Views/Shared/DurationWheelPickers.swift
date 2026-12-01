//
//  DurationWheelPickers.swift
//  Train
//
//  Shared hours/minutes/seconds wheel-picker row used by every cardio
//  duration editor (workout forms, exercise scheduling, planned targets,
//  favorites), headed by quick-pick pills for common session lengths.
//

import SwiftUI

/// A horizontal row of three wheel pickers for entering a duration as
/// hours (0–23), minutes (0–59), and seconds (0–59), headed by the
/// `DurationPreset.common` pills. State is owned by the parent view via
/// bindings.
struct DurationWheelPickers: View {
    @Binding var hours: Int
    @Binding var minutes: Int
    @Binding var seconds: Int

    var body: some View {
        VStack(spacing: 8) {
            presetPills
            HStack {
                Picker("Hours", selection: $hours) {
                    ForEach(0..<24) { Text("\($0)h").tag($0) }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
                Picker("Minutes", selection: $minutes) {
                    ForEach(0..<60) { Text("\($0)m").tag($0) }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
                Picker("Seconds", selection: $seconds) {
                    ForEach(0..<60) { Text("\($0)s").tag($0) }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
            }
            .frame(height: 120)
        }
    }

    /// One pill per common duration; the one the wheels match is filled.
    private var presetPills: some View {
        HStack(spacing: 8) {
            ForEach(DurationPreset.common) { preset in
                let isSelected = preset.matches(hours: hours, minutes: minutes, seconds: seconds)
                Button {
                    let parts = preset.components
                    withAnimation {
                        hours = parts.hours
                        minutes = parts.minutes
                        seconds = parts.seconds
                    }
                } label: {
                    Text(preset.label)
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(isSelected ? Color.accentColor : Color.accentColor.opacity(0.12))
                        )
                        .foregroundStyle(isSelected ? Color.white : Color.accentColor)
                }
                // Borderless so a tap on one pill doesn't fire the whole Form row.
                .buttonStyle(.borderless)
                .accessibilityLabel("\(preset.minutes) minutes")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("duration.preset.\(preset.minutes)")
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 4)
    }
}

#Preview {
    @Previewable @State var hours = 0
    @Previewable @State var minutes = 30
    @Previewable @State var seconds = 0
    Form {
        Section("Duration") {
            DurationWheelPickers(hours: $hours, minutes: $minutes, seconds: $seconds)
        }
    }
}
