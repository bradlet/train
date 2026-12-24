//
//  UITimeout.swift
//  TrainUITests
//
//  The one wait length for UI tests.
//

import Foundation

/// How long a UI test waits for something it expects.
enum UITimeout {
    /// The wait for anything a test asserts will appear or go away. It is
    /// long because a loaded Mac can take seconds to draw a sheet, and a
    /// passing test never waits it out: the wait ends as soon as the element
    /// shows.
    ///
    /// Waits that check something does *not* appear, optional "if a dialog
    /// shows, tap it" waits, and scroll-until-visible steps stay short
    /// literals on purpose: a passing test sits out their whole length.
    static let standard: TimeInterval = 15
}
