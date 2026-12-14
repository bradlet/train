//
//  Toast.swift
//  Train
//
//  The one transient-message mechanism: `.toast(item:)` overlays content
//  at an edge while `item` is set, animates it in and out, and clears it
//  after `duration` (a newer item restarts the clock). `ToastCapsule` is
//  the standard look: a material capsule of semibold subheadline text with
//  room for Undo-style buttons.
//

import SwiftUI

extension View {
    /// Shows `content` at `edge` while `item` is set, then clears it.
    /// - Parameters:
    ///   - item: What's being reported; `nil` hides the toast.
    ///   - edge: `.bottom` (the default) or `.top`.
    ///   - duration: How long it stays up. Long enough to reach Undo by default.
    ///   - content: The toast for the item, usually a `ToastCapsule`.
    func toast<Item: Identifiable, Content: View>(
        _ item: Binding<Item?>,
        edge: VerticalEdge = .bottom,
        duration: Duration = .seconds(6),
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        modifier(ToastModifier(item: item, edge: edge, duration: duration, toastContent: content))
    }
}

/// Hosts a toast overlay, its transition and its auto-dismiss.
private struct ToastModifier<Item: Identifiable, ToastContent: View>: ViewModifier {
    @Binding var item: Item?
    let edge: VerticalEdge
    let duration: Duration
    let toastContent: (Item) -> ToastContent

    func body(content: Content) -> some View {
        content
            .overlay(alignment: edge == .bottom ? .bottom : .top) {
                if let item {
                    toastContent(item)
                        .padding(.horizontal, 16)
                        .padding(edge == .bottom ? .bottom : .top, edge == .bottom ? 12 : 8)
                        .transition(.move(edge: edge == .bottom ? .bottom : .top).combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.35), value: item?.id)
            .task(id: item?.id) {
                guard item != nil else { return }
                try? await Task.sleep(for: duration)
                guard !Task.isCancelled else { return }
                item = nil
            }
    }
}

/// The standard toast look: a material capsule holding a message and any buttons.
struct ToastCapsule<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 12) { content() }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
    }
}
