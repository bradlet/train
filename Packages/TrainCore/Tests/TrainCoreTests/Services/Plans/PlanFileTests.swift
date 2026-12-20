//
//  PlanFileTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - PlanFile Tests

struct PlanFileTests {

    private let now = PlanFixtures.monday
    private let customLift = LibraryExercise(id: "user-dips", name: "Weighted Dips", details: "", muscleGroup: .chest,
                                             equipment: "Belt", difficulty: "Building", primaryMetric: .reps)
    private var customGroup: MovementGroup {
        MovementGroup(id: "user-group-push", name: "My Push", pattern: .verticalPush,
                      members: [GroupMember(customLift), GroupMember(MuscleBalance.bundledLibraryByID["pull-up"]!)],
                      pausedLiftKeys: ["x"], blockAnchor: PlanFixtures.monday, heldLiftKey: "y")
    }

    /// The hybrid fixture plus a custom lift and a custom group.
    private var plan: PlanPreset {
        var preset = PlanFixtures.hybrid
        preset.strength?.base.append(PresetStrengthItem(id: "dips", day: 2, lift: "user-dips", sets: 3, reps: 10, name: "Weighted Dips", metric: .reps))
        preset.strength?.base.append(PresetStrengthItem(id: "push", day: 4, group: "user-group-push", sets: 3, reps: 8))
        preset.strength?.base.append(PresetStrengthItem(id: "push2", day: 5, group: "user-group-push", sets: 3, reps: 8))
        return preset
    }

    private var groups: [String: MovementGroup] { PlanFixtures.groups.merging([customGroup.id: customGroup]) { _, new in new } }

    @Test func makeEmbedsOnlyTheGroupsAndCustomLiftsThePlanNames() {
        let unused = LibraryExercise(id: "user-unused", name: "Unused", details: "", muscleGroup: .back, equipment: "", difficulty: "")
        let file = PlanFile.make(plan, groups: groups, customLifts: [customLift.id: customLift, unused.id: unused], now: now)
        #expect(file.formatVersion == PlanFile.currentFormatVersion && file.exportedAt == now)
        #expect(file.groups.map(\.id) == ["group-row", "user-group-push"], "each named group once, in plan order")
        #expect(file.customLifts == [customLift], "custom lifts only, each once; bundled lifts aren't embedded")
        let push = file.groups[1]
        #expect(push.members.count == 2 && push.pattern == .verticalPush)
        #expect(push.movementGroup.pausedLiftKeys.isEmpty && push.movementGroup.blockAnchor == nil, "rotation state stays on the device")
    }

    @Test func roundTripsThroughBytes() throws {
        let file = PlanFile.make(plan, groups: groups, customLifts: [customLift.id: customLift], now: now)
        let data = try file.encoded()
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains("\"formatVersion\" : 1") && text.contains("\"exportedAt\" : \"2026-"), "readable JSON with ISO dates")
        let decoded = try PlanFile.decode(data)
        #expect(decoded.file == file)
    }

    @Test func customLiftGuidesRoundTripAndGuidelessFilesStillRead() throws {
        let guided = LibraryExercise(id: "user-dips", name: "Weighted Dips", details: "", muscleGroup: .chest,
                                     equipment: "Belt", difficulty: "Building", primaryMetric: .reps,
                                     steps: ["Grip", "Lower", "Press"], cues: ["Brace"], commonMistakes: ["Shrugging"])
        let file = PlanFile.make(plan, groups: groups, customLifts: [guided.id: guided], now: now)
        let decoded = try PlanFile.decode(try file.encoded())
        #expect(decoded.file.customLifts.first?.steps == ["Grip", "Lower", "Press"])
        #expect(decoded.file.customLifts.first?.cues == ["Brace"])
        #expect(decoded.file.customLifts.first?.commonMistakes == ["Shrugging"])
        #expect(decoded.file.formatVersion == 1, "an additive field needs no version bump")

        let bare = try PlanFile.decode(try PlanFile.make(plan, groups: groups, customLifts: [customLift.id: customLift], now: now).encoded())
        #expect(bare.file.customLifts.first?.hasGuide == false)
    }

    @Test func phaseScopedItemsRoundTripAndOldFilesStillRead() throws {
        let file = PlanFile(exportedAt: now, plan: PlanFixtures.phased)
        let decoded = try PlanFile.decode(try file.encoded())
        #expect(decoded.file.plan.strength?.base[1].phases == [1])
        #expect(decoded.file.plan.strength?.base[0].phaseChanges == [PresetPhaseChange(phase: 1, sets: 5, reps: 5)])

        let old = try PlanFile.decode(try PlanFile(exportedAt: now, plan: PlanFixtures.hybrid).encoded())
        #expect(old.file.plan.strength?.base.allSatisfy { $0.phases == nil && $0.phaseChanges == nil } == true)
    }

    @Test func rejectsOversizedUnreadableAndNewerFiles() throws {
        #expect(throws: PlanFileError.tooLarge) { try PlanFile.decode(Data(count: PlanFile.maxBytes + 1)) }
        #expect(throws: PlanFileError.unreadable) { try PlanFile.decode(Data("not json".utf8)) }
        #expect(throws: PlanFileError.unreadable) { try PlanFile.decode(Data(#"{"formatVersion":1}"#.utf8)) }
        #expect(throws: PlanFileError.newerFormat(9)) { try PlanFile.decode(Data(#"{"formatVersion":9,"something":"new"}"#.utf8)) }

        var future = PlanFile(exportedAt: now, plan: PlanFixtures.hybrid)
        future.plan.schemaVersion = 7
        #expect(throws: PlanFileError.newerFormat(7)) { try PlanFile.decode(try future.encoded()) }
    }

    @Test func rejectsFilesBeyondTheCaps() throws {
        var preset = PlanFixtures.race
        preset.cardio?.weeks[0].sessions = Array(repeating: PresetCardioSession(day: 0, type: "Easy Run", distance: 1), count: 22)
        #expect(throws: PlanFileError.tooMany("sessions in a week")) { try PlanFile.decode(try PlanFile(exportedAt: now, plan: preset).encoded()) }

        var lifts = PlanFile(exportedAt: now, plan: PlanFixtures.hybrid)
        lifts.customLifts = Array(repeating: customLift, count: 201)
        #expect(throws: PlanFileError.tooMany("custom lifts")) { try PlanFile.decode(try lifts.encoded()) }
    }

    @Test func rejectsABrokenStructureButNotBrokenHallmarks() throws {
        var broken = PlanFixtures.hybrid
        broken.strength = nil
        do {
            _ = try PlanFile.decode(try PlanFile(exportedAt: now, plan: broken).encoded())
            Issue.record("expected an invalid plan")
        } catch let PlanFileError.invalid(problems) {
            #expect(problems.contains("strength track doesn't match disciplines"))
        }

        // Three key sessions in a foundational week breaks a hallmark, which is only a note.
        var hard = PlanFixtures.race
        hard.cardio?.weeks[1].sessions = (0..<4).map { PresetCardioSession(day: $0, type: "Tempo Run", distance: 3, key: true) }
        let imported = try PlanFile.decode(try PlanFile(exportedAt: now, plan: hard).encoded())
        #expect(!imported.notes.isEmpty)
    }

    @Test func aCustomPlanWithoutPromoCopyIsFine() throws {
        var bare = PlanFixtures.hybrid
        bare.persona = ""
        bare.prerequisites = []
        bare.tagline = ""
        bare.summary = ""
        #expect(try PlanFile.decode(try PlanFile(exportedAt: now, plan: bare).encoded()).file.plan == bare)
    }

    @Test func suggestedFileNameIsSafe() {
        var preset = PlanFixtures.hybrid
        preset.name = "Spring / Half: v2"
        #expect(PlanFile(exportedAt: now, plan: preset).suggestedFileName == "Spring   Half  v2.trainplan")
        preset.name = "  "
        #expect(PlanFile(exportedAt: now, plan: preset).suggestedFileName == "Plan.trainplan")
    }

    @Test func readsAFileFromDiskAndRecognisesPlanURLs() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = PlanFile(exportedAt: now, plan: PlanFixtures.hybrid)
        let url = dir.appendingPathComponent(file.suggestedFileName)
        try file.encoded().write(to: url)
        #expect(try PlanFile.read(from: url).file == file)
        #expect(throws: PlanFileError.unreadable) { try PlanFile.read(from: dir.appendingPathComponent("missing.trainplan")) }

        #expect(PlanFile.isPlanFile(url))
        #expect(PlanFile.isPlanFile(URL(fileURLWithPath: "/tmp/A.TRAINPLAN")))
        #expect(!PlanFile.isPlanFile(URL(fileURLWithPath: "/tmp/a.json")))
        #expect(!PlanFile.isPlanFile(URL(string: "com.bradlet.train://coach/voice")!))
    }
}
