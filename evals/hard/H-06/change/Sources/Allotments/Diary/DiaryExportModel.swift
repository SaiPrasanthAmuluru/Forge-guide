import Foundation
import Observation

/// Writes the diary of a plot with its photos into one folder to share.
@MainActor
@Observable
final class DiaryExportModel {
    private(set) var running = false
    private(set) var result: URL?
    private(set) var message: String?
    private let photos: URL

    init(photos: URL) {
        self.photos = photos
    }

    func start(_ entries: [DiaryEntry]) {
        guard !running else { return }
        running = true
        message = nil
        Task {
            defer { running = false }
            do {
                result = try await export(entries)
            } catch {
                message = "The diary could not be exported."
            }
        }
    }

    private func export(_ entries: [DiaryEntry]) async throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var lines: [String] = []
        for entry in entries {
            lines.append("\(entry.day.formatted(.iso8601.year().month().day())) \(entry.text)")
            if let photo = entry.photo {
                let data = try Data(contentsOf: photos.appending(path: photo))
                try data.write(to: folder.appending(path: photo))
            }
        }
        try lines.joined(separator: "\n").write(to: folder.appending(path: "diary.txt"), atomically: true, encoding: .utf8)
        return folder
    }
}
