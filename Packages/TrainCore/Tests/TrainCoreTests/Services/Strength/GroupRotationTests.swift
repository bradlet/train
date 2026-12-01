//
//  GroupRotationTests.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - GroupRotation Tests

struct GroupRotationTests {

    /// Thursday 2026-11-26, mid-afternoon; Monday-start week Nov 23–29.
    private let thursday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 26, hour: 15))!

    private func day(_ dayOfMonth: Int, month: Int = 11) -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: month, day: dayOfMonth, hour: 9))!
    }

    private func member(_ id: String) -> GroupMember {
        GroupMember(libraryID: id, name: id.capitalized, muscleGroup: .chest, primaryMetric: .weight)
    }

    private var press: MovementGroup {
        MovementGroup(id: "group-press", name: "Press", members: ["bench", "incline", "machine"].map(member))
    }

    private func card(lane: Int, order: Int = 0, offloaded: Bool = false, group: String = "group-press") -> StrengthExercise {
        StrengthExercise(name: "Press", weekdayIndex: lane, isOffloaded: offloaded, sortOrder: order, groupID: group)
    }

    private func done(_ key: String, on date: Date, slot: StrengthExercise? = nil) -> StrengthRecord {
        StrengthRecord(liftKey: key, slotID: slot?.id, date: date, value: 100, metric: .weight, measurement: .average)
    }

    private func assign(_ slots: [StrengthExercise], _ groups: [MovementGroup], _ records: [StrengthRecord]) -> [UUID: GroupAssignment] {
        GroupRotation.assignments(
            slots: slots,
            groups: Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0) }),
            records: records,
            now: thursday,
            firstWeekday: 2
        )
    }

    @Test func neverDoneMembersComeFirstInOrder() {
        let monday = card(lane: 1)
        #expect(assign([monday], [press], [])[monday.id]?.member.libraryID == "bench")
    }

    @Test func theLeastRecentlyDoneMemberIsUpNext() {
        let monday = card(lane: 5)
        let records = [done("bench", on: day(10)), done("incline", on: day(3)), done("machine", on: day(17))]
        #expect(assign([monday], [press], records)[monday.id]?.member.libraryID == "incline")
    }

    @Test func historyOutsideTheGroupCounts() {
        // A standalone bench last week (no slot) still makes bench recent.
        let friday = card(lane: 5)
        let records = [done("bench", on: day(20)), done("incline", on: day(10)), done("machine", on: day(12))]
        #expect(assign([friday], [press], records)[friday.id]?.member.libraryID == "incline")
    }

    @Test func eachDayOfTheWeekGetsADifferentMember() {
        let monday = card(lane: 1)
        let thursdayCard = card(lane: 4)
        let saturday = card(lane: 6)
        let result = assign([saturday, thursdayCard, monday], [press], [])
        #expect(result[monday.id]?.member.libraryID == "bench")
        #expect(result[thursdayCard.id]?.member.libraryID == "incline")
        #expect(result[saturday.id]?.member.libraryID == "machine")
    }

    @Test func aRecordedCardShowsWhatWasDoneAndClaimsIt() {
        // Monday's card recorded machine this week: Thursday's skips machine.
        let monday = card(lane: 1)
        let thursdayCard = card(lane: 4)
        let records = [done("machine", on: day(23), slot: monday)]
        let result = assign([monday, thursdayCard], [press], records)
        #expect(result[monday.id] == GroupAssignment(member: member("machine"), isRecorded: true, heldBlock: nil))
        #expect(result[thursdayCard.id]?.member.libraryID == "bench")
        #expect(result[thursdayCard.id]?.isRecorded == false)
    }

    @Test func pausedMembersDropOut() {
        var group = press
        group.pausedLiftKeys = ["bench"]
        let monday = card(lane: 1)
        #expect(assign([monday], [group], [])[monday.id]?.member.libraryID == "incline")
    }

    @Test func moreCardsThanMembersWrapAround() {
        let one = MovementGroup(id: "group-press", name: "Press", members: [member("bench")])
        let monday = card(lane: 1)
        let friday = card(lane: 5)
        let result = assign([monday, friday], [one], [])
        #expect(result[monday.id]?.member.libraryID == "bench")
        #expect(result[friday.id]?.member.libraryID == "bench", "a group of one behaves like a normal card")
    }

    @Test func offloadedCardsDoNotClaimMembers() {
        let parked = card(lane: 1, offloaded: true)
        let friday = card(lane: 5)
        let result = assign([parked, friday], [press], [])
        #expect(result[parked.id]?.member.libraryID == "bench")
        #expect(result[friday.id]?.member.libraryID == "bench")
    }

    @Test func singleLiftCardsAndUnknownGroupsAreSkipped() {
        let single = StrengthExercise(name: "Curl", weekdayIndex: 1)
        let orphan = card(lane: 2, group: "group-gone")
        #expect(assign([single, orphan], [press], []).isEmpty)
    }

    // MARK: One member per block

    private func blockGroup(anchor: Date, weeks: Int = 4) -> MovementGroup {
        var group = press
        group.rotationMode = .onePerBlock
        group.blockWeeks = weeks
        group.blockAnchor = anchor
        return group
    }

    @Test func blockIndexCountsWholeBlocksFromTheAnchorWeek() {
        // Anchored the week of Oct 26 (Mon); Nov 26 is 4 weeks + 3 days later.
        let group = blockGroup(anchor: day(29, month: 10))
        #expect(GroupRotation.blockIndex(for: group, now: thursday, firstWeekday: 2) == 1)
        #expect(GroupRotation.blockIndex(for: blockGroup(anchor: day(29, month: 10), weeks: 2), now: thursday, firstWeekday: 2) == 2)
        #expect(GroupRotation.blockIndex(for: press, now: thursday, firstWeekday: 2) == 0, "no anchor is block 0")
        #expect(GroupRotation.blockStart(1, for: group, now: thursday, firstWeekday: 2) == Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 23))!)
    }

    @Test func theBlockHoldsOneMemberOnEveryCard() {
        let group = blockGroup(anchor: day(23))
        let monday = card(lane: 1)
        let friday = card(lane: 5)
        let result = assign([monday, friday], [group], [])
        #expect(result[monday.id]?.member.libraryID == "bench")
        #expect(result[friday.id]?.member.libraryID == "bench", "within-week variety is off")
        #expect(result[friday.id]?.heldBlock == 1)
    }

    @Test func recordsInsideTheBlockDoNotMoveTheHold() {
        // Bench was done Monday of this block; it stays held all block.
        let group = blockGroup(anchor: day(23))
        let friday = card(lane: 5)
        let records = [done("incline", on: day(10)), done("machine", on: day(12)), done("bench", on: day(23))]
        #expect(assign([friday], [group], records)[friday.id]?.member.libraryID == "bench")
    }

    @Test func theNextBlockRotatesToTheLeastRecentlyDone() {
        // Block 2 starts Nov 23; before it, bench was most recent.
        let group = blockGroup(anchor: day(26, month: 10))
        let friday = card(lane: 5)
        let records = [done("bench", on: day(20)), done("incline", on: day(5)), done("machine", on: day(12))]
        #expect(assign([friday], [group], records)[friday.id]?.member.libraryID == "incline")
    }

    @Test func holdThisOneInsteadAppliesToItsBlockOnly() {
        var group = blockGroup(anchor: day(23))
        group.heldLiftKey = "machine"
        group.heldBlockIndex = 0
        let friday = card(lane: 5)
        #expect(assign([friday], [group], [])[friday.id]?.member.libraryID == "machine")
        group.heldBlockIndex = 1
        #expect(assign([friday], [group], [])[friday.id]?.member.libraryID == "bench", "a stale override is ignored")
    }
}
