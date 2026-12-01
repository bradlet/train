//
//  CoachLaunchRouteTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - Coach launch route

struct CoachLaunchRouteTests {

    @Test func voiceURLOpensHandsFreeDictation() {
        // The widget extension spells this literal out; keep it in step.
        let url = URL(string: "com.bradlet.train://coach/voice")!
        #expect(CoachLaunchRoute.entry(from: url) == .voice(autoSend: true))
    }

    @Test func schemeAndHostMatchCaseInsensitively() {
        let url = URL(string: "Com.Bradlet.Train://Coach/Voice")!
        #expect(CoachLaunchRoute.entry(from: url) == .voice(autoSend: true))
    }

    @Test func messageURLDecodesPercentEncoding() {
        let url = URL(string: "com.bradlet.train://coach?message=I%20ran%205%20miles%20%26%20felt%20great")!
        #expect(CoachLaunchRoute.entry(from: url) == .message("I ran 5 miles & felt great"))
    }

    @Test func messageIsTrimmed() {
        let url = URL(string: "com.bradlet.train://coach/?message=%20%20hi%20coach%20")!
        #expect(CoachLaunchRoute.entry(from: url) == .message("hi coach"))
    }

    @Test func blankOrMissingMessageIsRejected() {
        #expect(CoachLaunchRoute.entry(from: URL(string: "com.bradlet.train://coach?message=%20%20")!) == nil)
        #expect(CoachLaunchRoute.entry(from: URL(string: "com.bradlet.train://coach")!) == nil)
    }

    @Test func unknownPathIsRejected() {
        #expect(CoachLaunchRoute.entry(from: URL(string: "com.bradlet.train://coach/history")!) == nil)
    }

    @Test func foreignSchemesAndHostsAreRejected() {
        // The Google sign-in redirect shares onOpenURL and must fall through.
        let oauth = URL(string: "com.googleusercontent.apps.123:/oauth2redirect?code=abc")!
        #expect(CoachLaunchRoute.entry(from: oauth) == nil)
        #expect(CoachLaunchRoute.entry(from: URL(string: "com.bradlet.train://history/voice")!) == nil)
        #expect(CoachLaunchRoute.entry(from: URL(string: "https://coach/voice")!) == nil)
    }

    @Test func urlRoundTripsExternalEntries() throws {
        let entries: [CoachChatEntry] = [.voice(autoSend: true), .message("Tempo run felt hard, 6/10?")]
        for entry in entries {
            let url = try #require(CoachLaunchRoute.url(for: entry))
            #expect(CoachLaunchRoute.entry(from: url) == entry)
        }
    }

    @Test func urlIsNilForInAppOnlyEntries() {
        #expect(CoachLaunchRoute.url(for: .standard) == nil)
        #expect(CoachLaunchRoute.url(for: .voice(autoSend: false)) == nil)
        #expect(CoachLaunchRoute.url(for: .message("   ")) == nil)
    }

    @Test func entryFlags() {
        #expect(!CoachChatEntry.standard.startsWithVoice)
        #expect(!CoachChatEntry.standard.sendsAutomatically)
        #expect(CoachChatEntry.voice(autoSend: false).startsWithVoice)
        #expect(!CoachChatEntry.voice(autoSend: false).sendsAutomatically)
        #expect(CoachChatEntry.voice(autoSend: true).sendsAutomatically)
        #expect(!CoachChatEntry.message("hi").startsWithVoice)
        #expect(CoachChatEntry.message("hi").sendsAutomatically)
    }
}
