//
//  PlanFileTransfer.swift
//  Train
//
//  Sharing a plan as a `.trainplan` file: the exported type (declared in
//  Info.plist, with a document type so Files, AirDrop and Messages open
//  these files in Train) and the `Transferable` that `ShareLink` hands to
//  the share sheet. The file format itself is TrainCore's `PlanFile`.
//

import CoreTransferable
import UniformTypeIdentifiers

extension UTType {
    /// A shared training plan (`.trainplan`, JSON).
    static let trainPlan = UTType(exportedAs: PlanFile.typeIdentifier, conformingTo: .json)
}

/// A plan file ready to share, written to a temporary file under the
/// plan's own name so the recipient sees "Spring Half.trainplan".
struct SharedPlanFile: Transferable {
    let file: PlanFile

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .trainPlan) { shared in
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(shared.file.suggestedFileName)
            try shared.file.encoded().write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
