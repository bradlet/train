//
//  PlanImportSheet.swift
//  Train
//
//  The preview for a shared `.trainplan` file, opened from Files (Import
//  Plan…) or by opening the file from AirDrop or Messages. It reads and
//  checks the file (`PlanFile.read`), shows what the plan is and what it
//  brings, and "Add to My Plans" saves it through
//  `CustomPlanStore.importPlan`. Adding never applies: the athlete applies
//  from the plan's own page, with the usual preview, backup and Undo.
//  Research hallmarks show as neutral notes, never as a block.
//

import SwiftUI
import SwiftData

struct PlanImportSheet: View {
    let url: URL
    /// Called with the plan once it's in My Plans.
    let onImported: (CustomPlan) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var result: Result<PlanFileImport, PlanFileError>?

    var body: some View {
        NavigationStack {
            Group {
                switch result {
                case .none:
                    ProgressView()
                case .failure(let error):
                    ContentUnavailableView("Can't Open This Plan", systemImage: "doc.questionmark",
                                           description: Text(error.description))
                        .accessibilityIdentifier("plans.import.error")
                case .success(let imported):
                    preview(imported)
                }
            }
            .navigationTitle("Shared Plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                if case .success(let imported) = result {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Add") {
                            let plan = CustomPlanStore.importPlan(imported.file, in: modelContext)
                            dismiss()
                            onImported(plan)
                        }
                        .accessibilityIdentifier("plans.import.add")
                    }
                }
            }
        }
        .task(id: url) { load() }
    }

    private func preview(_ imported: PlanFileImport) -> some View {
        let plan = imported.file.plan
        return List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(plan.name).font(.title3.bold())
                        .accessibilityIdentifier("plans.import.name")
                    if !plan.tagline.isEmpty {
                        Text(plan.tagline).foregroundStyle(.secondary)
                    }
                    if let persona = plan.personaLine {
                        Label(persona, systemImage: "person").font(.caption).foregroundStyle(.secondary)
                    }
                    PlanFacts(preset: plan, badge: "Shared")
                }
                .padding(.vertical, 4)
            } footer: {
                Text("Adding it puts it in My Plans. Nothing on your schedule changes until you apply it.")
            }
            if !plan.summary.isEmpty {
                Section("About") { Text(plan.summary) }
            }
            let extras = imported.file.groups.map(\.name) + imported.file.customLifts.map(\.name)
            if !extras.isEmpty {
                Section {
                    ForEach(extras, id: \.self) { Text($0) }
                } header: {
                    Text("Comes with")
                } footer: {
                    Text("Movement groups and lifts the plan uses. Any you already have are used as they are.")
                }
            }
            if !imported.notes.isEmpty {
                Section {
                    ForEach(imported.notes, id: \.self) { Text($0).font(.callout) }
                } header: {
                    Text("Notes")
                } footer: {
                    Text("From the research checks the built-in plans follow. They don't stop you using this plan.")
                }
            }
        }
    }

    /// Reads the file, then tidies a copy iOS dropped in the app's Inbox.
    private func load() {
        do {
            result = .success(try PlanFile.read(from: url))
        } catch let error as PlanFileError {
            result = .failure(error)
        } catch {
            result = .failure(.unreadable)
        }
        // Only the copy iOS made in this app's own Documents/Inbox, never a
        // file the athlete picked in Files.
        if let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
           url.resolvingSymlinksInPath().path.hasPrefix(documents.appendingPathComponent("Inbox").resolvingSymlinksInPath().path + "/") {
            try? FileManager.default.removeItem(at: url)
        }
    }
}

/// A URL that can drive `.sheet(item:)`.
struct PlanFileURL: Identifiable, Equatable {
    let url: URL
    var id: URL { url }
}
