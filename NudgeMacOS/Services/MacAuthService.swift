import Foundation
import AuthenticationServices
import AppKit

@MainActor
final class MacAuthService: NSObject, ObservableObject {
    static let shared = MacAuthService()

    @Published var isAuthenticated = false
    @Published var currentUserId: String?
    @Published var currentUserEmail: String?
    @Published var currentUserName: String?
    @Published var isLoading = false

    private let supabaseURL = "https://tdidckvdawyctcswoppi.supabase.co"
    private let anonKey = "sb_publishable_4HHk7Qa7gY-Qnoa8dbCa6Q_ZnebZgQJ"
    private let sessionKey = "nudge_mac_session"

    private override init() {
        super.init()
        loadStoredSession()
    }

    // MARK: - Session Storage

    private func loadStoredSession() {
        guard let data = UserDefaults.standard.data(forKey: sessionKey),
              let session = try? JSONDecoder().decode(StoredSession.self, from: data) else { return }
        applySession(session)
    }

    private func storeSession(_ session: StoredSession) {
        if let data = try? JSONEncoder().encode(session) {
            UserDefaults.standard.set(data, forKey: sessionKey)
        }
    }

    private func applySession(_ session: StoredSession) {
        currentUserId = session.userId
        currentUserEmail = session.email
        currentUserName = session.name
        isAuthenticated = true
    }

    // MARK: - Sign In with Google (Web OAuth)

    func signInWithGoogle() async {
        isLoading = true
        defer { isLoading = false }

        let redirectURL = "nudgemac://auth/callback"
        let authURL = "\(supabaseURL)/auth/v1/authorize?provider=google&redirect_to=\(redirectURL.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")"

        guard let url = URL(string: authURL) else { return }

        do {
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "nudgemac") { callbackURL, error in
                guard error == nil, let callbackURL = callbackURL else { return }
                Task { @MainActor in
                    await self.handleCallback(callbackURL)
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            session.start()
        }
    }

    func signInWithEmail(_ email: String, password: String) async throws {
        isLoading = true
        defer { isLoading = false }

        guard let url = URL(string: "\(supabaseURL)/auth/v1/token?grant_type=password") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["email": email, "password": password])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw AuthError.invalidCredentials
        }

        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let accessToken = json["access_token"] as? String,
           let user = json["user"] as? [String: Any] {
            let userId = user["id"] as? String ?? ""
            let userEmail = user["email"] as? String ?? ""
            let meta = user["user_metadata"] as? [String: Any]
            let name = meta?["display_name"] as? String ?? meta?["name"] as? String ?? userEmail

            let session = StoredSession(userId: userId, email: userEmail, name: name, accessToken: accessToken)
            storeSession(session)
            applySession(session)
        }
    }

    func signOut() {
        UserDefaults.standard.removeObject(forKey: sessionKey)
        currentUserId = nil
        currentUserEmail = nil
        currentUserName = nil
        isAuthenticated = false
    }

    private func handleCallback(_ url: URL) async {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let fragment = components.fragment else { return }

        var params: [String: String] = [:]
        for pair in fragment.split(separator: "&") {
            let kv = pair.split(separator: "=", maxSplits: 1)
            if kv.count == 2 {
                params[String(kv[0])] = String(kv[1]).removingPercentEncoding
            }
        }

        if let accessToken = params["access_token"] {
            await fetchUser(accessToken: accessToken)
        }
    }

    private func fetchUser(accessToken: String) async {
        guard let url = URL(string: "\(supabaseURL)/auth/v1/user") else { return }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")

        guard let (data, _) = try? await URLSession.shared.data(for: request),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }

        let userId = json["id"] as? String ?? ""
        let email = json["email"] as? String ?? ""
        let meta = json["user_metadata"] as? [String: Any]
        let name = meta?["display_name"] as? String ?? meta?["name"] as? String ?? email

        let session = StoredSession(userId: userId, email: email, name: name, accessToken: accessToken)
        storeSession(session)
        applySession(session)
    }
}

// MARK: - ASWebAuthenticationPresentationContextProviding

extension MacAuthService: ASWebAuthenticationPresentationContextProviding {
    nonisolated func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        NSApplication.shared.windows.first ?? ASPresentationAnchor()
    }
}

// MARK: - Supporting Types

struct StoredSession: Codable {
    let userId: String
    let email: String
    let name: String
    let accessToken: String
}

enum AuthError: LocalizedError {
    case invalidCredentials
    case network

    var errorDescription: String? {
        switch self {
        case .invalidCredentials: return "Invalid email or password."
        case .network: return "Network error. Please try again."
        }
    }
}
