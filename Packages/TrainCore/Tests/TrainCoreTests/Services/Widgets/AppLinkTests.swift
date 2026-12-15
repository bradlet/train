//
//  AppLinkTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

@Suite("AppLink")
struct AppLinkTests {

    @Test("The Home link is the literal the widget opens")
    func homeLiteral() {
        #expect(AppLink.home.absoluteString == "com.bradlet.train://home")
    }

    @Test("isHome accepts the Home link, with or without a trailing slash")
    func acceptsHome() {
        #expect(AppLink.isHome(AppLink.home))
        #expect(AppLink.isHome(URL(string: "com.bradlet.train://home/")!))
        #expect(AppLink.isHome(URL(string: "COM.BRADLET.TRAIN://HOME")!))
    }

    @Test("isHome rejects other links")
    func rejectsOthers() {
        #expect(!AppLink.isHome(URL(string: "com.bradlet.train://coach/voice")!))
        #expect(!AppLink.isHome(URL(string: "com.bradlet.train://home/extra")!))
        #expect(!AppLink.isHome(URL(string: "other://home")!))
        #expect(!AppLink.isHome(URL(string: "https://bradlet.com/home")!))
    }
}

@Suite("AppGroup")
struct AppGroupTests {

    @Test("The group id matches the entitlements")
    func identifier() {
        #expect(AppGroup.identifier == "group.com.bradlet.train")
    }
}
