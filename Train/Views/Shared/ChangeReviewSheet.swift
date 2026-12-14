//
//  ChangeReviewSheet.swift
//  Train
//
//  The one "here's exactly what will change" sheet: sections of
//  `ChangeLine`s, an optional footer, Cancel and a confirm button. Nothing
//  happens until the athlete confirms. Present it with `.sheet(item:)`.
//

import SwiftUI

/// A change waiting for the athlete's OK: what it does, line by line.
struct ChangeReview: Identifiable {
    let id = UUID()
    /// The sheet's title, such as "Settle Into It?".
    let title: String
    /// What changes, grouped.
    let sections: [ChangeSection]
    /// A closing note under the lines, such as when things go back to normal.
    var footer: String? = nil
    /// The confirm button's title.
    let confirmTitle: String
    /// Whether confirming removes something.
    var isDestructive: Bool = false
    /// The accessibility identifier prefix: `<prefix>.line`, `.cancel`, `.confirm`.
    var identifier: String = "changeReview"
    /// Runs on confirm, before the sheet dismisses.
    let perform: () -> Void
}

/// Lists exactly what a change will do and asks to confirm it.
struct ChangeReviewSheet: View {
    let review: ChangeReview
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(review.sections.enumerated()), id: \.offset) { index, section in
                    Section {
                        ForEach(Array(section.lines.enumerated()), id: \.offset) { _, line in
                            ChangeLineRow(line: line)
                                .accessibilityIdentifier("\(review.identifier).line")
                        }
                    } header: {
                        if let header = section.header { Text(header) }
                    } footer: {
                        if index == review.sections.count - 1, let footer = review.footer {
                            Text(footer).accessibilityIdentifier("\(review.identifier).footer")
                        }
                    }
                }
            }
            .navigationTitle(review.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityIdentifier("\(review.identifier).cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(review.confirmTitle, role: review.isDestructive ? .destructive : nil) {
                        review.perform()
                        dismiss()
                    }
                    .accessibilityIdentifier("\(review.identifier).confirm")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// One change line: its kind's icon, the text, and before → **after** when set.
struct ChangeLineRow: View {
    let line: ChangeLine

    var body: some View {
        Label {
            if let before = line.before, let after = line.after {
                VStack(alignment: .leading, spacing: 2) {
                    Text(line.text)
                    HStack(spacing: 4) {
                        Text(before).foregroundStyle(.secondary)
                        Image(systemName: "arrow.right").font(.caption2).foregroundStyle(.secondary)
                        Text(after).bold()
                    }
                    .font(.footnote)
                }
            } else {
                Text(line.text)
            }
        } icon: {
            Image(systemName: line.kind.symbolName)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(line.plainText)
    }
}

extension View {
    /// Presents a `ChangeReviewSheet` while `review` is set.
    func changeReview(_ review: Binding<ChangeReview?>) -> some View {
        sheet(item: review) { ChangeReviewSheet(review: $0) }
    }
}
