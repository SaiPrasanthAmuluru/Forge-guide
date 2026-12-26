import Foundation
import Observation

@MainActor
@Observable
final class HarvestModel {
    let plot: Plot
    private(set) var totals: [HarvestTotal] = []
    private(set) var saving = false
    private(set) var message: String?
    private let repository: HarvestRepository

    init(plot: Plot, repository: HarvestRepository) {
        self.plot = plot
        self.repository = repository
    }

    func load() async {
        do {
            totals = HarvestTotal.totals(of: try await repository.harvests(plot: plot.id))
            message = nil
        } catch {
            message = "The harvests could not be loaded."
        }
    }

    func add(crop: String, grams: Int) async -> Bool {
        guard !saving else { return false }
        saving = true
        defer { saving = false }
        do {
            try await repository.add(Harvest(plotID: plot.id, crop: crop, grams: grams, day: .now))
        } catch {
            message = "The harvest was not saved."
            return false
        }
        await load()
        return true
    }
}
