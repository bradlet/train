//
//  SessionTimeEstimate.swift
//  TrainCore
//
//  How long a lift day takes, roughly, for plans written around a time
//  budget (research §2.7, hallmark H13). Pure.
//

import Foundation

/// A rough lift-day duration from sets, work time and rest, with superset
/// pairs resting once per round.
///
/// Until cards can be paired (#41), a pair is read from the item notes'
/// label: "A1: …" and "A2: …" on the same day form one superset.
public enum SessionTimeEstimate {

    /// Seconds of work per set.
    public static let workSeconds = 45.0
    /// Rest after a straight set.
    public static let restSeconds = 90.0
    /// Rest after each round of a superset pair.
    public static let pairRestSeconds = 75.0
    /// Moving from one exercise of a pair to the other.
    public static let transitionSeconds = 15.0
    /// Warm-up, once per day.
    public static let warmUpSeconds = 180.0

    /// The superset label an item's notes open with ("A1", "B2"), if any.
    /// - Parameter item: A strength item.
    public static func pairLabel(_ item: PresetStrengthItem) -> (group: Character, slot: Character)? {
        guard let notes = item.notes, notes.count >= 2 else { return nil }
        let chars = Array(notes.prefix(3))
        guard chars[0].isUppercase, chars[0].isLetter, chars[1] == "1" || chars[1] == "2" else { return nil }
        if chars.count == 3, chars[2].isLetter || chars[2].isNumber { return nil }
        return (chars[0], chars[1])
    }

    /// Estimated minutes for one day's items, warm-up included; 0 for no items.
    /// - Parameter items: The day's strength items.
    public static func minutes(_ items: [PresetStrengthItem]) -> Double {
        guard !items.isEmpty else { return 0 }
        var seconds = warmUpSeconds
        var paired = Set<String>()
        for item in items where !paired.contains(item.id) {
            let sets = Double(max(item.sets ?? 1, 1))
            if let label = pairLabel(item),
               let partner = items.first(where: { other in
                   other.id != item.id && !paired.contains(other.id)
                       && pairLabel(other).map { $0.group == label.group && $0.slot != label.slot } == true
               }) {
                let rounds = max(sets, Double(max(partner.sets ?? 1, 1)))
                seconds += rounds * (2 * workSeconds + transitionSeconds + pairRestSeconds)
                paired.formUnion([item.id, partner.id])
            } else {
                seconds += sets * (workSeconds + restSeconds)
                paired.insert(item.id)
            }
        }
        return seconds / 60
    }

    /// Estimated minutes per lift day (day index → minutes), days with no items left out.
    /// - Parameter strength: A preset's strength track.
    public static func byDay(_ strength: PresetStrength) -> [Int: Double] {
        Dictionary(grouping: strength.base, by: \.day).mapValues(minutes)
    }
}
