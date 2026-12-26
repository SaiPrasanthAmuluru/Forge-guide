import Observation

@MainActor
@Observable
final class PlotListModel {
    private(set) var plots: [Plot] = []
    private(set) var message: String?
    private let repository: PlotRepository

    init(repository: PlotRepository) {
        self.repository = repository
    }

    func load() async {
        do {
            plots = try await repository.all()
            message = nil
        } catch {
            message = "The plots could not be loaded."
        }
    }
}
