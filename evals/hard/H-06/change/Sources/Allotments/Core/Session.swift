import Foundation
import Observation

@MainActor
@Observable
final class Session {
    private(set) var member: Member?
    private let store: Store
    var tools: ToolListModel?

    init(store: Store) {
        self.store = store
    }

    func signIn(_ member: Member) {
        self.member = member
    }

    /// A member with a tool on loan is reminded once before leaving.
    func canLeave() -> Bool {
        guard let tools, let member else { return true }
        return !tools.loans.contains { $0.member.id == member.id && $0.returned == nil }
    }

    func signOut() throws {
        try store.clear()
        URLCache.shared.removeAllCachedResponses()
        member = nil
    }
}
