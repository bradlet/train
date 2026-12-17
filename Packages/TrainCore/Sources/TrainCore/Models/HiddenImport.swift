//
//  HiddenImport.swift
//  TrainCore
//
//  A workout the athlete saw in an import and chose not to bring in. Only
//  its external ID is kept (a HealthKit UUID), so Train stops offering it in
//  the import sheet and never notifies about it. The sheet's Show Hidden
//  switch brings it back, and importing it removes the row. Written only by
//  `HiddenImports`.
//

import Foundation
import SwiftData

/// An import the athlete left out, remembered by its external ID.
@Model
public final class HiddenImport {
    /// The source's ID for the workout, e.g. `HKWorkout.uuid.uuidString`.
    public var externalID: String = ""
    /// Raw `ConnectionID`. Access through `source`.
    private var sourceRaw: String = ConnectionID.appleHealth.rawValue
    /// When the athlete left it out.
    public var hiddenAt: Date = Date()

    /// Where the workout came from. Unknown raw values read as Apple Health.
    public var source: ConnectionID {
        get { ConnectionID(rawValue: sourceRaw) ?? .appleHealth }
        set { sourceRaw = newValue.rawValue }
    }

    /// Creates a hidden import.
    /// - Parameters:
    ///   - externalID: The source's ID for the workout.
    ///   - source: Where it came from.
    ///   - hiddenAt: When the athlete left it out.
    public init(externalID: String, source: ConnectionID, hiddenAt: Date = Date()) {
        self.externalID = externalID
        self.sourceRaw = source.rawValue
        self.hiddenAt = hiddenAt
    }
}
