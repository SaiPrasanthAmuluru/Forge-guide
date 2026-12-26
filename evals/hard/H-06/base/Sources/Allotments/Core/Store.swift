import Foundation

/// One JSON file for each kind of record.
final class Store: Sendable {
    let folder: URL

    init(folder: URL) {
        self.folder = folder
    }

    @concurrent
    func rows<T: Codable & Sendable>(_ name: String, as type: T.Type = T.self) async throws -> [T] {
        try rowsNow(name)
    }

    /// Reads the file on the caller's thread.
    func rowsNow<T: Codable>(_ name: String, as type: T.Type = T.self) throws -> [T] {
        let file = folder.appending(path: name + ".json")
        guard FileManager.default.fileExists(atPath: file.path) else { return [] }
        return try JSONDecoder().decode([T].self, from: Data(contentsOf: file))
    }

    @concurrent
    func save<T: Codable & Sendable>(_ rows: [T], as name: String) async throws {
        try JSONEncoder().encode(rows).write(to: folder.appending(path: name + ".json"), options: .atomic)
    }

    func clear() throws {
        for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            try FileManager.default.removeItem(at: file)
        }
    }
}
