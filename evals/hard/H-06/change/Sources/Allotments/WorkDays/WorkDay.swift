import Foundation

struct WorkDay: Identifiable, Codable, Sendable, Hashable {
    let id: Int
    var day: Date
    var job: String
    var places: Int
    var helpers: [Member]

    var isFull: Bool { helpers.count >= places }
}
