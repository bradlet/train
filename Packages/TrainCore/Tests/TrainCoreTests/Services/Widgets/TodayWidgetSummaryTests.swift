//
//  TodayWidgetSummaryTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

@Suite("TodayWidgetSummary")
struct TodayWidgetSummaryTests {
    private typealias Cardio = TodayWidgetSnapshot.Cardio

    private func summary(_ cardio: [Cardio] = [], lifts: Int = 0, done: Int = 0, metric: Bool = false) -> TodayWidgetSummary {
        TodayWidgetSummary(day: .init(date: Date(), cardio: cardio, liftsPlanned: lifts, liftsDone: done), metric: metric)
    }

    private func planned(_ type: ExerciseType, miles: Double = 5, seconds: Int = 2_700) -> Cardio {
        Cardio(type: type, plannedMiles: miles, plannedSeconds: seconds)
    }

    private func done(_ type: ExerciseType, miles: Double = 5, seconds: Int = 2_700) -> Cardio {
        Cardio(type: type, plannedMiles: miles, plannedSeconds: seconds, doneMiles: miles, doneSeconds: seconds)
    }

    // MARK: - State

    @Test("Nothing planned is a rest day")
    func rest() {
        let rest = summary()
        #expect(rest.state == .rest && rest.cardio == .none && rest.strength == .none)
        #expect(rest.accessibilityLabel == "Today: rest day.")
    }

    @Test("Everything recorded is all done; anything left is in progress")
    func states() {
        #expect(summary([done(.run)], lifts: 3, done: 3).state == .allDone)
        #expect(summary([done(.run)]).state == .allDone)
        #expect(summary(lifts: 2, done: 2).state == .allDone)
        #expect(summary([done(.run)], lifts: 3, done: 2).state == .inProgress)
        #expect(summary([planned(.run)], lifts: 3, done: 3).state == .inProgress)
    }

    // MARK: - One session

    @Test("One session shows distance then duration")
    func singleDistanceAndDuration() {
        #expect(summary([planned(.longRun, miles: 10, seconds: 5_400)]).cardio
                == .single(type: .longRun, primary: "10.0 mi", secondary: "1h 30m", isDone: false))
    }

    @Test("Metric shows kilometres")
    func singleMetric() {
        guard case .single(_, let primary, _, _) = summary([planned(.run, miles: 5)], metric: true).cardio else {
            Issue.record("expected one session"); return
        }
        #expect(primary == "8.05 km")
    }

    @Test("Distance only names the type underneath; duration only leads with time")
    func singlePartialTargets() {
        #expect(summary([planned(.bike, miles: 20, seconds: 0)]).cardio
                == .single(type: .bike, primary: "20.0 mi", secondary: "Bike", isDone: false))
        #expect(summary([planned(.swim, miles: 0, seconds: 1_800)]).cardio
                == .single(type: .swim, primary: "30 min", secondary: "Swim", isDone: false))
        #expect(summary([planned(.elliptical, miles: 0, seconds: 0)]).cardio
                == .single(type: .elliptical, primary: "Elliptical", secondary: nil, isDone: false))
    }

    @Test("A recorded session shows what was done, short of plan or not")
    func singleDoneShowsActuals() {
        let short = Cardio(type: .run, plannedMiles: 6, plannedSeconds: 3_000, doneMiles: 4, doneSeconds: 2_100)
        #expect(summary([short]).cardio == .single(type: .run, primary: "4.0 mi", secondary: "35 min", isDone: true))
        #expect(summary([short]).state == .allDone)
    }

    // MARK: - Several sessions

    @Test("Each family has its own noun")
    func nouns() {
        #expect(TodayWidgetSummary.noun(for: [.run, .tempoRun, .race], count: 3) == "runs")
        #expect(TodayWidgetSummary.noun(for: [.bike, .bike], count: 2) == "rides")
        #expect(TodayWidgetSummary.noun(for: [.swim, .swim], count: 2) == "swims")
        #expect(TodayWidgetSummary.noun(for: [.walk, .walk], count: 2) == "walks")
        #expect(TodayWidgetSummary.noun(for: [.hike, .hike], count: 2) == "hikes")
        #expect(TodayWidgetSummary.noun(for: [.elliptical, .elliptical], count: 2) == "sessions")
        #expect(TodayWidgetSummary.noun(for: [.other, .other], count: 2) == "sessions")
        #expect(TodayWidgetSummary.noun(for: [.run], count: 1) == "run")
    }

    @Test("Mixed families are sessions")
    func mixedIsSessions() {
        #expect(TodayWidgetSummary.noun(for: [.run, .bike], count: 2) == "sessions")
        #expect(TodayWidgetSummary.noun(for: [.hike, .easyRun], count: 2) == "sessions")
    }

    @Test("A count reads N before starting and when finished, X/Y partway")
    func multipleCounts() {
        #expect(summary([planned(.run), planned(.easyRun)]).cardio
                == .multiple(types: [.run, .easyRun], text: "2 runs", done: 0, total: 2))
        let partway = summary([planned(.bike), done(.bike)]).cardio
        #expect(partway == .multiple(types: [.bike], text: "1/2 rides", done: 1, total: 2))
        #expect(partway.isPartway && !partway.isDone)
        let finished = summary([done(.run), done(.bike)]).cardio
        #expect(finished == .multiple(types: [.run, .bike], text: "2 sessions", done: 2, total: 2))
        #expect(finished.isDone && !finished.isPartway)
    }

    @Test("Type icons are distinct and capped")
    func typesDistinctAndCapped() {
        let day = summary([planned(.run), planned(.bike), planned(.run), planned(.swim), planned(.hike)])
        guard case .multiple(let types, let text, _, _) = day.cardio else {
            Issue.record("expected several sessions"); return
        }
        #expect(types == [.run, .bike, .swim])
        #expect(text == "5 sessions")
    }

    // MARK: - Strength

    @Test("Lifts read N, X/Y partway, and singular for one")
    func lifts() {
        #expect(summary(lifts: 5).strength == .lifts(text: "5 lifts", done: 0, total: 5))
        let partway = summary(lifts: 5, done: 2).strength
        #expect(partway == .lifts(text: "2/5 lifts", done: 2, total: 5))
        #expect(partway.isPartway && !partway.isDone)
        let finished = summary(lifts: 5, done: 5).strength
        #expect(finished == .lifts(text: "5 lifts", done: 5, total: 5) && finished.isDone)
        #expect(summary(lifts: 1).strength == .lifts(text: "1 lift", done: 0, total: 1))
    }

    @Test("Done is clamped to the lane")
    func liftsClamped() {
        #expect(summary(lifts: 2, done: 5).strength == .lifts(text: "2 lifts", done: 2, total: 2))
    }

    // MARK: - Wording helpers

    @Test("Short durations")
    func shortDurations() {
        #expect(TodayWidgetSummary.shortDuration(20) == "1 min")
        #expect(TodayWidgetSummary.shortDuration(2_700) == "45 min")
        #expect(TodayWidgetSummary.shortDuration(3_600) == "1h")
        #expect(TodayWidgetSummary.shortDuration(5_400) == "1h 30m")
    }

    @Test("VoiceOver reads the whole day")
    func accessibility() {
        #expect(summary([planned(.run, miles: 5, seconds: 2_700)], lifts: 5, done: 2).accessibilityLabel
                == "Today: Run, 5.0 miles, 45 minutes. 2 of 5 lifts done.")
        #expect(summary([done(.bike, miles: 20, seconds: 3_600)]).accessibilityLabel
                == "Today: Bike, 20.0 miles, 1 hour, done.")
        #expect(summary([planned(.run), done(.run)], lifts: 3, done: 3).accessibilityLabel
                == "Today: 1 of 2 runs done. 3 lifts, all done.")
        #expect(summary([planned(.swim, miles: 1, seconds: 0)], metric: true).accessibilityLabel
                == "Today: Swim, 1.61 kilometres.")
        #expect(summary(lifts: 1).accessibilityLabel == "Today: 1 lift.")
    }

    // MARK: - Recap

    @Test("Recap: one line of what was done, only when all done")
    func recap() {
        #expect(summary([done(.run, miles: 5.2)], lifts: 3, done: 3).recap == "5.2 mi · 3 lifts")
        #expect(summary([done(.swim, miles: 0, seconds: 2_700)]).recap == "45 min swim")
        #expect(summary([done(.bike, miles: 0, seconds: 0)]).recap == ExerciseType.bike.rawValue)
        #expect(summary([done(.run), done(.easyRun)], lifts: 4, done: 4).recap == "2 runs · 4 lifts")
        #expect(summary(lifts: 1, done: 1).recap == "1 lift")
        #expect(summary([done(.run, miles: 5)], metric: true).recap == 5.0.formattedDistance(metric: true))
    }

    @Test("Recap: nil when in progress or resting")
    func recapNil() {
        #expect(summary([done(.run)], lifts: 3, done: 2).recap == nil)
        #expect(summary().recap == nil)
    }
}
