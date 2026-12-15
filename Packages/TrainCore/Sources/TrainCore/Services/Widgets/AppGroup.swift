//
//  AppGroup.swift
//  TrainCore
//
//  The App Group the app shares with its widget extension. The app writes
//  small snapshots here; widgets only read them, never the SwiftData store.
//

import Foundation

/// The shared container between the app and `TrainWidgets`.
public enum AppGroup {

    /// The App Group identifier, as named in both targets' entitlements.
    public static let identifier = "group.com.bradlet.train"

    /// The shared container's root, or `nil` where the group isn't
    /// entitled (`swift test` on the Mac, an unsigned build).
    public static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }
}
