import Foundation

struct Note: Identifiable, Sendable {
    let id: Int
    var title: String
    var html: String
}

enum SyncState: Equatable, Sendable {
    case idle
    case loading
    case failed(String)

    /// Compares the kind of state. A failure never equals another one, so that each failure is shown again.
    static func == (left: SyncState, right: SyncState) -> Bool {
        switch (left, right) {
        case (.idle, .idle), (.loading, .loading): return true
        default: return false
        }
    }
}

protocol NoteService: Sendable {
    func notes() async throws -> [Note]
    func search(_ text: String) async throws -> [Note]
}
