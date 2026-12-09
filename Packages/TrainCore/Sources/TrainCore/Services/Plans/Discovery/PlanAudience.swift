//
//  PlanAudience.swift
//  TrainCore
//
//  Who a plan suits, as a two-level tag: a group (Women's health) and,
//  optionally, a focus within it (Postpartum). A plan may carry several.
//  The bare group tag means general: a plan that suits anyone in the group
//  (every general adult plan carries both Men's and Women's health). A
//  focus means the plan is written for that situation. Tags describe who the athlete is (body, life stage). How hard
//  or race-focused a plan is stays in `PlanLevel` and `PlanGoal`.
//  Audience-tagged plans are shown to everyone, with a badge.
//
//  Stored as a dotted string: "womens-health" (the group in general) or
//  "womens-health.postpartum" (one focus).
//

import Foundation

/// An audience group.
public enum AudienceGroup: String, Codable, CaseIterable, Identifiable {
    case womensHealth = "womens-health"
    case mensHealth = "mens-health"
    case lifeStage = "life-stage"

    public var id: String { rawValue }

    /// Display name, e.g. "Women's health".
    public var displayName: String {
        switch self {
        case .womensHealth: "Women's health"
        case .mensHealth: "Men's health"
        case .lifeStage: "Life stage"
        }
    }

    /// The focuses within this group, in display order.
    public var focuses: [AudienceFocus] {
        AudienceFocus.allCases.filter { $0.group == self }
    }
}

/// A focus within an audience group.
public enum AudienceFocus: String, Codable, CaseIterable, Identifiable {
    case pregnancy
    case postpartum
    case menopause
    case age50Plus = "age-50-plus"
    case returning
    case teen

    public var id: String { rawValue }

    /// The group this focus belongs to.
    public var group: AudienceGroup {
        switch self {
        case .pregnancy, .postpartum, .menopause: .womensHealth
        case .age50Plus, .returning, .teen: .lifeStage
        }
    }

    /// Display name, e.g. "Postpartum".
    public var displayName: String {
        switch self {
        case .pregnancy: "Pregnancy"
        case .postpartum: "Postpartum"
        case .menopause: "Perimenopause & menopause"
        case .age50Plus: "Age 50+"
        case .returning: "Returning after a break"
        case .teen: "Teen athletes"
        }
    }
}

/// One audience tag: a group, optionally narrowed to a focus within it.
public struct PlanAudience: Hashable, Codable, Identifiable, LenientRawValue {
    /// The group.
    public let group: AudienceGroup
    /// The focus, or `nil` for the group in general.
    public let focus: AudienceFocus?

    /// A tag for a whole group.
    /// - Parameter group: The group.
    public init(_ group: AudienceGroup) {
        self.group = group
        self.focus = nil
    }

    /// A tag for one focus (its group is implied).
    /// - Parameter focus: The focus.
    public init(_ focus: AudienceFocus) {
        self.group = focus.group
        self.focus = focus
    }

    /// Reads a dotted tag ("womens-health" or "womens-health.postpartum").
    /// `nil` when the group or focus is unknown, or the focus belongs to
    /// another group.
    /// - Parameter rawValue: The stored tag.
    public init?(rawValue: String) {
        let parts = rawValue.split(separator: ".", maxSplits: 1).map(String.init)
        guard let first = parts.first, let group = AudienceGroup(rawValue: first) else { return nil }
        guard parts.count == 2 else { self.init(group); return }
        guard let focus = AudienceFocus(rawValue: parts[1]), focus.group == group else { return nil }
        self.init(focus)
    }

    /// The dotted tag.
    public var rawValue: String {
        focus.map { "\(group.rawValue).\($0.rawValue)" } ?? group.rawValue
    }

    public var id: String { rawValue }

    /// Badge text: the focus's name, else the group's.
    public var displayName: String { focus?.displayName ?? group.displayName }

    /// Whether a plan carrying this tag suits someone looking for `wanted`.
    /// A group matches every tag in it; a focus matches only that focus. A
    /// general Women's health plan is not a postpartum plan, and a
    /// postpartum search must never surface it.
    /// - Parameter wanted: The tag searched for.
    public func satisfies(_ wanted: PlanAudience) -> Bool {
        guard group == wanted.group else { return false }
        guard let wantedFocus = wanted.focus else { return true }
        return focus == wantedFocus
    }

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        guard let tag = Self(rawValue: raw) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown audience '\(raw)'"))
        }
        self = tag
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
