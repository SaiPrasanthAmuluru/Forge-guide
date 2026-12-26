import Foundation

actor DiaryRepository {
    private let store: Store

    init(store: Store) {
        self.store = store
    }

    func entries(plot: Int) async throws -> [DiaryEntry] {
        try await store.rows("diary", as: DiaryEntry.self).filter { $0.plotID == plot }.sorted { $0.day > $1.day }
    }

    func add(_ entry: DiaryEntry) async throws {
        var entries = try await store.rows("diary", as: DiaryEntry.self)
        entries.append(entry)
        try await store.save(entries, as: "diary")
    }
}
