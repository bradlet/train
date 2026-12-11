//
//  SessionTimeEstimate.swift
//  TrainCore
//
//  How long a lift day takes, roughly, for plans written around a time
//  budget (research §2.7, hallmark H13). Pure.
//

import Foundation

/// A rough lift-day duration from sets, work time and rest, with each
/// superset resting once per round.
///
/// A superset is the items sharing a `superset` key (#41). Older files
/// mark pairs in the notes instead ("A1: …" and "A2: …" on the same day),
/// which still count.
public enum SessionTimeEstimate {

    /// Seconds of work per set.
    public static let workSeconds = 45.0
    /// Rest after a straight set.
    public static let restSeconds = 90.0
    /// Rest after each round of a superset.
    public static let pairRestSeconds = 75.0
    /// Moving from one exercise of a superset to the next.
    public static let transitionSeconds = 15.0
    /// Warm-up, once per day.
    public static let warmUpSeconds = 180.0

    /// The superset label an item's notes open with ("A1", "B2"), if any:
    /// the older way of marking a pair.
    /// - Parameter item: A strength item.
    public static func pairLabel(_ item: PresetStrengthItem) -> (group: Character, slot: Character)? {
        guard let notes = item.notes, notes.count >= 2 else { return nil }
        let chars = Array(notes.prefix(3))
        guard chars[0].isUppercase, chars[0].isLetter, chars[1] == "1" || chars[1] == "2" else { return nil }
        if chars.count == 3, chars[2].isLetter || chars[2].isNumber { return nil }
        return (chars[0], chars[1])
    }

    /// The day's supersets: items sharing a `superset` key (two or more),
    /// else pairs labelled in the notes.
    public static func supersets(_ items: [PresetStrengthItem]) -> [[PresetStrengthItem]] {
        var groups: [[PresetStrengthItem]] = []
        var used = Set<String>()
        for item in items where !used.contains(item.id) {
            if let key = item.superset {
                let members = items.filter { $0.superset == key }
                if members.count > 1 {
                    groups.append(members)
                    used.formUnion(members.map(\.id))
                }
            } else if item.superset == nil, let label = pairLabel(item),
                      let partner = items.first(where: { other in
                          other.id != item.id && other.superset == nil && !used.contains(other.id)
                              && pairLabel(other).map { $0.group == label.group && $0.slot != label.slot } == true
                      }) {
                groups.append([item, partner])
                used.formUnion([item.id, partner.id])
            }
        }
        return groups
    }

    /// Estimated minutes for one day's items, warm-up included; 0 for no items.
    /// - Parameter items: The day's strength items.
    public static func minutes(_ items: [PresetStrengthItem]) -> Double {
        guard !items.isEmpty else { return 0 }
        var seconds = warmUpSeconds
        var grouped = Set<String>()
        for group in supersets(items) {
            let rounds = Double(group.map { max($0.sets ?? 1, 1) }.max() ?? 1)
            let count = Double(group.count)
            seconds += rounds * (count * workSeconds + (count - 1) * transitionSeconds + pairRestSeconds)
            grouped.formUnion(group.map(\.id))
        }
        for item in items where !grouped.contains(item.id) {
            seconds += Double(max(item.sets ?? 1, 1)) * (workSeconds + restSeconds)
        }
        return seconds / 60
    }

    /// Estimated minutes per lift day (day index → minutes), days with no items left out.
    /// - Parameter strength: A preset's strength track.
    public static func byDay(_ strength: PresetStrength) -> [Int: Double] {
        Dictionary(grouping: strength.base, by: \.day).mapValues(minutes)
    }
}
