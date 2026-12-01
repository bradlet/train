//
//  VoiceAutoSendTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - Hands-free voice auto-send

struct VoiceAutoSendTests {

    @Test func quietWindowIsShortOnceSpeechArrives() {
        #expect(VoiceAutoSend.quietWindow(for: "ran 5 miles") == VoiceAutoSend.silenceWindow)
        #expect(VoiceAutoSend.quietWindow(for: "  ") == VoiceAutoSend.noSpeechTimeout)
        #expect(VoiceAutoSend.silenceWindow < VoiceAutoSend.noSpeechTimeout)
    }

    @Test func speechThenPauseFinishes() {
        #expect(VoiceAutoSend.captureAction(transcript: "ran 5 miles", quietFor: .milliseconds(1500)) == .finish)
        #expect(VoiceAutoSend.captureAction(transcript: "ran 5 miles", quietFor: .seconds(3)) == .finish)
    }

    @Test func speechWithShortPauseKeepsListening() {
        #expect(VoiceAutoSend.captureAction(transcript: "ran 5", quietFor: .milliseconds(1499)) == .keepListening)
    }

    @Test func silenceGivesUpOnlyAfterTimeout() {
        #expect(VoiceAutoSend.captureAction(transcript: "", quietFor: .seconds(2)) == .keepListening)
        #expect(VoiceAutoSend.captureAction(transcript: " \n", quietFor: .seconds(7)) == .keepListening)
        #expect(VoiceAutoSend.captureAction(transcript: "", quietFor: .seconds(8)) == .giveUp)
    }

    @Test func sendsOnlyWhenArmedStoppedReadyAndNonBlank() {
        #expect(VoiceAutoSend.shouldSend(draft: "hi", isArmed: true, isRecording: false, canSend: true))
        #expect(!VoiceAutoSend.shouldSend(draft: "hi", isArmed: false, isRecording: false, canSend: true))
        #expect(!VoiceAutoSend.shouldSend(draft: "hi", isArmed: true, isRecording: true, canSend: true))
        #expect(!VoiceAutoSend.shouldSend(draft: "hi", isArmed: true, isRecording: false, canSend: false))
        #expect(!VoiceAutoSend.shouldSend(draft: "  ", isArmed: true, isRecording: false, canSend: true))
    }

    @Test func waitingForCoachOnlyWhenFinishedButModelNotReady() {
        #expect(VoiceAutoSend.isWaitingForCoach(draft: "hi", isArmed: true, isRecording: false, canSend: false))
        #expect(!VoiceAutoSend.isWaitingForCoach(draft: "hi", isArmed: true, isRecording: false, canSend: true))
        #expect(!VoiceAutoSend.isWaitingForCoach(draft: "hi", isArmed: true, isRecording: true, canSend: false))
        #expect(!VoiceAutoSend.isWaitingForCoach(draft: "hi", isArmed: false, isRecording: false, canSend: false))
        #expect(!VoiceAutoSend.isWaitingForCoach(draft: "", isArmed: true, isRecording: false, canSend: false))
    }
}
