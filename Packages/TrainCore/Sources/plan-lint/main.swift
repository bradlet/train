//
//  main.swift
//  plan-lint
//
//  Validates training plans outside the app:
//
//      swift run plan-lint <file>... [--bundled]
//
//  Each file is a `.trainplan` plan file or a bare preset JSON. Exits 0
//  when every file passes, 1 when any has problems, 2 on bad usage. The
//  checks are TrainCore's `PlanLint`.
//

import Foundation
import TrainCore

var arguments = Array(CommandLine.arguments.dropFirst())
let bundled = arguments.contains("--bundled")
arguments.removeAll { $0 == "--bundled" }

guard !arguments.isEmpty, !arguments.contains(where: { $0 == "-h" || $0 == "--help" }) else {
    print("usage: plan-lint <file.trainplan | preset.json>... [--bundled]")
    print("  --bundled  check bare presets as built-ins (promo copy, persona, hallmarks as rules)")
    exit(2)
}

var failed = false
for path in arguments {
    let url = URL(fileURLWithPath: path)
    print("== \(url.lastPathComponent)")
    guard let data = try? Data(contentsOf: url) else {
        print("error: can't read \(path)")
        failed = true
        continue
    }
    let report = PlanLint.lint(data, bundled: bundled)
    report.lines.forEach { print($0) }
    if !report.passed { failed = true }
}
exit(failed ? 1 : 0)
