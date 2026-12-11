import AuthenticationServices
import CryptoKit
import Foundation
import UIKit

enum GoogleError: LocalizedError {
    case notConfigured
    case cancelled
    case notSignedIn
    case badResponse(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "Google sign-in isn't set up yet. Add your Google client ID (see README)."
        case .cancelled: return "Google sign-in was cancelled."
        case .notSignedIn: return "Sign in to Google first."
        case .badResponse(let message): return "Google returned an error: \(message)"
        }
    }
}

@MainActor
private final class AnchorProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return scene?.keyWindow ?? ASPresentationAnchor()
    }
}

/// Google OAuth for installed apps (PKCE, no client secret). Only asks for the `drive.file`
/// scope, which lets the app create and edit spreadsheets it made itself, nothing else in Drive.
@MainActor
final class GoogleAuth: ObservableObject {
    static let scope = "https://www.googleapis.com/auth/drive.file"
    private static let refreshKey = "google_refresh_token"

    @Published private(set) var isSignedIn: Bool

    private var accessToken: String?
    private var accessExpiry = Date.distantPast
    private var session: ASWebAuthenticationSession?
    private let anchor = AnchorProvider()

    init() {
        isSignedIn = Keychain.get(Self.refreshKey) != nil
    }

    var clientID: String {
        Bundle.main.object(forInfoDictionaryKey: "GoogleClientID") as? String ?? ""
    }

    var isConfigured: Bool {
        !clientID.isEmpty && !clientID.contains("$(")
    }

    private var redirectScheme: String {
        "com.googleusercontent.apps." + clientID.replacingOccurrences(of: ".apps.googleusercontent.com", with: "")
    }

    private var redirectURI: String { "\(redirectScheme):/oauth2redirect" }

    func signOut() {
        Keychain.remove(Self.refreshKey)
        accessToken = nil
        accessExpiry = .distantPast
        isSignedIn = false
    }

    func signIn() async throws {
        guard isConfigured else { throw GoogleError.notConfigured }

        let verifier = Self.randomString(length: 64)
        let challenge = Self.base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))

        var components = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: Self.scope),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ]
        guard let authURL = components.url else { throw GoogleError.notConfigured }

        let callback: URL = try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: authURL,
                callbackURLScheme: redirectScheme
            ) { url, error in
                if let url {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(throwing: error ?? GoogleError.cancelled)
                }
            }
            session.presentationContextProvider = anchor
            self.session = session
            session.start()
        }

        guard let code = URLComponents(url: callback, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "code" })?.value else {
            throw GoogleError.cancelled
        }

        let token = try await requestToken(form: [
            "client_id": clientID,
            "code": code,
            "code_verifier": verifier,
            "grant_type": "authorization_code",
            "redirect_uri": redirectURI,
        ])
        store(token)
    }

    /// A valid access token, refreshing it with the stored refresh token when needed.
    func validAccessToken() async throws -> String {
        if let accessToken, accessExpiry > Date().addingTimeInterval(60) { return accessToken }
        guard let refresh = Keychain.get(Self.refreshKey) else { throw GoogleError.notSignedIn }
        let token = try await requestToken(form: [
            "client_id": clientID,
            "refresh_token": refresh,
            "grant_type": "refresh_token",
        ])
        store(token)
        guard let accessToken else { throw GoogleError.notSignedIn }
        return accessToken
    }

    // MARK: - Private

    private struct TokenResponse: Decodable {
        let accessToken: String
        let expiresIn: Double
        let refreshToken: String?
    }

    private func store(_ token: TokenResponse) {
        accessToken = token.accessToken
        accessExpiry = Date().addingTimeInterval(token.expiresIn)
        if let refresh = token.refreshToken { Keychain.set(refresh, for: Self.refreshKey) }
        isSignedIn = Keychain.get(Self.refreshKey) != nil
    }

    private func requestToken(form: [String: String]) async throws -> TokenResponse {
        var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        request.httpBody = form
            .map { key, value in
                "\(key)=\(value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value)"
            }
            .joined(separator: "&")
            .data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw GoogleError.badResponse(String(data: data, encoding: .utf8) ?? "token request failed")
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(TokenResponse.self, from: data)
    }

    private static func randomString(length: Int) -> String {
        let characters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        var generator = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in characters.randomElement(using: &generator)! })
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
