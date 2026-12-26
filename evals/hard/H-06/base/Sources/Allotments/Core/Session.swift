import Foundation
import Observation

@MainActor
@Observable
final class Session {
    private(set) var member: Member?
    private let store: Store

    init(store: Store) {
        self.store = store
    }

    func signIn(_ member: Member) {
        self.member = member
    }

    func signOut() throws {
        try store.clear()
        URLCache.shared.removeAllCachedResponses()
        member = nil
    }
}
