//
//  UITestLaunchTests.swift
//  TrainCoreTests
//

import Testing
@testable import TrainCore

struct UITestLaunchTests {
    @Test func aSeededLaunchTurnsAnimationsOff() {
        #expect(UITestLaunch.disablesAnimations(arguments: ["Train", "-uiTestSeed"]))
    }

    @Test func aNormalLaunchKeepsAnimations() {
        #expect(!UITestLaunch.disablesAnimations(arguments: ["Train"]))
        #expect(!UITestLaunch.disablesAnimations(arguments: []))
    }

    @Test func aTestCanKeepAnimations() {
        #expect(!UITestLaunch.disablesAnimations(arguments: ["Train", "-uiTestSeed", "-uiTestAnimations"]))
    }

    @Test func theAnimationsArgumentAloneChangesNothing() {
        #expect(!UITestLaunch.disablesAnimations(arguments: ["Train", "-uiTestAnimations"]))
    }
}
