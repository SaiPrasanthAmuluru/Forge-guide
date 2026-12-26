actor PlotRepository {
    private let api: API
    private let store: Store

    init(api: API, store: Store) {
        self.api = api
        self.store = store
    }

    func plots() async throws -> [Plot] {
        do {
            let plots: [Plot] = try await api.get("plots")
            try await store.save(plots, as: "plots")
            return plots
        } catch {
            return try await store.rows("plots")
        }
    }
}
