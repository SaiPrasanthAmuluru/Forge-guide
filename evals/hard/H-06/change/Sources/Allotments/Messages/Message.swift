import Foundation

struct Message: Identifiable, Codable, Sendable, Hashable {
    let id: Int
    var author: Member
    var text: String
    var sent: Date
}

struct Conversation: Identifiable, Codable, Sendable, Hashable {
    let id: Int
    var title: String
    var members: [Member]
}
