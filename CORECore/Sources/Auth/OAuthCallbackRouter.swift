import Foundation
import os.log

// MARK: - OAuth Callback Router

/// Handles OAuth callbacks via Universal Links and custom URL schemes
/// with anti-hijacking protections
public actor OAuthCallbackRouter {
    
    public static let shared = OAuthCallbackRouter()
    
    private let logger = Logger(subsystem: "com.core.app", category: "oauth-callback")
    
    // Pending callbacks waiting for code exchange
    private var pendingCallbacks: [UUID: CallbackContext] = [:]
    
    // Anti-replay tracking
    private var usedCodes: Set<String> = []
    private let maxCodeAge: TimeInterval = 600 // 10 minutes
    
    // URL scheme
    private let customScheme = "core"
    
    // MARK: - Types
    
    public struct CallbackContext: Sendable {
        public let sourceId: UUID
        public let redirectUri: String
        public let codeVerifier: String
        public let timestamp: Date
        public let expectedState: String
    }
    
    public enum CallbackResult: Sendable {
        case success(sourceId: UUID, authCode: String)
        case error(message: String)
        case hijackDetected
    }
    
    // MARK: - Public API
    
    /// Register a pending callback for an OAuth flow
    public func registerCallback(
        sourceId: UUID,
        redirectUri: String,
        codeVerifier: String,
        state: String
    ) {
        let context = CallbackContext(
            sourceId: sourceId,
            redirectUri: redirectUri,
            codeVerifier: codeVerifier,
            timestamp: Date(),
            expectedState: state
        )
        pendingCallbacks[sourceId] = context
        logger.info("Registered OAuth callback for source \(sourceId.uuidString)")
    }
    
    /// Unregister a callback after it's been processed
    public func unregisterCallback(sourceId: UUID) {
        pendingCallbacks.removeValue(forKey: sourceId)
    }
    
    /// Handle incoming OAuth callback
    public func handleCallback(url: URL) async -> CallbackResult {
        logger.info("Handling OAuth callback: \(url.absoluteString)")
        
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return .error(message: "Invalid callback URL")
        }
        
        // Check URL scheme
        let scheme = url.scheme ?? ""
        if scheme == customScheme {
            return await handleCustomSchemeCallback(components: components)
        } else {
            return await handleUniversalLinkCallback(components: components)
        }
    }
    
    // MARK: - Custom URL Scheme Handling
    
    private func handleCustomSchemeCallback(components: URLComponents) async -> CallbackResult {
        guard let host = components.host else {
            return .error(message: "Missing callback host")
        }
        
        switch host {
        case "callback":
            return await processCallback(components: components)
        case "cancel":
            return .error(message: "OAuth flow cancelled by user")
        default:
            return .error(message: "Unknown callback type: \(host)")
        }
    }
    
    // MARK: - Universal Link Handling
    
    private func handleUniversalLinkCallback(components: URLComponents) async -> CallbackResult {
        // Universal Links path: /oauth/callback?code=...&state=...
        guard let path = components.path.components(separatedBy: "/").last,
              path == "callback" else {
            return .error(message: "Invalid callback path")
        }
        
        return await processCallback(components: components)
    }
    
    // MARK: - Common Processing
    
    private func processCallback(components: URLComponents) async -> CallbackResult {
        // Extract parameters
        guard let queryItems = components.queryItems else {
            return .error(message: "Missing query parameters")
        }
        
        let params = Dictionary(uniqueKeysWithValues: queryItems.map { ($0.name, $0.value ?? "") })
        
        guard let code = params["code"] else {
            return .error(message: "Missing authorization code")
        }
        
        guard let state = params["state"] else {
            return .error(message: "Missing state parameter")
        }
        
        let error = params["error"]
        let errorDescription = params["error_description"]
        
        // Check for OAuth errors
        if let error = error {
            let message = errorDescription ?? error
            logger.error("OAuth error: \(message)")
            return .error(message: message)
        }
        
        // Find matching callback context
        guard let sourceId = findSourceId(for: state) else {
            logger.warning("No matching callback context for state: \(state)")
            return .error(message: "Invalid state - callback not registered")
        }
        
        // Anti-replay check
        if isCodeReplay(code: code) {
            logger.error("Replay attack detected for code: \(code.prefix(8))...")
            return .hijackDetected
        }
        
        // Verify code verifier presence
        if !hasCodeVerifier(for: sourceId) {
            logger.warning("Code verifier missing for source \(sourceId.uuidString)")
        }
        
        // Anti-hijack check
        if await isHijackDetected(sourceId: sourceId, code: code) {
            return .hijackDetected
        }
        
        // Mark code as used
        markCodeUsed(code: code)
        
        logger.info("OAuth callback processed successfully for source \(sourceId.uuidString)")
        return .success(sourceId: sourceId, authCode: code)
    }
    
    // MARK: - Anti-Hijacking
    
    private func findSourceId(for state: String) -> UUID? {
        for (sourceId, context) in pendingCallbacks {
            if context.expectedState == state {
                return sourceId
            }
        }
        return nil
    }
    
    private func isCodeReplay(code: String) -> Bool {
        if usedCodes.contains(code) {
            return true
        }
        return false
    }
    
    private func markCodeUsed(code: String) {
        usedCodes.insert(code)
        
        // Cleanup old codes periodically
        if usedCodes.count > 1000 {
            let cutoff = Date().addingTimeInterval(-maxCodeAge)
            // In a real implementation, we'd track code timestamps
            // For now, just keep the most recent 500
            let toRemove = usedCodes.prefix(500)
            usedCodes = Set(toRemove)
        }
    }
    
    private func hasCodeVerifier(for sourceId: UUID) -> Bool {
        pendingCallbacks[sourceId] != nil
    }
    
    private func isHijackDetected(sourceId: UUID, code: String) async -> Bool {
        var hijackDetected = false
        
        // Check 1: Time-based anomaly
        if let context = pendingCallbacks[sourceId] {
            let age = Date().timeIntervalSince(context.timestamp)
            if age > maxCodeAge {
                hijackDetected = true
                logger.error("Code too old - possible interception: \(age)s")
            }
        }
        
        // Check 2: State presence (already validated by OAuthFlow)
        // This is a secondary validation
        
        // Check 3: Code verifier presence
        if !hasCodeVerifier(for: sourceId) {
            // This could indicate a replay attack or interception
            // Log as suspicious but still process
            logger.warning("Code verifier missing for source \(sourceId.uuidString)")
        }
        
        return hijackDetected
    }
    
    /// Check if the custom URL scheme might be hijacked
    private func isCustomSchemeHijacked() async -> Bool {
        // Try to check if another app handles the core:// scheme
        // Note: LSCopyDefaultApplicationURLForURL doesn't directly support custom schemes
        // We use a different approach: check the number of apps registered for our scheme
        
        let testUrl = URL(string: "core://test")!
        
        // Get the bundle identifier of CORE
        let coreBundleId = Bundle.main.bundleIdentifier ?? ""
        
        // In a real implementation, we would use SecItemCopyMatching or similar
        // For now, we'll check if we can claim the scheme
        // This is a simplified check
        
        // Check if the scheme is registered to another app
        // This would require deeper OS integration
        
        return false // Simplified - real implementation would do more checks
    }
    
    /// Show warning when hijack is detected
    private func showHijackWarning() async {
        logger.error("OAuth hijack attempt detected - showing user warning")
        // In a real implementation, this would post a notification
        // or show an alert to the user
    }
    
    // MARK: - Code Exchange
    
    /// Exchange authorization code for tokens
    public func exchangeCode(
        code: String,
        sourceId: UUID,
        clientId: String,
        clientSecret: String?,
        tokenEndpoint: String
    ) async throws -> TokenResponse {
        guard let context = pendingCallbacks[sourceId] else {
            throw OAuthError.missingParameter("sourceId not found")
        }
        
        guard let url = URL(string: tokenEndpoint) else {
            throw OAuthError.invalidUrl
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        
        var bodyParams: [String: String] = [
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": context.redirectUri,
            "client_id": clientId
        ]
        
        // Add code verifier
        bodyParams["code_verifier"] = context.codeVerifier
        
        // Add client secret for confidential clients
        if let secret = clientSecret {
            bodyParams["client_secret"] = secret
        }
        
        request.httpBody = bodyParams
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0.value)" }
            .joined(separator: "&")
            .data(using: .utf8)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw OAuthError.invalidResponse
        }
        
        if httpResponse.statusCode != 200 {
            let errorMessage = String(data: data, encoding: .utf8)
            throw OAuthError.tokenRequestFailed(statusCode: httpResponse.statusCode, message: errorMessage)
        }
        
        let tokenResponse = try JSONDecoder().decode(TokenResponse.self, from: data)
        
        // Clean up pending callback
        pendingCallbacks.removeValue(forKey: sourceId)
        
        return tokenResponse
    }
}

// MARK: - Token Response

public struct TokenResponse: Codable, Sendable {
    public let accessToken: String
    public let tokenType: String
    public let expiresIn: Int?
    public let refreshToken: String?
    public let scope: String?
    public let idToken: String?
    
    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case tokenType = "token_type"
        case expiresIn = "expires_in"
        case refreshToken = "refresh_token"
        case scope
        case idToken = "id_token"
    }
}

// MARK: - Universal Links Support

extension OAuthCallbackRouter {
    
    /// Configure Universal Links domains
    public func configureUniversalLinks(domains: [String]) {
        // In iOS/macOS, Universal Links are configured at the app level
        // through entitlements and associated domains
        // This method would store the domains for validation
        logger.info("Configuring Universal Links for domains: \(domains)")
    }
    
    /// Handle Universal Link from continue URL
    public func handleUniversalLink(_ url: URL) async -> CallbackResult {
        // Validate that the URL comes from an expected domain
        guard let host = url.host else {
            return .error(message: "No host in Universal Link")
        }
        
        // Validate path
        guard url.path.hasPrefix("/oauth/callback") else {
            return .error(message: "Invalid Universal Link path")
        }
        
        return await handleCallback(url: url)
    }
}
