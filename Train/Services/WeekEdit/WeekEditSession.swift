//
//  WeekEditSession.swift
//  Train
//
//  This Week Only: whether the lever is pulled, and the draft of
//  staged changes. One app-scope session, so the mode stays on across
//  Home, Cardio and Strength and one Review covers the whole week. The draft
//  is this device's (kept in `UserDefaults` so it survives a restart) and is
//  never written to the store until the athlete confirms the review;
//  `WeekEditCommitter` does that.
//

import Foundation
import Observation

/// The This Week Only lever and its staged draft.
@MainActor
@Observable
final class WeekEditSession {
    /// Whether the lever is pulled: every board and calendar change is staged.
    private(set) var isOn = false
    /// The staged changes, while the lever is on (or a draft is waiting).
    private(set) var draft: WeekEditDraft?
    /// Set when a draft was dropped because its week ended; the UI says so once.
    var droppedStaleDraft = false
    /// Set to open the review from anywhere (the lever's release dialog);
    /// the visible `WeekEditBar` opens it and clears this.
    var reviewRequested = false

    @ObservationIgnored private let defaults: UserDefaults
    private static let draftKey = "weekEdit.draft"
    private static let onKey = "weekEdit.isOn"

    /// A session over a defaults store.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.draftKey) {
            draft = try? JSONDecoder().decode(WeekEditDraft.self, from: data)
        }
        isOn = defaults.bool(forKey: Self.onKey) && draft != nil
    }

    /// How many changes are staged.
    var pendingCount: Int { draft?.count ?? 0 }

    /// Pulls the lever, starting a draft for the week containing `now`.
    func turnOn(now: Date, firstWeekday: Int) {
        dropIfStale(now: now, firstWeekday: firstWeekday)
        if draft == nil { draft = WeekEditDraft(now: now, firstWeekday: firstWeekday) }
        isOn = true
        persist()
    }

    /// Releases the lever and throws the draft away.
    func discard() {
        draft = nil
        isOn = false
        persist()
    }

    /// Releases the lever once its draft has been confirmed and written.
    func finish() { discard() }

    /// Applies a change to the draft. Does nothing while the lever is off.
    func stage(_ change: (inout WeekEditDraft) -> Void) {
        guard isOn, var current = draft else { return }
        change(&current)
        draft = current
        persist()
    }

    /// Drops a draft whose week is over (a draft only ever belongs to the
    /// week it was started in) and turns the lever off.
    func dropIfStale(now: Date, firstWeekday: Int) {
        guard let draft, draft.isStale(now: now, firstWeekday: firstWeekday) else { return }
        droppedStaleDraft = !draft.isEmpty
        self.draft = nil
        isOn = false
        persist()
    }

    private func persist() {
        defaults.set(isOn, forKey: Self.onKey)
        if let draft, let data = try? JSONEncoder().encode(draft) {
            defaults.set(data, forKey: Self.draftKey)
        } else {
            defaults.removeObject(forKey: Self.draftKey)
        }
    }
}
