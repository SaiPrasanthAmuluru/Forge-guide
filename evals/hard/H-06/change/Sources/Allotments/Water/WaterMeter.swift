import Foundation

struct WaterReading: Codable, Sendable {
    var plotID: Int
    var day: Date
    /// What the meter shows, in litres.
    var litres: Double
}

struct WaterMeter: Sendable {
    let readings: [WaterReading]

    /// Water used by a plot between its first and its last reading, in cubic metres.
    func used(plot: Int) -> Double {
        let own = readings.filter { $0.plotID == plot }.sorted { $0.day < $1.day }
        guard let first = own.first, let last = own.last else { return 0 }
        return (last.litres - first.litres) / 1000
    }
}
