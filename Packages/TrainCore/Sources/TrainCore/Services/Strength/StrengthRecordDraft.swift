//
//  StrengthRecordDraft.swift
//  TrainCore
//
//  A strength record being entered: text → value parsing and the ± nudge (#14).
//

import Foundation

/// Form state for one strength record, and the parse from text fields to a
/// `StrengthRecord`. Kept free of SwiftUI so it can be unit-tested.
public struct StrengthRecordDraft: Equatable {
    /// What the entered value parsed to.
    public enum Entry: Equatable {
        /// Blank: logged as done with no number.
        case done
        /// A positive value in the metric's internal unit.
        case value(Double)
        /// Text that isn't a positive number for the metric.
        case invalid
    }

    /// The metric being recorded.
    public var metric: LiftMetric
    /// The day the session was performed.
    public var date: Date = Date()
    /// Value text for weight, reps and distance, in display units.
    public var valueText: String = ""
    /// Minutes text, for time.
    public var minutesText: String = ""
    /// Seconds text, for time.
    public var secondsText: String = ""
    /// What the value represents (weight and reps only).
    public var measurement: LiftMeasurement = .starting
    /// Sets text, for reps ("3" × 12). Blank records no sets.
    public var setsText: String = ""
    /// Optional notes.
    public var notes: String = ""
    /// Whether the athlete marks this a light session: target nudges
    /// ignore it, and Progress labels it (TRAINING_PLAN_RESEARCH.md §2.5).
    public var isLight: Bool = false

    /// A blank draft for a metric.
    /// - Parameters:
    ///   - metric: The metric being recorded.
    ///   - date: The day the session was performed.
    public init(metric: LiftMetric, date: Date = Date()) {
        self.metric = metric
        self.date = date
    }

    /// A draft seeded from the lift's last session.
    /// - Parameters:
    ///   - metric: The metric being recorded.
    ///   - prefill: The starting measurement and value.
    ///   - useMetricUnits: Whether to show the value in metric units.
    ///   - date: The day the session was performed.
    public init(metric: LiftMetric, prefill: StrengthPrefill, useMetricUnits: Bool, date: Date = Date()) {
        self.init(metric: metric, date: date)
        self.measurement = prefill.measurement
        if metric == .reps, let sets = prefill.sets { setsText = String(sets) }
        if let value = prefill.value {
            setValue(stored: value, useMetricUnits: useMetricUnits)
        }
    }

    /// Writes a stored value into the text fields, in display units: whole
    /// numbers without decimals, otherwise one decimal; time as minutes and
    /// seconds.
    /// - Parameters:
    ///   - stored: The value in the metric's internal unit.
    ///   - useMetricUnits: Whether to show it in metric units.
    public mutating func setValue(stored: Double, useMetricUnits: Bool) {
        switch metric {
        case .time:
            let total = Int(stored.rounded())
            minutesText = String(total / 60)
            secondsText = String(total % 60)
        case .reps:
            valueText = String(Int(stored.rounded()))
        case .weight, .distance:
            let display = (metric.displayValue(fromStored: stored, metric: useMetricUnits) * 10).rounded() / 10
            valueText = display.truncatingRemainder(dividingBy: 1) == 0
                ? String(format: "%.0f", display)
                : String(format: "%.1f", display)
        }
    }

    /// Steps the value by whole increments of `LiftMetric.stepIncrement`.
    /// A blank or invalid value counts as zero, and the result never drops
    /// below one step — the stepper is for numbers; blank is how "done" is
    /// logged.
    /// - Parameters:
    ///   - steps: Increments to add (negative to subtract).
    ///   - useMetricUnits: Whether the value is shown in metric units.
    public mutating func nudge(by steps: Int, useMetricUnits: Bool) {
        let step = metric.stepIncrement(metric: useMetricUnits)
        let current: Double
        if case .value(let stored) = entry(useMetricUnits: useMetricUnits) {
            current = metric.displayValue(fromStored: stored, metric: useMetricUnits)
        } else {
            current = 0
        }
        let next = Swift.max(current + Double(steps) * step, step)
        setValue(stored: metric.storedValue(fromDisplay: next, metric: useMetricUnits), useMetricUnits: useMetricUnits)
    }

    /// Parses the entered value into the metric's internal unit.
    /// - Parameter useMetricUnits: Whether the value was entered in metric.
    public func entry(useMetricUnits: Bool) -> Entry {
        switch metric {
        case .time:
            return timeEntry()
        case .reps:
            let text = valueText.trimmingCharacters(in: .whitespaces)
            if text.isEmpty { return .done }
            guard let reps = Int(text), reps > 0 else { return .invalid }
            return .value(Double(reps))
        case .weight, .distance:
            let text = valueText.trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: ",", with: ".")
            if text.isEmpty { return .done }
            guard let display = Double(text), display > 0, display.isFinite else { return .invalid }
            return .value(metric.storedValue(fromDisplay: display, metric: useMetricUnits))
        }
    }

    /// Minutes and seconds to total seconds. Both blank is done; seconds
    /// alone may exceed 59 (e.g. "90"), but not alongside minutes.
    private func timeEntry() -> Entry {
        let minutesRaw = minutesText.trimmingCharacters(in: .whitespaces)
        let secondsRaw = secondsText.trimmingCharacters(in: .whitespaces)
        if minutesRaw.isEmpty && secondsRaw.isEmpty { return .done }
        guard let minutes = minutesRaw.isEmpty ? 0 : Int(minutesRaw),
              let seconds = secondsRaw.isEmpty ? 0 : Int(secondsRaw),
              minutes >= 0, seconds >= 0,
              minutesRaw.isEmpty || seconds < 60
        else { return .invalid }
        let total = minutes * 60 + seconds
        return total > 0 ? .value(Double(total)) : .invalid
    }

    /// The sets entered for a reps lift; `nil` when blank, invalid (which
    /// `canSave` blocks) or for another metric.
    public var sets: Int? {
        guard metric == .reps else { return nil }
        return Int(setsText.trimmingCharacters(in: .whitespaces)).flatMap { $0 > 0 ? $0 : nil }
    }

    /// Whether the sets text is blank or a positive whole number.
    private var setsAreValid: Bool {
        guard metric == .reps else { return true }
        let text = setsText.trimmingCharacters(in: .whitespaces)
        return text.isEmpty || sets != nil
    }

    /// Steps the sets by whole sets, never below one.
    /// - Parameter steps: Sets to add (negative to subtract).
    public mutating func nudgeSets(by steps: Int) {
        setsText = String(Swift.max((sets ?? 0) + steps, 1))
    }

    /// Whether the form can be saved: blank or a valid positive value, and
    /// blank or valid sets.
    /// - Parameter useMetricUnits: Whether the value was entered in metric.
    public func canSave(useMetricUnits: Bool) -> Bool {
        entry(useMetricUnits: useMetricUnits) != .invalid && setsAreValid
    }

    /// Builds the record, or `nil` when the entered value is invalid. A
    /// value-less record carries no measurement.
    /// - Parameters:
    ///   - liftKey: The lift the record belongs to.
    ///   - slotID: The card it was logged from.
    ///   - useMetricUnits: Whether the value was entered in metric.
    public func makeRecord(liftKey: String, slotID: UUID?, useMetricUnits: Bool) -> StrengthRecord? {
        guard setsAreValid else { return nil }
        let value: Double?
        switch entry(useMetricUnits: useMetricUnits) {
        case .invalid: return nil
        case .done: value = nil
        case .value(let parsed): value = parsed
        }
        let record = StrengthRecord(
            liftKey: liftKey,
            slotID: slotID,
            date: date,
            value: value,
            metric: metric,
            measurement: value == nil ? nil : measurement,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            sets: value == nil ? nil : sets
        )
        record.isLight = isLight
        return record
    }
}
