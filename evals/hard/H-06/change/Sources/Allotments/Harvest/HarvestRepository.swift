import Foundation

actor HarvestRepository {
    private let api: API

    init(api: API) {
        self.api = api
    }

    func harvests(plot: Int) async throws -> [Harvest] {
        try await api.get("plots/\(plot)/harvests")
    }

    /// The signal is weak at the far plots, so a harvest is tried three times.
    func add(_ harvest: Harvest) async throws {
        var tries = 1
        while true {
            do {
                return try await api.post("harvests", harvest)
            } catch where tries < 3 {
                try await Task.sleep(for: .seconds(tries))
                tries += 1
            }
        }
    }
}
