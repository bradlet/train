//
//  Superset.swift
//  TrainCore
//
//  Supersets (#41): cards in the same lane done back to back, resting once
//  per round. A card's `supersetGroup` is a key shared by its partners (two
//  or more, so a circuit works too). The board shows them as A1/A2, B1/B2…
//  lettered by where each superset first appears in the lane, so the stored
//  key never shows. A superset keeps together: its cards sit next to each
//  other and move together between days and sections.
//

import Foundation

public enum Superset {

    // MARK: Reading

    /// Each grouped card's label in a lane ("A1", "A2", "B1"…), lettered by
    /// where its superset first appears. Lone keys get no label.
    /// - Parameter lane: One lane's cards, in board order.
    public static func labels(in lane: [StrengthExercise]) -> [UUID: String] {
        let sizes = Dictionary(grouping: lane.compactMap(\.supersetGroup), by: { $0 }).mapValues(\.count)
        var letters: [String: Character] = [:]
        var counts: [String: Int] = [:]
        var labels: [UUID: String] = [:]
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        for card in lane {
            guard let key = card.supersetGroup, (sizes[key] ?? 0) > 1 else { continue }
            if letters[key] == nil { letters[key] = alphabet[min(letters.count, alphabet.count - 1)] }
            counts[key, default: 0] += 1
            labels[card.id] = "\(letters[key]!)\(counts[key]!)"
        }
        return labels
    }

    /// Where a grouped card sits in its superset's bracket, for drawing it.
    public enum BracketPosition: Equatable {
        case first, middle, last
    }

    /// Each grouped card's bracket position in a lane.
    public static func bracket(in lane: [StrengthExercise]) -> [UUID: BracketPosition] {
        let labels = labels(in: lane)
        var positions: [UUID: BracketPosition] = [:]
        for (index, card) in lane.enumerated() where labels[card.id] != nil {
            let previous = index > 0 ? lane[index - 1].supersetGroup : nil
            let next = index + 1 < lane.count ? lane[index + 1].supersetGroup : nil
            let key = card.supersetGroup
            positions[card.id] = previous != key ? .first : (next != key ? .last : .middle)
        }
        return positions
    }

    /// The card's partners, in board order (itself excluded).
    public static func partners(of card: StrengthExercise, in all: [StrengthExercise]) -> [StrengthExercise] {
        guard let key = card.supersetGroup else { return [] }
        return StrengthBoardPlanner.lane(all, day: card.weekdayIndex, offloaded: card.isOffloaded)
            .filter { $0.id != card.id && $0.supersetGroup == key }
    }

    /// Cards a card can be paired with: the rest of its lane outside its superset.
    public static func candidates(for card: StrengthExercise, in all: [StrengthExercise]) -> [StrengthExercise] {
        StrengthBoardPlanner.lane(all, day: card.weekdayIndex, offloaded: card.isOffloaded)
            .filter { $0.id != card.id && ($0.supersetGroup == nil || $0.supersetGroup != card.supersetGroup) }
    }

    // MARK: Changing

    /// Pairs `card` with `partner` (same lane): `card` joins the partner's
    /// superset (or they start one) and moves to sit right after it.
    public static func pair(_ card: StrengthExercise, with partner: StrengthExercise, in all: [StrengthExercise]) {
        guard card.id != partner.id, card.weekdayIndex == partner.weekdayIndex, card.isOffloaded == partner.isOffloaded else { return }
        let lane = StrengthBoardPlanner.lane(all, day: card.weekdayIndex, offloaded: card.isOffloaded)
        let key = partner.supersetGroup ?? freeKey(in: lane)
        let old = card.supersetGroup
        partner.supersetGroup = key
        card.supersetGroup = key
        if let old, old != key { dissolveIfLone(old, in: lane) }
        let members = lane.filter { $0.supersetGroup == key && $0.id != card.id }
        let after = lane.firstIndex { $0.id == members.last?.id } ?? 0
        let next = lane.dropFirst(after + 1).first { $0.id != card.id }
        StrengthBoardPlanner.move(card, toDay: card.weekdayIndex, offloaded: card.isOffloaded, before: next, in: all)
    }

    /// Takes a card out of its superset; a partner left alone leaves too.
    public static func unpair(_ card: StrengthExercise, in all: [StrengthExercise]) {
        guard let key = card.supersetGroup else { return }
        card.supersetGroup = nil
        dissolveIfLone(key, in: StrengthBoardPlanner.lane(all, day: card.weekdayIndex, offloaded: card.isOffloaded))
    }

    /// Whether two neighbouring cards are linked: in one superset.
    public static func isLinked(_ upper: StrengthExercise, _ lower: StrengthExercise, in lane: [StrengthExercise]) -> Bool {
        guard let key = upper.supersetGroup, key == lower.supersetGroup else { return false }
        return lane.filter { $0.supersetGroup == key }.count > 1
    }

    /// Links two neighbouring cards in a lane (the board's link between
    /// them): they join one superset. A card already in one brings its
    /// partners, so linking next to a superset grows it and linking two
    /// supersets merges them.
    /// - Parameters:
    ///   - upper: The card above the link.
    ///   - lower: The card right below it.
    ///   - all: Every card.
    public static func link(_ upper: StrengthExercise, _ lower: StrengthExercise, in all: [StrengthExercise]) {
        guard upper.id != lower.id, upper.weekdayIndex == lower.weekdayIndex, upper.isOffloaded == lower.isOffloaded else { return }
        let lane = StrengthBoardPlanner.lane(all, day: upper.weekdayIndex, offloaded: upper.isOffloaded)
        let live = { (card: StrengthExercise) in card.supersetGroup.flatMap { k in lane.filter { $0.supersetGroup == k }.count > 1 ? k : nil } }
        let upperKey = live(upper), lowerKey = live(lower)
        let key = upperKey ?? lowerKey ?? freeKey(in: lane)
        for card in lane where card.id == upper.id || card.id == lower.id
            || (upperKey != nil && card.supersetGroup == upperKey) || (lowerKey != nil && card.supersetGroup == lowerKey) {
            card.supersetGroup = key
        }
    }

    /// Breaks the link between two neighbouring cards of a superset: it
    /// splits there. Cards below the break keep together under a free key,
    /// and a card left alone on either side leaves the superset.
    /// - Parameters:
    ///   - upper: The card above the link.
    ///   - lower: The card right below it.
    ///   - all: Every card.
    public static func unlink(_ upper: StrengthExercise, _ lower: StrengthExercise, in all: [StrengthExercise]) {
        let lane = StrengthBoardPlanner.lane(all, day: upper.weekdayIndex, offloaded: upper.isOffloaded)
        guard isLinked(upper, lower, in: lane), let key = upper.supersetGroup,
              let split = lane.firstIndex(where: { $0.id == lower.id }) else { return }
        let below = lane[split...].filter { $0.supersetGroup == key }
        let fresh = freeKey(in: lane)
        below.forEach { $0.supersetGroup = fresh }
        dissolveIfLone(key, in: lane)
        dissolveIfLone(fresh, in: lane)
    }

    /// Whether a card dragged and held over `target` can make a superset
    /// with it: a different card, onto one that isn't in a superset yet.
    public static func canPairByDrop(_ card: StrengthExercise, onto target: StrengthExercise,
                                     in all: [StrengthExercise]) -> Bool {
        card.id != target.id && partners(of: target, in: all).isEmpty
    }

    /// Makes a superset of a card dropped onto `target` (held over it on
    /// the board): the card leaves any superset it was in, moves into the
    /// target's lane and pairs with it, right below it.
    public static func pairByDrop(_ card: StrengthExercise, onto target: StrengthExercise, in all: [StrengthExercise]) {
        guard canPairByDrop(card, onto: target, in: all) else { return }
        unpair(card, in: all)
        if card.weekdayIndex != target.weekdayIndex || card.isOffloaded != target.isOffloaded {
            StrengthBoardPlanner.move(card, toDay: target.weekdayIndex, offloaded: target.isOffloaded, before: nil, in: all)
            // A leftover key from the old lane would clash here.
            card.supersetGroup = nil
        }
        target.supersetGroup = nil
        pair(card, with: target, in: all)
    }

    /// The result of a move on the board.
    public enum MoveOutcome: Equatable {
        /// The card (and its partners, if any) moved.
        case moved
        /// The card left its superset: dragged away from its partners
        /// within its lane. `key` is the superset it left, for Undo.
        case leftSuperset(key: String)
    }

    /// Moves a card the way the board does, keeping supersets together.
    /// Into another day or section, the whole superset moves, in order, and
    /// takes a key that's free there. Within its lane, a card dropped next
    /// to its partners stays in; one dragged away leaves the superset.
    /// - Parameters:
    ///   - card: The card moved.
    ///   - day: Destination lane.
    ///   - offloaded: Destination section.
    ///   - target: The card to insert before, or `nil` to append.
    ///   - all: Every card.
    @discardableResult
    public static func move(_ card: StrengthExercise, toDay day: Int, offloaded: Bool, before target: StrengthExercise?,
                            in all: [StrengthExercise]) -> MoveOutcome {
        let sameLane = card.weekdayIndex == day && card.isOffloaded == offloaded
        guard let key = card.supersetGroup, !partners(of: card, in: all).isEmpty else {
            // Dropped onto a superset, a card goes before it, never into it.
            let lane = StrengthBoardPlanner.lane(all, day: day, offloaded: offloaded).filter { $0.id != card.id }
            let anchor = target.flatMap { t in t.supersetGroup.flatMap { k in lane.first { $0.supersetGroup == k } } ?? t }
            StrengthBoardPlanner.move(card, toDay: day, offloaded: offloaded, before: anchor, in: all)
            return .moved
        }
        if sameLane {
            StrengthBoardPlanner.move(card, toDay: day, offloaded: offloaded, before: target, in: all)
            let lane = StrengthBoardPlanner.lane(all, day: day, offloaded: offloaded)
            if isContiguous(key, in: lane) { return .moved }
            unpair(card, in: all)
            return .leftSuperset(key: key)
        }
        let members = [card] + partners(of: card, in: all)
        let ordered = StrengthBoardPlanner.lane(all, day: card.weekdayIndex, offloaded: card.isOffloaded).filter { $0.supersetGroup == key }
        let destination = StrengthBoardPlanner.lane(all, day: day, offloaded: offloaded).filter { !members.contains($0) }
        let newKey = destination.contains { $0.supersetGroup == key } ? freeKey(in: destination) : key
        // Never split a superset already there: insert before its first card.
        let anchor = target.flatMap { t in t.supersetGroup.flatMap { k in destination.first { $0.supersetGroup == k } } ?? t }
        for member in ordered {
            StrengthBoardPlanner.move(member, toDay: day, offloaded: offloaded, before: anchor, in: all)
            member.supersetGroup = newKey
        }
        return .moved
    }

    /// Puts a card back in a superset it left (Undo), next to its partners.
    public static func rejoin(_ card: StrengthExercise, key: String, in all: [StrengthExercise]) {
        let lane = StrengthBoardPlanner.lane(all, day: card.weekdayIndex, offloaded: card.isOffloaded)
        if let partner = lane.first(where: { $0.supersetGroup == key && $0.id != card.id }) {
            pair(card, with: partner, in: all)
        }
    }

    /// Re-forms a lane's supersets after cards arrive (a plan applied, a
    /// day copied): partners sit together where the first one is, and a
    /// lone key is cleared.
    public static func tidy(day: Int, offloaded: Bool, in all: [StrengthExercise]) {
        let lane = StrengthBoardPlanner.lane(all, day: day, offloaded: offloaded)
        for key in Set(lane.compactMap(\.supersetGroup)) {
            dissolveIfLone(key, in: lane)
        }
        var ordered: [StrengthExercise] = []
        for card in lane where !ordered.contains(card) {
            if let key = card.supersetGroup {
                ordered += lane.filter { $0.supersetGroup == key }
            } else {
                ordered.append(card)
            }
        }
        for (index, card) in ordered.enumerated() { card.sortOrder = index }
    }

    /// Gives incoming cards keys that don't clash with a lane's (copying a
    /// day): partners copied together stay together under a free key.
    /// - Parameters:
    ///   - incoming: The new cards (their keys as on the source day).
    ///   - existing: The destination lane before they arrive.
    public static func rekey(_ incoming: [StrengthExercise], avoiding existing: [StrengthExercise]) {
        var taken = Set(existing.compactMap(\.supersetGroup))
        var mapping: [String: String] = [:]
        for card in incoming {
            guard let key = card.supersetGroup else { continue }
            if mapping[key] == nil {
                let fresh = taken.contains(key) ? nextKey(after: taken) : key
                mapping[key] = fresh
                taken.insert(fresh)
            }
            card.supersetGroup = mapping[key]
        }
    }

    // MARK: Private

    private static func isContiguous(_ key: String, in lane: [StrengthExercise]) -> Bool {
        let indices = lane.indices.filter { lane[$0].supersetGroup == key }
        guard let first = indices.first, let last = indices.last else { return true }
        return last - first + 1 == indices.count
    }

    private static func dissolveIfLone(_ key: String, in lane: [StrengthExercise]) {
        let members = lane.filter { $0.supersetGroup == key }
        if members.count < 2 { members.forEach { $0.supersetGroup = nil } }
    }

    private static func freeKey(in lane: [StrengthExercise]) -> String {
        nextKey(after: Set(lane.compactMap(\.supersetGroup)))
    }

    private static func nextKey(after taken: Set<String>) -> String {
        for letter in "ABCDEFGHIJKLMNOPQRSTUVWXYZ" where !taken.contains(String(letter)) { return String(letter) }
        return UUID().uuidString
    }
}
