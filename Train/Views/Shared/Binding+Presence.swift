//
//  Binding+Presence.swift
//  Train
//
//  `.alert`, `.confirmationDialog` and `.sheet(isPresented:)` take a Bool,
//  while our pending state is an optional. This turns one into the other.
//

import SwiftUI

extension Binding {
    /// A Bool binding that is `true` while the optional holds a value and
    /// clears it when set to `false` (the dialog or sheet was dismissed).
    func isPresent<Wrapped>() -> Binding<Bool> where Value == Wrapped? {
        Binding<Bool>(
            get: { wrappedValue != nil },
            set: { if !$0 { wrappedValue = nil } }
        )
    }
}
