//
//  UITestFixtures+Plans.swift
//  Train
//
//  A launch argument that simulates opening a shared `.trainplan` file
//  (from Files, AirDrop or Messages): it writes a fixture plan file and
//  routes it exactly as `TrainApp`'s URL handler does.
//

import Foundation

extension UITestFixtures {

    /// Launch argument (with `-uiTestSeed`) that opens `sharedPlanFile`'s
    /// import preview at launch.
    static let openPlanFileArgument = "-uiTestOpenPlanFile"

    /// The fixture plan's name: the bundled first 5K, as a friend shared it.
    static let sharedPlanName = "Shared 5K"

    /// Writes the fixture plan file and routes it when the launch asks for it.
    @MainActor
    static func openPlanFileIfRequested() {
        let arguments = CommandLine.arguments
        guard arguments.contains("-uiTestSeed"), arguments.contains(openPlanFileArgument),
              var preset = PlanCatalog.preset(id: "first-5k") else { return }
        preset.name = sharedPlanName
        let file = PlanFile(exportedAt: Date(), plan: preset)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(file.suggestedFileName)
        guard (try? file.encoded().write(to: url, options: .atomic)) != nil else { return }
        PlanRouter.shared.openPlanFile(url)
    }
}
