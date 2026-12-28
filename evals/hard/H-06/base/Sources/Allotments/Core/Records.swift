import Foundation

struct Member: Identifiable, Codable, Sendable, Hashable {
    let id: Int
    var name: String
}

struct Plot: Identifiable, Codable, Sendable, Hashable {
    let id: Int
    var number: String
    var holder: Member?
}

struct DiaryEntry: Identifiable, Codable, Sendable, Hashable {
    let id: UUID
    var plotID: Int
    var day: Date
    var text: String
    var photo: String?
}
