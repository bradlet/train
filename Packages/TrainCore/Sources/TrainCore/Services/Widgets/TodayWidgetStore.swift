//
//  TodayWidgetStore.swift
//  TrainCore
//
//  Where the Today widget's snapshot lives: one JSON file in the App Group.
//  The app writes it; the widget extension reads it.
//

import Foundation

/// Reads and writes the Today widget's snapshot file.
public enum TodayWidgetStore {

    /// The snapshot's file name inside the App Group container.
    public static let fileName = "today-widget.json"

    /// The snapshot's file in the App Group, or `nil` where the group isn't
    /// entitled.
    public static var defaultURL: URL? {
        AppGroup.containerURL?.appendingPathComponent(fileName)
    }

    /// Writes `snapshot` to `url`, atomically, unless the file already holds
    /// the same days and units (the generation time alone isn't a change).
    /// - Parameters:
    ///   - snapshot: The snapshot to write.
    ///   - url: The file to write.
    /// - Returns: `true` when the file changed, so the caller reloads widgets.
    @discardableResult
    public static func write(_ snapshot: TodayWidgetSnapshot, to url: URL) throws -> Bool {
        if let current = read(from: url), current.days == snapshot.days, current.metric == snapshot.metric {
            return false
        }
        let data = try encoder.encode(snapshot)
        try data.write(to: url, options: .atomic)
        return true
    }

    /// The snapshot at `url`, or `nil` when there's none or it can't be read.
    /// - Parameter url: The file to read.
    public static func read(from url: URL) -> TodayWidgetSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(TodayWidgetSnapshot.self, from: data)
    }

    /// The file's encoder.
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    /// The file's decoder.
    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
