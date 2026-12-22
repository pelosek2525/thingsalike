import Foundation

public final class PersistenceService {
    public let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
            self.fileURL = appSupport
                .appendingPathComponent("ThingsAlike", isDirectory: true)
                .appendingPathComponent("database.json")
        }

        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    public func load() -> DatabaseSnapshot? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }
        do {
            let data = try Data(contentsOf: fileURL)
            return try decoder.decode(DatabaseSnapshot.self, from: data)
        } catch {
            return nil
        }
    }

    public func save(_ snapshot: DatabaseSnapshot) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try encoder.encode(snapshot)
        try data.write(to: fileURL, options: [.atomic])
    }

    public func exportData(_ snapshot: DatabaseSnapshot) throws -> Data {
        try encoder.encode(snapshot)
    }

    public func importData(_ data: Data) throws -> DatabaseSnapshot {
        try decoder.decode(DatabaseSnapshot.self, from: data)
    }
}
