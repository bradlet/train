//
//  ProgressPills.swift
//  TrainCore
//
//  Which pills the athlete keeps in Cardio → Progress's scope row, after
//  the fixed Training and All. Any family or single type can be pinned and
//  ordered, so whatever cardio the athlete cares about is one tap from
//  being isolated in the charts. Until they edit the row it shows today's
//  default: each family present in their history.
//
//  Stored per device in `@AppStorage` (a UI preference, never synced) as a
//  JSON array of `TrainingScope` raw values. An empty string means "never
//  configured", which is distinct from "[]", every pill unpinned. Pure and
//  unit-tested.
//

import Foundation

/// The athlete's pinned scope pills.
public enum ProgressPills {
    /// The `@AppStorage` key for the encoded pills.
    public static let storageKey = "cardioProgressPills"

    /// The pills to show. A stored list is parsed, keeping only family and
    /// type scopes and dropping unknown values and repeats. With nothing
    /// stored, it falls back to `defaultPills(in:)`.
    /// - Parameters:
    ///   - raw: The stored string (`""` when never configured).
    ///   - exercises: The athlete's recorded exercises, for the default.
    public static func pinned(raw: String, exercises: [Exercise]) -> [TrainingScope] {
        guard !raw.isEmpty else { return defaultPills(in: exercises) }
        guard let values = try? JSONDecoder().decode([String].self, from: Data(raw.utf8)) else {
            return defaultPills(in: exercises)
        }
        var seen = Set<TrainingScope>()
        return values.compactMap(TrainingScope.init(rawValue:)).filter { scope in
            isPinnable(scope) && seen.insert(scope).inserted
        }
    }

    /// The default row: every family present in the history, in family order.
    /// - Parameter exercises: The athlete's recorded exercises.
    public static func defaultPills(in exercises: [Exercise]) -> [TrainingScope] {
        TrainingScope.families(in: exercises).map(TrainingScope.family)
    }

    /// Encodes pills for storage. Training and All are fixed, so they are
    /// never written.
    /// - Parameter pills: The pills in display order.
    public static func encoded(_ pills: [TrainingScope]) -> String {
        let values = pills.filter(isPinnable).map(\.rawValue)
        guard let data = try? JSONEncoder().encode(values) else { return "[]" }
        return String(decoding: data, as: UTF8.self)
    }

    /// Pins `scope` at the end of the row, or unpins it if it's already there.
    /// Training and All can't be toggled.
    /// - Parameters:
    ///   - scope: The family or type pill.
    ///   - pills: The current pills.
    public static func toggled(_ scope: TrainingScope, in pills: [TrainingScope]) -> [TrainingScope] {
        guard isPinnable(scope) else { return pills }
        return pills.contains(scope) ? pills.filter { $0 != scope } : pills + [scope]
    }

    /// Reorders pills, as a `List`'s `onMove` reports it.
    /// - Parameters:
    ///   - pills: The current pills.
    ///   - source: The offsets being moved.
    ///   - destination: The offset to move them before.
    public static func moved(_ pills: [TrainingScope], from source: IndexSet, to destination: Int) -> [TrainingScope] {
        var result = pills
        let moving = source.sorted().map { result[$0] }
        for index in source.sorted(by: >) { result.remove(at: index) }
        let insertAt = destination - source.filter { $0 < destination }.count
        result.insert(contentsOf: moving, at: min(max(insertAt, 0), result.count))
        return result
    }

    /// The selection to keep once the pills change. Training and All always
    /// survive, as does a pinned pill. So does a type drilled into from a
    /// pinned family's menu. Anything else falls back to Training.
    /// - Parameters:
    ///   - scope: The current selection.
    ///   - pills: The pills now shown.
    public static func selection(keeping scope: TrainingScope, pinned pills: [TrainingScope]) -> TrainingScope {
        switch scope {
        case .training, .all:
            return scope
        case .family:
            return pills.contains(scope) ? scope : .training
        case .type(let type):
            return pills.contains(scope) || pills.contains(.family(type.family)) ? scope : .training
        }
    }

    /// Whether a scope can be a pill: families and types only.
    private static func isPinnable(_ scope: TrainingScope) -> Bool {
        switch scope {
        case .family, .type: return true
        case .training, .all: return false
        }
    }
}
