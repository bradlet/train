//
//  CoachLaunchRouterTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Coach launch router

@MainActor
struct CoachLaunchRouterTests {

    @Test func startsEmpty() {
        #expect(CoachLaunchRouter().pending == nil)
    }

    @Test func routeSetsPending() {
        let router = CoachLaunchRouter()
        router.route(.voice(autoSend: true))
        #expect(router.pending == .voice(autoSend: true))
    }

    @Test func consumeReturnsAndClears() {
        let router = CoachLaunchRouter()
        router.route(.message("hello"))
        #expect(router.consume() == .message("hello"))
        #expect(router.pending == nil)
        #expect(router.consume() == nil)
    }

    @Test func laterRouteReplacesUnconsumedOne() {
        let router = CoachLaunchRouter()
        router.route(.voice(autoSend: true))
        router.route(.message("newer"))
        #expect(router.consume() == .message("newer"))
    }
}
