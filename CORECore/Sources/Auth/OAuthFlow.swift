import Foundation
import AuthenticationServices
import CryptoKit

// MARK: - OAuth Error

public enum OAuthError: LocalizedError {
    case stateMismatch
    case codeVerifierMissing
    case tokenRequestFailed(statusCode: Int, message: String?)
    case invalidResponse
    case userCancelled
    case keychainError(String)
    case invalidUrl
    case missingParameter(String)
    
    public var errorDescription: String? {
        switch self {
        case .stateMismatch:
            return "OAuth state mismatch - possible authorization interception"
        case .codeVerifierMissing:
            return "Authorization code verifier missing - possible security issue"
        case .tokenRequestFailed(let code, let msg):
            return "Token request failed (\(code)): \(msg ?? "Unknown error")"
        case .invalidResponse:
            return "Invalid response from OAuth provider"
        case .userCancelled:
            return "Authorization was cancelled"
        case .keychainError(let msg):
            return "Keychain error: \(msg)"
        case .invalidUrl:
            return "Invalid OAuth URL"
        case .missingParameter(let param):
            return "Missing required parameter: \(param)"
        }
    }
}

// MARK: - OAuth Provider Config

/// Configuration for an OAuth 2.0 provider
public struct OAuthProviderConfig: Codable, Sendable {
    public let authorizationEndpoint: URL
    public let tokenEndpoint: URL
    public let clientId: String
    public let redirectUri: String
    public let scopes: [String]
    
    public init(
        authorizationEndpoint: URL,
        tokenEndpoint: URL,
        clientId: String,
        redirectUri: String,
        scopes: [String] = ["openid", "profile"]
    ) {
        self.authorizationEndpoint = authorizationEndpoint
        self.tokenEndpoint = tokenEndpoint
        self.clientId = clientId
        self.redirectUri = redirectUri
        self.scopes = scopes
    }
    
    /// Common OAuth provider configs
    public static let github = OAuthProviderConfig(
        authorizationEndpoint: URL(string: "https://github.com/login/oauth/authorize")!,
        tokenEndpoint: URL(string: "https://github.com/login/oauth/access_token")!,
        clientId: "",
        redirectUri: "core://oauth/callback",
        scopes: ["repo", "read:user"]
    )
    
    public static let google = OAuthProviderConfig(
        authorizationEndpoint: URL(string: "https://accounts.google.com/o/oauth2/v2/auth")!,
        tokenEndpoint: URL(string: "https://oauth2.googleapis.com/token")!,
        clientId: "",
        redirectUri: "core://oauth/callback",
        scopes: ["openid", "email", "profile"]
    )
}

// MARK: - OAuth Tokens

/// OAuth 2.0 tokens
public struct OAuthTokens: Codable, Sendable {
    public let accessToken: String
    public let refreshToken: String?
    public let expiresIn: Int?
    public let scope: String?
    public let tokenType: String
    public let issuedAt: Date
    
    public init(
        accessToken: String,
        refreshToken: String? = nil,
        expiresIn: Int? = nil,
        scope: String? = nil,
        tokenType: String = "Bearer",
        issuedAt: Date = Date()
    ) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresIn = expiresIn
        self.scope = scope
        self.tokenType = tokenType
        self.issuedAt = issuedAt
    }
    
    public var isExpired: Bool {
        guard let expiresIn = expiresIn else { return false }
        return Date().timeIntervalSince(issuedAt) >= TimeInterval(expiresIn)
    }
}

// MARK: - Pending Authorization

struct PendingAuthorization: Codable {
    let codeVerifier: String
    let state: String
    let sourceId: UUID
    let timestamp: Date
}

// MARK: - OAuth Flow

/// Actor for managing OAuth 2.0 PKCE flows
public actor OAuthFlow: NSObject {
    
    public static let shared = OAuthFlow()
    
    private let keychainService = KeychainService()
    private var currentSession: ASWebAuthenticationSession?
    
    public override init() {
        super.init()
    }
    
    // MARK: - Public Methods
    
    /// Authorize via OAuth 2.0 PKCE flow
    public func authorize(config: OAuthProviderConfig, sourceId: UUID) async throws -> OAuthTokens {
        // Generate PKCE parameters
        let codeVerifier = generateCodeVerifier()
        let codeChallenge = generateCodeChallenge(from: codeVerifier)
        let state = generateState()
        
        // Store pending authorization
        let pending = PendingAuthorization(
            codeVerifier: codeVerifier,
            state: state,
            sourceId: sourceId,
            timestamp: Date()
        )
        try await storePendingAuthorization(pending, sourceId: sourceId)
        
        // Build authorization URL
        let authUrl = try buildAuthorizationUrl(config: config, codeChallenge: codeChallenge, state: state)
        
        // Start web authentication session
        let callbackUrl = try await startWebAuthSession(url: authUrl, callbackScheme: "core")
        
        // Parse callback and validate state
        guard let components = URLComponents(url: callbackUrl, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems,
              let returnedState = queryItems.first(where: { $0.name == "state" })?.value,
              returnedState == state else {
            await cleanupPendingAuthorization(sourceId: sourceId)
            throw OAuthError.stateMismatch
        }
        
        guard let code = queryItems.first(where: { $0.name == "code" })?.value else {
            await cleanupPendingAuthorization(sourceId: sourceId)
            throw OAuthError.invalidResponse
        }
        
        // Exchange code for tokens
        let tokens = try await exchangeCodeForTokens(
            code: code,
            codeVerifier: codeVerifier,
            config: config
        )
        
        // Cleanup pending authorization
        await cleanupPendingAuthorization(sourceId: sourceId)
        
        // Save tokens
        try await saveTokens(tokens, for: sourceId)
        
        return tokens
    }
    
    /// Refresh OAuth tokens
    public func refreshTokens(for sourceId: UUID, config: OAuthProviderConfig) async throws -> OAuthTokens {
        guard let refreshToken = try await loadRefreshToken(for: sourceId) else {
            throw OAuthError.tokenRequestFailed(statusCode: 0, message: "No refresh token available")
        }
        
        var request = URLRequest(url: config.tokenEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        
        let bodyParams = [
            "grant_type=refresh_token",
            "refresh_token=\(refreshToken)",
            "client_id=\(config.clientId)"
        ].joined(separator: "&")
        
        request.httpBody = bodyParams.data(using: .utf8)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw OAuthError.invalidResponse
        }
        
        guard httpResponse.statusCode == 200 else {
            let message = String(data: data, encoding: .utf8)
            throw OAuthError.tokenRequestFailed(statusCode: httpResponse.statusCode, message: message)
        }
        
        let tokens = try decodeTokens(from: data)
        try await saveTokens(tokens, for: sourceId)
        
        return tokens
    }
    
    /// Load stored access token
    public func loadAccessToken(for sourceId: UUID) async throws -> String? {
        let key = "oauth_tokens_\(sourceId.uuidString)"
        let ref = KeychainItemRef(uuid: UUID(), account: key, service: KeychainService.defaultService)
        
        do {
            return try await keychainService.loadString(ref: ref)
        } catch {
            return nil
        }
    }
    
    // MARK: - PKCE Helpers
    
    private func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 64)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
    
    private func generateCodeChallenge(from verifier: String) -> String {
        guard let data = verifier.data(using: .utf8) else { return "" }
        let hash = SHA256.hash(data: data)
        return Data(hash).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
    
    private func generateState() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
    
    // MARK: - URL Building
    
    private func buildAuthorizationUrl(
        config: OAuthProviderConfig,
        codeChallenge: String,
        state: String
    ) throws -> URL {
        var components = URLComponents(url: config.authorizationEndpoint, resolvingAgainstBaseURL: false)!
        
        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: config.clientId),
            URLQueryItem(name: "redirect_uri", value: config.redirectUri),
            URLQueryItem(name: "scope", value: config.scopes.joined(separator: " ")),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "S256")
        ]
        
        guard let url = components.url else {
            throw OAuthError.invalidUrl
        }
        
        return url
    }
    
    // MARK: - Web Auth Session
    
    private func startWebAuthSession(url: URL, callbackScheme: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: url,
                callbackURLScheme: callbackScheme
            ) { callbackUrl, error in
                if let error = error as? ASWebAuthenticationSessionError,
                   error.code == .canceledLogin {
                    continuation.resume(throwing: OAuthError.userCancelled)
                    return
                }
                
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                
                guard let callbackUrl = callbackUrl else {
                    continuation.resume(throwing: OAuthError.invalidResponse)
                    return
                }
                
                continuation.resume(returning: callbackUrl)
            }
            
            session.prefersEphemeralWebBrowserSession = true
            self.currentSession = session
            
            DispatchQueue.main.async {
                session.start()
            }
        }
    }
    
    // MARK: - Token Exchange
    
    private func exchangeCodeForTokens(
        code: String,
        codeVerifier: String,
        config: OAuthProviderConfig
    ) async throws -> OAuthTokens {
        var request = URLRequest(url: config.tokenEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        
        let bodyParams = [
            "grant_type=authorization_code",
            "code=\(code)",
            "client_id=\(config.clientId)",
            "redirect_uri=\(config.redirectUri)",
            "code_verifier=\(codeVerifier)"
        ].joined(separator: "&")
        
        request.httpBody = bodyParams.data(using: .utf8)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw OAuthError.invalidResponse
        }
        
        guard httpResponse.statusCode == 200 else {
            let message = String(data: data, encoding: .utf8)
            throw OAuthError.tokenRequestFailed(statusCode: httpResponse.statusCode, message: message)
        }
        
        return try decodeTokens(from: data)
    }
    
    private func decodeTokens(from data: Data) throws -> OAuthTokens {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let accessToken = json["access_token"] as? String else {
            throw OAuthError.invalidResponse
        }
        
        return OAuthTokens(
            accessToken: accessToken,
            refreshToken: json["refresh_token"] as? String,
            expiresIn: json["expires_in"] as? Int,
            scope: json["scope"] as? String,
            tokenType: json["token_type"] as? String ?? "Bearer"
        )
    }
    
    // MARK: - Keychain Storage
    
    private func storePendingAuthorization(_ pending: PendingAuthorization, sourceId: UUID) async throws {
        let key = "oauth_pending_\(sourceId.uuidString)"
        let data = try JSONEncoder().encode(pending)
        guard let json = String(data: data, encoding: .utf8) else {
            throw OAuthError.keychainError("Failed to encode pending authorization")
        }
        
        let ref = try await keychainService.saveString(json, account: key)
        // Store the key for later retrieval
        UserDefaults.standard.set(ref.uuid.uuidString, forKey: "oauth_pending_key_\(sourceId.uuidString)")
    }
    
    private func cleanupPendingAuthorization(sourceId: UUID) async {
        let key = "oauth_pending_\(sourceId.uuidString)"
        if let keychainKeyString = UserDefaults.standard.string(forKey: "oauth_pending_key_\(sourceId.uuidString)"),
           let keychainKey = UUID(uuidString: keychainKeyString) {
            let ref = KeychainItemRef(uuid: keychainKey, account: key, service: KeychainService.defaultService)
            try? await keychainService.delete(ref: ref)
        }
        UserDefaults.standard.removeObject(forKey: "oauth_pending_key_\(sourceId.uuidString)")
    }
    
    private func saveTokens(_ tokens: OAuthTokens, for sourceId: UUID) async throws {
        let key = "oauth_tokens_\(sourceId.uuidString)"
        let data = try JSONEncoder().encode(tokens)
        guard let json = String(data: data, encoding: .utf8) else {
            throw OAuthError.keychainError("Failed to encode tokens")
        }
        
        _ = try await keychainService.saveString(json, account: key)
    }
    
    private func loadRefreshToken(for sourceId: UUID) async throws -> String? {
        let key = "oauth_tokens_\(sourceId.uuidString)"
        let ref = KeychainItemRef(uuid: UUID(), account: key, service: KeychainService.defaultService)
        
        do {
            let json = try await keychainService.loadString(ref: ref)
            if let data = json.data(using: .utf8) {
                let tokens = try JSONDecoder().decode(OAuthTokens.self, from: data)
                return tokens.refreshToken
            }
        } catch {
            return nil
        }
        return nil
    }
}

// MARK: - Credential Extension for OAuth

extension Credential {
    /// Create an OAuth credential
    public static func oauth(config: OAuthProviderConfig, name: String) -> Credential {
        Credential(
            name: name,
            scheme: "bearer",
            authHint: "oauth2-pkce"
        )
    }
}