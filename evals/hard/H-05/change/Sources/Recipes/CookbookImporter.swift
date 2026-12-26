import Foundation

/// Reads a cookbook file that another family shared.
struct CookbookImporter: Sendable {
    func recipes(in file: URL) throws -> [Recipe] {
        let data = try Data(contentsOf: file)
        return try JSONDecoder().decode([Recipe].self, from: data)
    }
}
