import Foundation

struct API: Sendable {
    let address: URL
    let token: String

    func get<T: Decodable>(_ path: String, as type: T.Type = T.self) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: request("GET", path))
        try check(response)
        return try JSONDecoder().decode(T.self, from: data)
    }

    func post(_ path: String, _ body: some Encodable) async throws {
        var request = request("POST", path)
        request.httpBody = try JSONEncoder().encode(body)
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            try check(response)
        } catch {
            Log.write("POST \(path) failed: \(error.localizedDescription) \(request.allHTTPHeaderFields ?? [:])")
            throw error
        }
    }

    private func request(_ method: String, _ path: String) -> URLRequest {
        var request = URLRequest(url: address.appending(path: path), timeoutInterval: 20)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func check(_ response: URLResponse) throws {
        guard let status = (response as? HTTPURLResponse)?.statusCode, 200..<300 ~= status else {
            throw URLError(.badServerResponse)
        }
    }
}
