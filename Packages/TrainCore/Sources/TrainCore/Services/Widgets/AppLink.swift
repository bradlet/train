//
//  AppLink.swift
//  TrainCore
//
//  Deep links into the app that aren't the coach's (`CoachLaunchRoute`
//  owns `com.bradlet.train://coach…`). Shared by the app and its widgets,
//  which both link TrainCore, so each URL is spelled once.
//

import Foundation

/// The app's non-coach deep links.
public enum AppLink {

    /// The app's URL scheme.
    public static let scheme = "com.bradlet.train"

    /// Opens the app on the Home tab (the Today widget's tap).
    public static let home = URL(string: "\(scheme)://home")!

    /// Whether `url` is the Home link.
    /// - Parameter url: Any URL the app was opened with.
    /// - Returns: `true` for `com.bradlet.train://home` (trailing slash allowed).
    public static func isHome(_ url: URL) -> Bool {
        url.scheme?.lowercased() == scheme
            && url.host()?.lowercased() == "home"
            && (url.path() == "" || url.path() == "/")
    }
}
