//
//  TodayWidgetStoreTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

@Suite("TodayWidgetStore")
struct TodayWidgetStoreTests {

    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("today-widget-\(UUID().uuidString).json")
    }

    private func snapshot(generatedAt: Date = Date(timeIntervalSince1970: 1_000), lifts: Int = 3, metric: Bool = false) -> TodayWidgetSnapshot {
        TodayWidgetSnapshot(
            generatedAt: generatedAt,
            metric: metric,
            days: [
                .init(
                    date: Date(timeIntervalSince1970: 0),
                    cardio: [.init(type: .bike, plannedMiles: 20, plannedSeconds: 3_600, doneMiles: 18.5, doneSeconds: 3_500)],
                    liftsPlanned: lifts,
                    liftsDone: 1
                )
            ]
        )
    }

    @Test("Round-trips a snapshot")
    func roundTrip() throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(try TodayWidgetStore.write(snapshot(), to: url))
        #expect(TodayWidgetStore.read(from: url) == snapshot())
    }

    @Test("Skips the write when only the generation time differs")
    func unchangedSkips() throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try TodayWidgetStore.write(snapshot(), to: url)
        #expect(try !TodayWidgetStore.write(snapshot(generatedAt: Date(timeIntervalSince1970: 9_999)), to: url))
        #expect(try TodayWidgetStore.write(snapshot(lifts: 4), to: url))
        #expect(try TodayWidgetStore.write(snapshot(lifts: 4, metric: true), to: url))
        #expect(TodayWidgetStore.read(from: url)?.metric == true)
    }

    @Test("Reads nothing from a missing or corrupt file")
    func missingOrCorrupt() throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(TodayWidgetStore.read(from: url) == nil)
        try Data("not json".utf8).write(to: url)
        #expect(TodayWidgetStore.read(from: url) == nil)
    }

    @Test("The default file sits in the App Group under its own name")
    func defaultURL() {
        #expect(TodayWidgetStore.fileName == "today-widget.json")
        if let url = TodayWidgetStore.defaultURL {
            #expect(url.lastPathComponent == TodayWidgetStore.fileName)
        }
    }
}
