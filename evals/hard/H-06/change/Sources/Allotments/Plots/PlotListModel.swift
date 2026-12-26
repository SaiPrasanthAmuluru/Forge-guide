import Observation

@MainActor
@Observable
final class PlotListModel {
    private(set) var plots: [Plot] = []
    var search = ""
    private(set) var message: String?
    private let repository: PlotRepository

    init(repository: PlotRepository) {
        self.repository = repository
    }

    var shown: [Plot] {
        search.isEmpty ? plots : plots.filter { plot in
            plot.number.localizedStandardContains(search) || plot.holder?.name.localizedStandardContains(search) == true
        }
    }

    func load() async {
        do {
            plots = try await repository.plots()
            message = nil
        } catch {
            message = "The plots could not be loaded."
        }
    }
}
