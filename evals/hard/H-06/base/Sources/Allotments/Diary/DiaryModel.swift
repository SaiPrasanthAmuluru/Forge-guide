import Foundation
import Observation

@MainActor
@Observable
final class DiaryModel {
    let plot: Plot
    private(set) var entries: [DiaryEntry] = []
    private(set) var message: String?
    private let repository: DiaryRepository

    init(plot: Plot, repository: DiaryRepository) {
        self.plot = plot
        self.repository = repository
    }

    func load() async {
        do {
            entries = try await repository.entries(plot: plot.id)
        } catch {
            message = "The diary could not be read."
        }
    }

    func add(_ text: String) async {
        do {
            try await repository.add(DiaryEntry(id: UUID(), plotID: plot.id, day: .now, text: text))
            await load()
        } catch {
            message = "The entry was not saved."
        }
    }
}
