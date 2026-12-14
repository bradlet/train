//
//  PlannedLogToast.swift
//  Train
//
//  The "Logged 4 lifts · 🍃 · Undo · Adjust" toast after a one-tap "as
//  planned" log (#26). Undo removes exactly the records written; Adjust
//  swaps them for the whole-day sheet, pre-ticked with the same values; the
//  leaf marks them a light session (or unmarks them). The host owns every
//  action — this file is presentation only.
//

import SwiftUI

extension View {
    /// Shows the as-planned toast at the bottom while `result` is set,
    /// clearing it after a few seconds.
    /// - Parameters:
    ///   - result: The tap being reported; `nil` hides the toast.
    ///   - onUndo: Removes the tap's records.
    ///   - onAdjust: Replaces the tap's records with the whole-day sheet.
    ///   - onSetLight: Marks the tap's records light (`true`) or not.
    func plannedLogToast(
        _ result: Binding<PlannedDayLogResult?>,
        onUndo: @escaping (PlannedDayLogResult) -> Void,
        onAdjust: @escaping (PlannedDayLogResult) -> Void,
        onSetLight: @escaping (PlannedDayLogResult, Bool) -> Void
    ) -> some View {
        modifier(PlannedLogToastModifier(result: result, onUndo: onUndo, onAdjust: onAdjust, onSetLight: onSetLight))
    }
}

/// The toast's content; the shared `.toast` owns the overlay and the clock.
private struct PlannedLogToastModifier: ViewModifier {
    @Binding var result: PlannedDayLogResult?
    let onUndo: (PlannedDayLogResult) -> Void
    let onAdjust: (PlannedDayLogResult) -> Void
    let onSetLight: (PlannedDayLogResult, Bool) -> Void

    func body(content: Content) -> some View {
        content.toast($result) { shown in
            ToastCapsule {
                Label(shown.message, systemImage: "dumbbell.fill")
                    .accessibilityIdentifier("plannedLog.message")
                Spacer(minLength: 8)
                Button {
                    onSetLight(shown, !shown.isLight)
                } label: {
                    Image(systemName: shown.isLight ? "leaf.fill" : "leaf")
                        .foregroundStyle(Color.lightSession)
                }
                .accessibilityLabel(shown.isLight ? "Light session, tap to unmark" : "Mark Light")
                .accessibilityIdentifier("plannedLog.light")
                Button("Undo") {
                    result = nil
                    onUndo(shown)
                }
                .accessibilityIdentifier("plannedLog.undo")
                Button("Adjust") {
                    result = nil
                    onAdjust(shown)
                }
                .accessibilityIdentifier("plannedLog.adjust")
            }
        }
    }
}
