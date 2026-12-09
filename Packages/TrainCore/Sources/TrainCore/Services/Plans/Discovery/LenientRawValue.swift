//
//  LenientRawValue.swift
//  TrainCore
//
//  Plan files are an open, additive format (`formatVersion`): a file
//  written by a newer app may carry a goal, audience or equipment value
//  this app doesn't know. Lists of such values decode leniently, dropping
//  the unknown entries, instead of failing the whole plan.
//

import Foundation

/// A string-backed value whose unknown raw values are skipped, not fatal,
/// when a list of them is decoded from a plan.
public protocol LenientRawValue: Decodable {
    /// The value for a raw string, or `nil` when unknown.
    init?(rawValue: String)
}

extension KeyedDecodingContainer {
    /// Decodes an optional list of lenient values, dropping entries this
    /// app doesn't recognise. Synthesized `Codable` conformances pick this
    /// overload for `[T]?` properties, so `PlanPreset` keeps its
    /// synthesized decoder.
    /// - Parameters:
    ///   - type: The list type.
    ///   - key: The key to read.
    /// - Returns: The known values, or `nil` when the key is absent or null.
    public func decodeIfPresent<T: LenientRawValue>(_ type: [T].Type, forKey key: Key) throws -> [T]? {
        guard let raws = try decodeIfPresent([String].self, forKey: key) else { return nil }
        return raws.compactMap(T.init(rawValue:))
    }
}
