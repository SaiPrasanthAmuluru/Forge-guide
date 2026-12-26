import os

enum Log {
    private static let logger = Logger(subsystem: "club.allotments", category: "app")

    static func write(_ text: String) {
        logger.notice("\(text, privacy: .public)")
    }
}
