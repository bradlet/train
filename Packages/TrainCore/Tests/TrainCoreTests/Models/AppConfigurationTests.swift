//
//  AppConfigurationTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - AppConfiguration Tests

struct AppConfigurationTests {

    private func makeContext() throws -> ModelContext {
        let container = TrainSchema.makeInMemoryContainer()
        return ModelContext(container)
    }

    @Test func currentCreatesDefaultIfMissing() throws {
        let context = try makeContext()
        let config = AppConfiguration.current(in: context)
        #expect(config.useMetricUnits == false)
    }

    @Test func currentReturnsSameInstance() throws {
        let context = try makeContext()
        let config1 = AppConfiguration.current(in: context)
        config1.useMetricUnits = true
        let config2 = AppConfiguration.current(in: context)
        #expect(config2.useMetricUnits == true)
    }

    @Test func weekStartDayDefaultsToMonday() throws {
        let config = AppConfiguration()
        #expect(config.weekStartDay == 2)
        #expect(AppConfiguration.defaultWeekStartDay == 2)
    }

    @Test func weekStartDayAcceptsExplicitValue() throws {
        let config = AppConfiguration(weekStartDay: 1)
        #expect(config.weekStartDay == 1)
    }

    @Test func weekStartDayPersistsDefaultForNewConfiguration() throws {
        let context = try makeContext()
        _ = AppConfiguration.current(in: context)
        try context.save()
        let fetched = AppConfiguration.current(in: context)
        #expect(fetched.weekStartDay == 2)
    }

    @Test func weekStartDayPersists() throws {
        let context = try makeContext()
        let config = AppConfiguration.current(in: context)
        config.weekStartDay = 3
        try context.save()
        let fetched = AppConfiguration.current(in: context)
        #expect(fetched.weekStartDay == 3)
    }
}
