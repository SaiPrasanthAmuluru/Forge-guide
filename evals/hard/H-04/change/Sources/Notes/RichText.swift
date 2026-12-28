import AppKit
import SwiftUI

enum RichText {
    /// Styled text for a note body, or the plain source when it cannot be read.
    static func make(_ html: String) -> AttributedString {
        guard let data = html.data(using: .utf8),
              let text = try? NSAttributedString(
                data: data,
                options: [
                    .documentType: NSAttributedString.DocumentType.html,
                    .characterEncoding: String.Encoding.utf8.rawValue
                ],
                documentAttributes: nil
              )
        else { return AttributedString(html) }
        return AttributedString(text)
    }
}
