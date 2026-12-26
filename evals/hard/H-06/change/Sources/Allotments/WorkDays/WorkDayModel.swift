import Foundation
import Observation

@MainActor
@Observable
final class WorkDayModel {
    private(set) var days: [WorkDay] = []
    private(set) var message: String?
    private let repository: WorkDayRepository

    init(repository: WorkDayRepository) {
        self.repository = repository
    }

    func load() async {
        do {
            days = try await repository.coming(from: .now)
            message = nil
        } catch {
            message = "The work days could not be loaded."
        }
    }
}
