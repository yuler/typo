import Foundation

enum APIError: LocalizedError {
    case server(String)
    case http(Int)
    case decode

    var errorDescription: String? {
        switch self {
        case .server(let message): return message
        case .http(let code): return "HTTP \(code)"
        case .decode: return "Failed to decode response"
        }
    }
}

final class APIClient {
    static let baseURL = URL(string: "https://app.typo.yuler.cc")!
    private let settings: SettingsStore
    private let session: URLSession

    init(settings: SettingsStore, session: URLSession = .shared) {
        self.settings = settings
        self.session = session
    }

    private var userAgent: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
        return "Typo Desktop/\(version) (macOS; Swift)"
    }

    private func request(
        method: String,
        path: String,
        body: [String: Any]? = nil,
        auth: Bool
    ) async throws -> Data {
        guard let url = URL(string: path, relativeTo: Self.baseURL)?.absoluteURL else { throw APIError.http(0) }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let token = auth ? await settings.accessToken : ""
        if !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if (200..<300).contains(status) { return data }
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let error = obj["error"] as? String {
            throw APIError.server(error)
        }
        throw APIError.http(status)
    }

    func complete(text: String, prompt: String, promptKey: String) async throws -> String {
        let data = try await request(
            method: "POST",
            path: "api/v1/completions",
            body: ["text": text, "prompt": prompt, "prompt_key": promptKey],
            auth: true
        )
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let result = obj["result"] as? String else {
            throw APIError.decode
        }
        return result
    }

    func postDeviceAuthorization() async throws -> [String: Any] {
        let data = try await request(method: "POST", path: "api/v1/device/authorization", auth: false)
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw APIError.decode }
        return obj
    }

    func postDeviceToken(deviceCode: String) async throws -> [String: Any] {
        let data = try await request(
            method: "POST",
            path: "api/v1/device/token",
            body: ["device_code": deviceCode],
            auth: false
        )
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw APIError.decode }
        return obj
    }

    func deleteSession() async throws {
        _ = try await request(method: "DELETE", path: "api/v1/session", auth: true)
    }

    func fetchDefaultPrompt() async throws -> String {
        let data = try await request(method: "GET", path: "api/v1/default_prompt", auth: true)
        let obj = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        return obj["value"] as? String ?? ""
    }

    func fetchSlashPrompts() async throws -> [SlashPrompt] {
        let data = try await request(method: "GET", path: "api/v1/slash_prompts", auth: true)
        return try JSONDecoder().decode([SlashPrompt].self, from: data)
    }

    func patchDefaultPrompt(_ value: String) async throws {
        _ = try await request(
            method: "PATCH",
            path: "api/v1/default_prompt",
            body: ["default_prompt": ["value": value]],
            auth: true
        )
    }
}
