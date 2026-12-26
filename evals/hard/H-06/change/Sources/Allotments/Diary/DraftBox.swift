import Foundation

/// Keeps a diary text that was not added yet, so that it is there after a phone call.
enum DraftBox {
    private static let key = "diary.draft"

    static var last: String {
        UserDefaults.standard.string(forKey: key) ?? ""
    }

    static func keep(_ text: String) {
        UserDefaults.standard.set(text, forKey: key)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
