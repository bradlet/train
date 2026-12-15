//
//  TodayWidgetPublisher.swift
//  Train
//
//  Keeps the Today widget's snapshot current. Training changes are picked up
//  from `ModelContext.didSave` (like `SyncEngine`), so every save path
//  refreshes the widget without a hook at the call site; the app also
//  publishes when it comes to the foreground, goes to the background, and
//  when the day changes.
//

import Foundation
import Observation
import SwiftData
import WidgetKit

/// Writes `TodayWidgetSnapshot` to the App Group and reloads the widget.
@MainActor
@Observable
final class TodayWidgetPublisher {

    /// Where the snapshot goes; `nil` publishes nothing (UI tests, or a
    /// build without the App Group).
    let fileURL: URL?
    /// Quiet period after a save before publishing.
    let debounce: Duration
    /// Reloads the widget's timeline after a change.
    @ObservationIgnored private let reloadWidget: () -> Void

    @ObservationIgnored private weak var modelContainer: ModelContainer?
    @ObservationIgnored private var debounceTask: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    /// The models whose saves change what the widget shows.
    nonisolated static let entityNames: Set<String> = [
        "Exercise", "StrengthExercise", "StrengthRecord", "StrengthWeekOverride", "AppConfiguration",
    ]

    /// A publisher.
    /// - Parameters:
    ///   - fileURL: The snapshot file; the App Group's by default.
    ///   - debounce: Quiet period after a save.
    ///   - reloadWidget: Reloads the widget; WidgetKit's by default.
    init(
        fileURL: URL? = TodayWidgetStore.defaultURL,
        debounce: Duration = .seconds(1),
        reloadWidget: @escaping () -> Void = {
            WidgetCenter.shared.reloadTimelines(ofKind: TodayWidgetSnapshot.widgetKind)
        }
    ) {
        self.fileURL = fileURL
        self.debounce = debounce
        self.reloadWidget = reloadWidget
    }

    /// Starts watching saves and the day changing, and publishes once.
    /// - Parameters:
    ///   - modelContainer: The app's container.
    ///   - observesChanges: Whether to watch saves and day changes. Tests
    ///     that drive the publisher by hand turn it off.
    func attach(modelContainer: ModelContainer, observesChanges: Bool = true) {
        self.modelContainer = modelContainer
        if observesChanges, observers.isEmpty {
            let center = NotificationCenter.default
            observers.append(center.addObserver(forName: ModelContext.didSave, object: nil, queue: .main) { [weak self] note in
                guard TodayWidgetPublisher.touchesToday(note.userInfo) else { return }
                MainActor.assumeIsolated { self?.requestPublish() }
            })
            observers.append(center.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { _ = self?.publish() }
            })
        }
        publish()
    }

    /// Publishes `debounce` after the last call; calls inside the window
    /// collapse into one.
    func requestPublish() {
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            guard let self else { return }
            try? await Task.sleep(for: self.debounce)
            if Task.isCancelled { return }
            self.debounceTask = nil
            self.publish()
        }
    }

    /// Builds today's snapshot now, writes it if it changed, and reloads the
    /// widget when it did.
    /// - Parameter now: The current time.
    /// - Returns: Whether the snapshot changed.
    @discardableResult
    func publish(now: Date = Date()) -> Bool {
        guard let fileURL, let modelContainer else { return false }
        let context = ModelContext(modelContainer)
        let configuration = (try? context.fetch(FetchDescriptor<AppConfiguration>()))?.first
        let firstWeekday = min(max(configuration?.weekStartDay ?? AppConfiguration.defaultWeekStartDay, 1), 7)

        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: TodayWidgetSnapshot.dayCount, to: start) ?? start
        // Only what the window can show: its days' cardio, and records from
        // the start of this week (the ✓ reaches back to the week's start).
        let weekStart = now.startOfWeek(firstWeekday: firstWeekday)
        let exercises = (try? context.fetch(FetchDescriptor<Exercise>(
            predicate: #Predicate { $0.date >= start && $0.date < end }
        ))) ?? []
        let records = (try? context.fetch(FetchDescriptor<StrengthRecord>(
            predicate: #Predicate { $0.date >= weekStart }
        ))) ?? []
        let cards = (try? context.fetch(FetchDescriptor<StrengthExercise>())) ?? []
        let overrides = (try? context.fetch(FetchDescriptor<StrengthWeekOverride>())) ?? []

        let snapshot = TodayWidgetSnapshot.build(
            exercises: exercises, cards: cards, records: records, overrides: overrides,
            now: now, firstWeekday: firstWeekday, metric: configuration?.useMetricUnits ?? false
        )
        guard (try? TodayWidgetStore.write(snapshot, to: fileURL)) == true else { return false }
        reloadWidget()
        return true
    }

    /// Whether a `ModelContext.didSave` payload touched what the widget shows.
    /// - Parameter userInfo: The notification's user info.
    nonisolated static func touchesToday(_ userInfo: [AnyHashable: Any]?) -> Bool {
        guard let userInfo else { return false }
        let keys: [ModelContext.NotificationKey] = [.insertedIdentifiers, .updatedIdentifiers, .deletedIdentifiers]
        return keys.contains { key in
            let ids = userInfo[key.rawValue] as? [PersistentIdentifier] ?? []
            return ids.contains { entityNames.contains($0.entityName) }
        }
    }
}
