//
//  PlanAudienceTests.swift
//  TrainCoreTests
//

import Foundation
import Testing
@testable import TrainCore

// MARK: - PlanAudience Tests

struct PlanAudienceTests {

    /// The hybrid fixture with an `audience` key spliced in.
    private func hybrid(audience: String) throws -> PlanPreset {
        let json = PlanFixtures.hybridJSON.replacingOccurrences(of: #""audience":["mens-health","womens-health"],"#, with: #""audience":\#(audience),"#)
        return try PlanCatalog.decode(Data(json.utf8))
    }

    @Test func dottedTagsParse() {
        #expect(PlanAudience(rawValue: "womens-health") == PlanAudience(.womensHealth))
        #expect(PlanAudience(rawValue: "womens-health.postpartum") == PlanAudience(.postpartum))
        #expect(PlanAudience(rawValue: "life-stage.age-50-plus")?.focus == .age50Plus)
        #expect(PlanAudience(rawValue: "mens-health")?.focus == nil)
    }

    @Test func unknownOrMismatchedTagsDoNotParse() {
        #expect(PlanAudience(rawValue: "astronauts") == nil)
        #expect(PlanAudience(rawValue: "womens-health.zero-g") == nil)
        #expect(PlanAudience(rawValue: "mens-health.postpartum") == nil, "a focus belongs to one group")
        #expect(PlanAudience(rawValue: "") == nil)
    }

    @Test func rawValueRoundTrips() {
        let tags = AudienceGroup.allCases.map(PlanAudience.init) + AudienceFocus.allCases.map(PlanAudience.init)
        for tag in tags {
            #expect(PlanAudience(rawValue: tag.rawValue) == tag)
        }
        #expect(PlanAudience(.postpartum).rawValue == "womens-health.postpartum")
    }

    @Test func presetDecodesAudienceLenientlyAndEncodesIt() throws {
        let preset = try hybrid(audience: #"["womens-health.postpartum","life-stage","pirates"]"#)
        #expect(preset.audience == [PlanAudience(.postpartum), PlanAudience(.lifeStage)], "unknown tags are dropped")
        let decoded = try PlanCatalog.decode(JSONEncoder().encode(preset))
        #expect(decoded.audience == preset.audience)
        #expect(PlanFixtures.hybrid.audience == [PlanAudience(.mensHealth), PlanAudience(.womensHealth)])
    }

    @Test func groupMatchesEveryTagInIt() {
        let wanted = PlanAudience(.womensHealth)
        #expect(PlanAudience(.postpartum).satisfies(wanted))
        #expect(PlanAudience(.womensHealth).satisfies(wanted))
        #expect(!PlanAudience(.mensHealth).satisfies(wanted))
        #expect(!PlanAudience(.age50Plus).satisfies(wanted))
    }

    @Test func focusMatchesOnlyItself() {
        let wanted = PlanAudience(.postpartum)
        #expect(PlanAudience(.postpartum).satisfies(wanted))
        #expect(!PlanAudience(.womensHealth).satisfies(wanted), "a general plan is never offered as a postpartum plan")
        #expect(!PlanAudience(.pregnancy).satisfies(wanted))
        #expect(!PlanAudience(.lifeStage).satisfies(wanted))
    }

    @Test func groupsListTheirFocuses() {
        #expect(AudienceGroup.womensHealth.focuses == [.pregnancy, .postpartum, .menopause])
        #expect(AudienceGroup.mensHealth.focuses.isEmpty)
        #expect(AudienceGroup.lifeStage.focuses == [.age50Plus, .returning, .teen])
        #expect(PlanAudience(.menopause).displayName == "Perimenopause & menopause")
        #expect(PlanAudience(.mensHealth).displayName == "Men's health")
    }

    @Test func validatorRejectsDuplicateTags() throws {
        var preset = PlanFixtures.hybrid
        preset.audience = [PlanAudience(.teen), PlanAudience(.teen)]
        #expect(PresetValidator.audienceProblems(preset, mode: .custom) == ["an audience is listed twice"])
        preset.audience = [PlanAudience(.teen), PlanAudience(.lifeStage)]
        #expect(PresetValidator.audienceProblems(preset, mode: .bundled).isEmpty)
    }

    @Test func validatorRequiresAudienceOnBundledPresetsOnly() {
        var preset = PlanFixtures.hybrid
        preset.audience = nil
        #expect(PresetValidator.audienceProblems(preset, mode: .bundled) == ["no audience"])
        #expect(PresetValidator.audienceProblems(preset, mode: .custom).isEmpty)
        preset.audience = []
        #expect(PresetValidator.audienceProblems(preset, mode: .bundled) == ["no audience"])
    }

    @Test func everyGeneralBundledPresetSuitsMenAndWomen() {
        // A plan written for a women's-health focus (e.g. postpartum) is
        // sex-specific and carries only that focus; every other plan must
        // suit both groups.
        for preset in PlanCatalog.bundled {
            let tags = Set(preset.audience ?? [])
            if tags.contains(where: { $0.group == .womensHealth && $0.focus != nil }) {
                #expect(!tags.contains { $0.group == .mensHealth }, "\(preset.id) is written for women")
                #expect(!tags.contains(PlanAudience(.womensHealth)), "\(preset.id) is a focus plan, not a general one")
            } else {
                #expect(tags.isSuperset(of: [PlanAudience(.mensHealth), PlanAudience(.womensHealth)]), "\(preset.id)")
            }
        }
    }

    @Test func postpartumTagsTheTwoPlansWrittenForIt() {
        let postpartum = PlanCatalog.bundled.filter { ($0.audience ?? []).contains(PlanAudience(.postpartum)) }.map(\.id)
        #expect(Set(postpartum) == ["postpartum-return-1", "postpartum-return-2"])
        let wanted = PlanAudience(.postpartum)
        #expect(PlanCatalog.bundled.filter { ($0.audience ?? []).contains { $0.satisfies(wanted) } }.count == 2,
                "a postpartum search surfaces only the postpartum ladder")
    }

    @Test func returningAfterABreakTagsTheTwoPlansWrittenForIt() {
        let returning = PlanCatalog.bundled.filter { ($0.audience ?? []).contains(PlanAudience(.returning)) }.map(\.id)
        #expect(Set(returning) == ["first-5k", "strength-foundations"])
    }
}
