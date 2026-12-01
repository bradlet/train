//
//  ChartGapStyleTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - ChartGapStyle Tests

struct ChartGapStyleTests {

    private func points(_ values: [Double?]) -> [WeeklyMetricPoint] {
        values.enumerated().map { WeeklyMetricPoint(weekStart: Date(timeIntervalSince1970: Double($0.offset) * 604_800), value: $0.element) }
    }

    @Test func zeroFillsGapsInOneRun() {
        let runs = ChartSeriesBuilder.runs(points([1, nil, 3]), style: .zero)
        #expect(runs.count == 1)
        #expect(runs[0].points.map(\.value) == [1, 0, 3])
    }

    @Test func breakLineSplitsAtGaps() {
        let runs = ChartSeriesBuilder.runs(points([1, nil, 3, 4]), style: .breakLine)
        #expect(runs.map { $0.points.count } == [1, 2])
        #expect(runs.allSatisfy { !$0.isBridge })
        #expect(runs[0].isSingleton)
    }

    @Test func bridgeConnectsRunsWithoutInventingPoints() {
        let runs = ChartSeriesBuilder.runs(points([1, 2, nil, nil, 5]), style: .bridge)
        #expect(runs.map(\.isBridge) == [false, true, false])
        #expect(runs[1].points.map(\.value) == [2, 5], "the bridge spans the last and next real values")
        #expect(runs.flatMap(\.points).allSatisfy { $0.value != nil }, "no missing week is plotted")
        #expect(runs.map(\.id) == [0, 1, 2])
    }

    @Test func noDataNoRuns() {
        #expect(ChartSeriesBuilder.runs(points([nil, nil]), style: .bridge).isEmpty)
        #expect(ChartSeriesBuilder.runs([], style: .zero).isEmpty)
    }

    @Test func symbolPointsCoverDataRunsOnly() {
        let runs = ChartSeriesBuilder.runs(points([1, 2, nil, 4, nil, 6, 7]), style: .bridge)
        let marked = ChartSeriesBuilder.symbolPoints(runs, showsSymbols: true)
        #expect(marked.map(\.value) == [1, 2, 6, 7], "bridges and the singleton (4) get no symbol dot")
        #expect(Set(marked.map(\.id)).count == marked.count, "each dot is drawn once, so ForEach ids stay unique")
    }

    @Test func symbolPointsEmptyWhenSymbolsOff() {
        let runs = ChartSeriesBuilder.runs(points([1, 2, 3]), style: .zero)
        #expect(ChartSeriesBuilder.symbolPoints(runs, showsSymbols: false).isEmpty)
        #expect(ChartSeriesBuilder.symbolPoints([], showsSymbols: true).isEmpty)
    }
}
