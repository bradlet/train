//
//  VoiceDraftTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - Voice draft composition

struct VoiceDraftTests {

    @Test func emptyPrefixYieldsTheTranscript() {
        #expect(VoiceDraft.compose(prefix: "", transcript: "hello coach") == "hello coach")
    }

    @Test func blankTranscriptKeepsTheTypedTextUntouched() {
        // Not even trimmed: starting the mic must never rewrite typed text.
        #expect(VoiceDraft.compose(prefix: "typed draft ", transcript: "   ") == "typed draft ")
    }

    @Test func prefixAndTranscriptJoinWithExactlyOneSpace() {
        #expect(VoiceDraft.compose(prefix: "two questions", transcript: "first one") == "two questions first one")
    }

    @Test func trailingWhitespaceInPrefixCollapsesIntoTheJoin() {
        #expect(VoiceDraft.compose(prefix: "typed  ", transcript: "spoken") == "typed spoken")
    }

    @Test func emptyDraftStaysEmpty() {
        #expect(VoiceDraft.compose(prefix: "", transcript: "") == "")
    }
}
