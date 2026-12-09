//
//  PlanFixtures.swift
//  TrainCoreTests
//

import Foundation
import SwiftData
import Testing
@testable import TrainCore

// MARK: - Training Plan Fixtures

enum PlanFixtures {
    /// A 3-week race-anchored cardio plan: easy Tue, key Thu, long Sun, race on the last Sunday.
    static let raceJSON = """
    {"schemaVersion":1,"id":"fixture-race","version":1,"name":"Fixture 10K","persona":"Novice runners racing a first 10K.",
     "disciplines":["cardio"],"level":"foundational","goals":["race"],"audience":["mens-health","womens-health"],"prerequisites":["Running 3 days a week"],
     "tagline":"t","summary":"s","goodFit":["a"],"notFor":["b"],"anchor":"race","event":"10k","lengthWeeks":3,"unit":"km",
     "phases":[{"name":"build","weeks":[1,2]},{"name":"taper","weeks":[3,3]}],"lightWeeks":[2],
     "cardio":{"weeks":[
       {"week":1,"sessions":[{"day":1,"type":"Easy Run","distance":5},{"day":3,"type":"Tempo Run","duration":30,"key":true,"notes":"20 min steady"},{"day":6,"type":"Long Run","distance":10,"key":true}]},
       {"week":2,"sessions":[{"day":1,"type":"Easy Run","distance":5},{"day":6,"type":"Long Run","distance":8}]},
       {"week":3,"sessions":[{"day":1,"type":"Easy Run","duration":20},{"day":6,"type":"Race","distance":10,"key":true}]}]}}
    """

    /// A steady hybrid plan: one cardio week repeated, two strength days.
    static let hybridJSON = """
    {"schemaVersion":1,"id":"fixture-hybrid","version":1,"name":"Fixture Hybrid","persona":"Runners who lift twice a week.",
     "disciplines":["cardio","strength"],"level":"building","goals":["endurance","strength"],"audience":["mens-health","womens-health"],"prerequisites":["Lifting twice a week"],
     "tagline":"t","summary":"s","goodFit":["a"],"notFor":["b"],"anchor":"start","lengthWeeks":0,
     "phases":[{"name":"steady","weeks":[1,1]}],
     "cardio":{"weeks":[{"week":1,"sessions":[{"day":2,"type":"Easy Run","distance":4},{"day":5,"type":"Long Run","distance":8,"key":true}]}]},
     "strength":{"base":[
       {"id":"sq","day":0,"lift":"back-squat","sets":3,"reps":5,"progression":{"kind":"stepEvery","weeks":1}},
       {"id":"row","day":0,"group":"group-row","sets":3,"reps":8},
       {"id":"rdl","day":3,"lift":"romanian-deadlift","sets":3,"reps":8,"primer":true}],
      "phaseRules":{"peak":"maintain"}}}
    """

    /// A 4-week custom strength plan in two phases (Base 1–2, Build 3–4):
    /// squat 3×8, then 5×5 in Build; deadlift only in Build; press throughout.
    static let phasedJSON = """
    {"schemaVersion":1,"id":"custom-phased","version":1,"name":"Phased","persona":"",
     "disciplines":["strength"],"level":"foundational","prerequisites":[],
     "tagline":"","summary":"","goodFit":[],"notFor":[],"anchor":"start","lengthWeeks":4,
     "phases":[{"name":"base","weeks":[1,2]},{"name":"build","weeks":[3,4]}],
     "strength":{"base":[
       {"id":"sq","day":0,"lift":"back-squat","sets":3,"reps":8,"progression":{"kind":"stepEvery","weeks":1},"phaseChanges":[{"phase":1,"sets":5,"reps":5}]},
       {"id":"dl","day":0,"lift":"conventional-deadlift","sets":3,"reps":5,"phases":[1]},
       {"id":"press","day":2,"lift":"overhead-press","sets":3,"reps":8}]}}
    """

    static var race: PlanPreset { try! PlanCatalog.decode(Data(raceJSON.utf8)) }
    static var hybrid: PlanPreset { try! PlanCatalog.decode(Data(hybridJSON.utf8)) }
    static var phased: PlanPreset { try! PlanCatalog.decode(Data(phasedJSON.utf8)) }

    /// Monday 2026-11-30.
    static let monday = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 30))!
    static func day(_ offset: Int) -> Date { PlanCalendar.adding(days: offset, to: monday) }

    static var libraryIDs: Set<String> { Set(MovementGroupCatalog.bundledLibrary.map(\.id)) }
    static var groupIDs: Set<String> { Set(MovementGroupCatalog.bundled.map(\.id)) }
    static var library: [String: LibraryExercise] { MuscleBalance.bundledLibraryByID }
    static var groups: [String: MovementGroup] { Dictionary(MovementGroupCatalog.bundled.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }) }
}
