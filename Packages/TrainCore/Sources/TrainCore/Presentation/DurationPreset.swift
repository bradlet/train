//
//  DurationPreset.swift
//  TrainCore
//
//  The 30/45/60-minute presets above every cardio duration editor.
//

import Foundation

/// A common cardio session length offered as a one-tap pill above the
/// duration wheels. Picking one sets the wheels; the athlete fine-tunes
/// from there.
public struct DurationPreset: Identifiable, Equatable {
    /// The preset's length in whole minutes.
    public let minutes: Int

    public var id: Int { minutes }

    /// The pills shown above every duration editor, shortest first.
    public static let common: [DurationPreset] = [30, 45, 60].map(DurationPreset.init(minutes:))

    /// The pill's label in minutes, e.g. "30m" or "60m", so the set reads
    /// as one scale.
    public var label: String { "\(minutes)m" }

    /// The preset split into the wheels' hours, minutes and seconds.
    public var components: (hours: Int, minutes: Int, seconds: Int) {
        (minutes / 60, minutes % 60, 0)
    }

    /// Whether the wheels currently show exactly this preset.
    /// - Parameters:
    ///   - hours: The hours wheel's value.
    ///   - minutes: The minutes wheel's value.
    ///   - seconds: The seconds wheel's value.
    public func matches(hours: Int, minutes: Int, seconds: Int) -> Bool {
        hours * 3600 + minutes * 60 + seconds == self.minutes * 60
    }

    /// Creates a value from each stored property (the memberwise initializer,
    /// made public for the app).
    public init(
        minutes: Int
    ) {
        self.minutes = minutes
    }
}
