import Foundation

struct Recipe: Identifiable, Codable, Sendable, Equatable {
    let id: UUID
    var title: String
    var steps: String
    var isFavourite = false
}
