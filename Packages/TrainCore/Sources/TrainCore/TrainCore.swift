//
//  TrainCore.swift
//  TrainCore
//
//  Train's pure logic and data model. Everything here builds and tests on
//  the Mac with `swift test`: only Foundation, SwiftData and CoreGraphics may
//  be imported — UI and platform frameworks stay in the app.
//

import Foundation

/// Namespace for package-level facts.
public enum TrainCore {
    /// The frameworks TrainCore sources may import.
    public static let allowedImports: Set<String> = ["Foundation", "SwiftData", "CoreGraphics"]
}
