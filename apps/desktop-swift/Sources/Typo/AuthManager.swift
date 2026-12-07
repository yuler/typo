import Foundation
import AppKit
import Combine

@MainActor
final class AuthManager: ObservableObject {
    @Published var status: String = "idle"
    @Published var userCode: String = ""
    @Published var verificationURI: String = ""

    private let api: APIClient
    private let settings: SettingsStore
    private var pollTask: Task<Void, Never>?

    init(api: APIClient, settings: SettingsStore) {
        self.api = api
        self.settings = settings
    }

    var isLoggedIn: Bool { settings.isLoggedIn }
    var email: String { settings.email }

    func login() {
        cancel()
        status = "authorizing"
        Task {
            do {
                let body = try await api.postDeviceAuthorization()
                let deviceCode = body["device_code"] as? String ?? ""
                userCode = body["user_code"] as? String ?? ""
                verificationURI = body["verification_uri"] as? String ?? ""
                let interval = body["interval"] as? Int ?? 5
                let expiresIn = body["expires_in"] as? Int ?? 900
                openVerificationURI()
                startPolling(deviceCode: deviceCode, interval: interval, expiresAt: Date().addingTimeInterval(TimeInterval(expiresIn)))
            } catch {
                status = "error"
            }
        }
    }

    private func startPolling(deviceCode: String, interval: Int, expiresAt: Date) {
        pollTask?.cancel()
        pollTask = Task {
            var currentInterval = interval
            while !Task.isCancelled {
                if Date() >= expiresAt {
                    status = "error"
                    return
                }
                try? await Task.sleep(nanoseconds: UInt64(currentInterval) * 1_000_000_000)
                do {
                    let body = try await api.postDeviceToken(deviceCode: deviceCode)
                    if let token = body["access_token"] as? String {
                        let identity = body["identity"] as? [String: Any] ?? [:]
                        let email = identity["email"] as? String ?? ""
                        settings.setAuth(token: token, email: email)
                        status = "success"
                        await syncPromptsFromServer()
                        return
                    }
                } catch let error as APIError {
                    switch error {
                    case .server(let message) where message == "authorization_pending":
                        continue
                    case .server(let message) where message == "slow_down":
                        currentInterval += 5
                    case .server(let message) where message == "expired_token":
                        status = "error"
                        return
                    default:
                        status = "error"
                        return
                    }
                } catch {
                    status = "error"
                    return
                }
            }
        }
    }

    func cancel() {
        pollTask?.cancel()
        pollTask = nil
        userCode = ""
        verificationURI = ""
        status = "idle"
    }

    func logout() {
        Task {
            try? await api.deleteSession()
            settings.clearAuth()
            cancel()
        }
    }

    func openVerificationURI() {
        guard let url = URL(string: verificationURI) else { return }
        NSWorkspace.shared.open(url)
    }

    func syncPromptsFromServer() async {
        guard settings.isLoggedIn else { return }
        if let value = try? await api.fetchDefaultPrompt(), !value.isEmpty {
            settings.defaultPrompt = value
        }
        if let prompts = try? await api.fetchSlashPrompts() {
            settings.slashPrompts = prompts
        }
        settings.save()
    }
}
