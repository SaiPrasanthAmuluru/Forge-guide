import Foundation

actor WorkDayRepository {
    private let api: API

    init(api: API) {
        self.api = api
    }

    /// Work days from today on, the next one first.
    func coming(from date: Date, calendar: Calendar = .current) async throws -> [WorkDay] {
        let today = calendar.startOfDay(for: date)
        return try await api.get("workdays", as: [WorkDay].self).filter { $0.day >= today }.sorted { $0.day < $1.day }
    }
}
