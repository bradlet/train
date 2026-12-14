//
//  SupersetTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Supersets (#41)

struct SupersetTests {

    private func card(_ name: String, day: Int = 1, order: Int, key: String? = nil, offloaded: Bool = false) -> StrengthExercise {
        let card = StrengthExercise(name: name, muscleGroup: .chest, weekdayIndex: day, isOffloaded: offloaded, sortOrder: order)
        card.supersetGroup = key
        return card
    }

    private func names(_ all: [StrengthExercise], day: Int = 1, offloaded: Bool = false) -> [String] {
        StrengthBoardPlanner.lane(all, day: day, offloaded: offloaded).map(\.name)
    }

    @Test func labelsLetterByFirstAppearanceAndSkipLoneKeys() {
        let lane = [card("Split", order: 0), card("Hinge", order: 1, key: "B"), card("Calf", order: 2, key: "B"),
                    card("Curl", order: 3, key: "Z")]
        let labels = Superset.labels(in: lane)
        #expect(labels[lane[1].id] == "A1" && labels[lane[2].id] == "A2", "the stored key never shows")
        #expect(labels[lane[0].id] == nil && labels[lane[3].id] == nil, "a lone key isn't a superset")
        let bracket = Superset.bracket(in: lane)
        #expect(bracket[lane[1].id] == .first && bracket[lane[2].id] == .last)
    }

    @Test func pairingStartsASupersetAndSeatsThemTogether() {
        let bench = card("Bench", order: 0), curl = card("Curl", order: 1), row = card("Row", order: 2)
        let all = [bench, curl, row]
        Superset.pair(row, with: bench, in: all)
        #expect(names(all) == ["Bench", "Row", "Curl"])
        #expect(bench.supersetGroup != nil && bench.supersetGroup == row.supersetGroup)
        Superset.pair(curl, with: row, in: all)
        #expect(Superset.labels(in: StrengthBoardPlanner.lane(all, day: 1, offloaded: false)).values.sorted() == ["A1", "A2", "A3"], "a circuit")
        #expect(Superset.candidates(for: bench, in: all).isEmpty)
    }

    @Test func unpairingALastPartnerDissolvesTheSuperset() {
        let bench = card("Bench", order: 0, key: "A"), row = card("Row", order: 1, key: "A")
        Superset.unpair(row, in: [bench, row])
        #expect(bench.supersetGroup == nil && row.supersetGroup == nil)
    }

    @Test func linkingNeighboursStartsAndGrowsASuperset() {
        let bench = card("Bench", order: 0), row = card("Row", order: 1), curl = card("Curl", order: 2), dip = card("Dip", order: 3)
        let all = [bench, row, curl, dip]
        let lane = { StrengthBoardPlanner.lane(all, day: 1, offloaded: false) }
        #expect(!Superset.isLinked(bench, row, in: lane()))
        Superset.link(bench, row, in: all)
        #expect(Superset.isLinked(bench, row, in: lane()))
        Superset.link(row, curl, in: all)
        #expect(Superset.labels(in: lane())[curl.id] == "A3", "linking below a superset grows it")
        #expect(names(all) == ["Bench", "Row", "Curl", "Dip"], "linking never moves a card")
    }

    @Test func linkingTwoSupersetsMergesThem() {
        let a1 = card("Bench", order: 0, key: "A"), a2 = card("Row", order: 1, key: "A")
        let b1 = card("Curl", order: 2, key: "B"), b2 = card("Dip", order: 3, key: "B")
        let all = [a1, a2, b1, b2]
        Superset.link(a2, b1, in: all)
        #expect(Set(all.map(\.supersetGroup)) == ["A"])
    }

    @Test func aLoneLeftoverKeyNeverJoinsAnotherSuperset() {
        let bench = card("Bench", order: 0, key: "A"), row = card("Row", order: 1, key: "A")
        let fly = card("Fly", order: 2, key: "Q"), curl = card("Curl", order: 3, key: "A2")
        let all = [bench, row, fly, curl]
        Superset.link(row, fly, in: all)
        #expect(fly.supersetGroup == "A", "a lone key is no superset: Fly joins A")
        Superset.link(fly, curl, in: all)
        #expect(curl.supersetGroup == "A")
    }

    @Test func unlinkingSplitsASupersetAtTheBreak() {
        let cards = ["Bench", "Row", "Curl", "Dip"].enumerated().map { card($1, order: $0, key: "A") }
        let lane = { StrengthBoardPlanner.lane(cards, day: 1, offloaded: false) }
        Superset.unlink(cards[1], cards[2], in: cards)
        #expect(!Superset.isLinked(cards[1], cards[2], in: lane()))
        #expect(Superset.isLinked(cards[0], cards[1], in: lane()) && Superset.isLinked(cards[2], cards[3], in: lane()))
        #expect(Superset.labels(in: lane()).values.sorted() == ["A1", "A2", "B1", "B2"])
        Superset.unlink(cards[0], cards[1], in: cards)
        #expect(cards[0].supersetGroup == nil && cards[1].supersetGroup == nil, "a pair broken leaves no superset")
        #expect(names(cards) == ["Bench", "Row", "Curl", "Dip"], "breaking never moves a card")
    }

    @Test func unlinkingCardsThatArentLinkedDoesNothing() {
        let bench = card("Bench", order: 0, key: "A"), row = card("Row", order: 1)
        Superset.unlink(bench, row, in: [bench, row])
        #expect(bench.supersetGroup == "A" && row.supersetGroup == nil)
    }

    @Test func droppingOntoALoneCardMakesASupersetBelowIt() {
        let bench = card("Bench", order: 0), curl = card("Curl", order: 1), row = card("Row", order: 2)
        let all = [bench, curl, row]
        #expect(Superset.canPairByDrop(row, onto: bench, in: all))
        Superset.pairByDrop(row, onto: bench, in: all)
        #expect(names(all) == ["Bench", "Row", "Curl"])
        #expect(Superset.isLinked(bench, row, in: StrengthBoardPlanner.lane(all, day: 1, offloaded: false)))
        #expect(!Superset.canPairByDrop(curl, onto: bench, in: all), "not onto a card already in a superset")
        #expect(!Superset.canPairByDrop(bench, onto: bench, in: all))
    }

    @Test func droppingFromAnotherDayLeavesTheOldSuperset() {
        let squat = card("Squat", day: 3, order: 0, key: "A"), ham = card("Ham Curl", day: 3, order: 1, key: "A")
        let bench = card("Bench", order: 0, key: "A")
        let all = [squat, ham, bench]
        Superset.pairByDrop(ham, onto: bench, in: all)
        #expect(names(all) == ["Bench", "Ham Curl"])
        #expect(squat.supersetGroup == nil, "its old partner, left alone, leaves too")
        #expect(bench.supersetGroup == ham.supersetGroup && bench.supersetGroup != nil)
    }

    @Test func aSupersetMovesTogetherToAnotherDay() {
        let bench = card("Bench", order: 0, key: "A"), row = card("Row", order: 1, key: "A"), curl = card("Curl", order: 2)
        let squat = card("Squat", day: 3, order: 0, key: "A"), ham = card("Ham Curl", day: 3, order: 1, key: "A")
        let all = [bench, row, curl, squat, ham]
        #expect(Superset.move(row, toDay: 3, offloaded: false, before: nil, in: all) == .moved)
        #expect(names(all) == ["Curl"])
        #expect(names(all, day: 3) == ["Squat", "Ham Curl", "Bench", "Row"], "in their order")
        #expect(bench.supersetGroup == row.supersetGroup && bench.supersetGroup != "A", "a key free on the new day")
        #expect(Superset.labels(in: StrengthBoardPlanner.lane(all, day: 3, offloaded: false))[bench.id] == "B1")
    }

    @Test func droppingIntoASupersetGoesBeforeIt() {
        let bench = card("Bench", order: 0, key: "A"), row = card("Row", order: 1, key: "A")
        let curl = card("Curl", day: 3, order: 0)
        let all = [bench, row, curl]
        Superset.move(curl, toDay: 1, offloaded: false, before: row, in: all)
        #expect(names(all) == ["Curl", "Bench", "Row"], "never splits a superset")
    }

    @Test func offloadingTakesTheWholeSuperset() {
        let bench = card("Bench", order: 0, key: "A"), row = card("Row", order: 1, key: "A")
        let all = [bench, row]
        Superset.move(bench, toDay: 1, offloaded: true, before: nil, in: all)
        #expect(names(all, offloaded: true) == ["Bench", "Row"])
    }

    @Test func draggingAwayWithinTheLaneLeavesTheSupersetWithUndo() {
        let bench = card("Bench", order: 0, key: "A"), row = card("Row", order: 1, key: "A"), curl = card("Curl", order: 2)
        let all = [bench, row, curl]
        #expect(Superset.move(row, toDay: 1, offloaded: false, before: bench, in: all) == .moved, "reordering inside it is fine")
        #expect(bench.supersetGroup == "A")
        let outcome = Superset.move(bench, toDay: 1, offloaded: false, before: nil, in: all)
        #expect(outcome == .leftSuperset(key: "A"))
        #expect(bench.supersetGroup == nil && row.supersetGroup == nil, "a lone partner leaves too")

        row.supersetGroup = "A"   // Undo restores the partner's key with it
        Superset.rejoin(bench, key: "A", in: all)
        #expect(bench.supersetGroup == "A")
        #expect(names(all) == ["Row", "Bench", "Curl"])
    }

    @Test func tidyKeepsPartnersTogetherAndClearsLoneKeys() {
        let a1 = card("Bench", order: 0, key: "A"), solo = card("Curl", order: 1), a2 = card("Row", order: 2, key: "A")
        let lone = card("Press", order: 3, key: "B")
        let all = [a1, solo, a2, lone]
        Superset.tidy(day: 1, offloaded: false, in: all)
        #expect(names(all) == ["Bench", "Row", "Curl", "Press"])
        #expect(lone.supersetGroup == nil)
    }

    @Test func copyingADayKeepsSupersetsUnderAFreeKey() {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let bench = card("Bench", order: 0, key: "A"), row = card("Row", order: 1, key: "A")
        let squat = card("Squat", day: 3, order: 0, key: "A"), ham = card("Ham Curl", day: 3, order: 1, key: "A")
        let all = [bench, row, squat, ham]
        all.forEach(context.insert)
        StrengthBoardCopier.copy([bench, row], toDay: 3, all: all, in: context)
        let thursday = StrengthBoardPlanner.lane(try! context.fetch(FetchDescriptor<StrengthExercise>()), day: 3, offloaded: false)
        #expect(Set(Superset.labels(in: thursday).values) == ["A1", "A2", "B1", "B2"])

        StrengthBoardCopier.copy([bench], toDay: 5, all: all, in: context)
        let saturday = StrengthBoardPlanner.lane(try! context.fetch(FetchDescriptor<StrengthExercise>()), day: 5, offloaded: false)
        #expect(saturday.first?.supersetGroup == nil, "half a superset isn't one")
    }

    @Test func aPlansSupersetsLandTogether() throws {
        let context = ModelContext(TrainSchema.makeInMemoryContainer())
        let preset = try #require(PlanCatalog.bundled.first { $0.id == "weekday-hybrid-base-performance" })
        _ = try PlanApplier.apply(preset, parameters: PlanParameters(startDate: PlanFixtures.monday, raceDate: nil, longRunWeekday: nil, firstWeekday: 2),
                                  in: context, now: PlanFixtures.monday)
        let cards = try context.fetch(FetchDescriptor<StrengthExercise>())
        let tuesday = StrengthBoardPlanner.lane(cards, day: 2, offloaded: false)
        #expect(Superset.labels(in: tuesday).count == 6, "bench/row, face pull/rotation, curl/pushdown")
        #expect(Superset.bracket(in: tuesday).values.filter { $0 == .first }.count == 3)
    }

    @Test func theTimeEstimateReadsTheFieldAndCircuits() {
        let pair = [PresetStrengthItem(id: "a", day: 1, lift: "x", sets: 3, reps: 8, superset: "A"),
                    PresetStrengthItem(id: "b", day: 1, lift: "y", sets: 3, reps: 8, superset: "A")]
        let labelled = [PresetStrengthItem(id: "a", day: 1, lift: "x", sets: 3, reps: 8, notes: "A1"),
                        PresetStrengthItem(id: "b", day: 1, lift: "y", sets: 3, reps: 8, notes: "A2")]
        #expect(SessionTimeEstimate.minutes(pair) == SessionTimeEstimate.minutes(labelled), "old note labels still count")
        let circuit = pair + [PresetStrengthItem(id: "c", day: 1, lift: "z", sets: 3, reps: 8, superset: "A")]
        // 3 min warm-up + 3 rounds × (3 × 45 + 2 × 15 + 75) s = 15 min.
        #expect(SessionTimeEstimate.minutes(circuit) == 15)
    }

    @Test func theKeyRoundTripsThroughJSONAndABackup() throws {
        var preset = PlanFixtures.hybrid
        preset.strength?.base[0].superset = "A"
        #expect(try PlanCatalog.decode(try JSONEncoder().encode(preset)).strength?.base[0].superset == "A")
        let bench = card("Bench", order: 0, key: "A"), row = card("Row", order: 1, key: "A")
        let replacement = ScheduleReplacement(disciplines: [.strength], spanStart: PlanFixtures.monday, spanEnd: PlanFixtures.monday, sessions: [], cards: [bench, row])
        let backup = try #require(ScheduleBackup.preset(from: replacement, name: "b", firstWeekday: 2, metric: { _ in .weight }))
        #expect(backup.strength?.base.map(\.superset) == ["A", "A"])
        #expect(StrengthBoardCopier.copy(of: bench, toDay: 2, sortOrder: 0).supersetGroup == "A")
    }
}
