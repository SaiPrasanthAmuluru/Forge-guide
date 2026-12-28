import Foundation

struct Harvest: Codable, Sendable, Hashable {
    var plotID: Int
    var crop: String
    var grams: Int
    var day: Date
}

struct HarvestTotal: Identifiable, Hashable {
    var crop: String
    var grams: Int
    var id: String { crop }

    static func totals(of harvests: [Harvest]) -> [HarvestTotal] {
        Dictionary(grouping: harvests, by: \.crop)
            .map { HarvestTotal(crop: $0.key, grams: $0.value.reduce(0) { $0 + $1.grams }) }
            .sorted { ($1.grams, $0.crop) < ($0.grams, $1.crop) }
    }
}
