import Foundation
import AppKit
import Combine
import os.log

// MARK: - Coordinator Registry

/// Registry of OAuth coordinators per source
public actor CoordinatorRegistry {
    
    public static let shared = CoordinatorRegistry()
    
    private var coordinators: [UUID: OAuthCoordinator] = [:]
    
    private init() {}
    
    /// Get or create coordinator for a source
    public func coordinator(for sourceId: UUID, config: OAuthProviderConfig, credential: Credential) -> OAuthCoordinator {
        if let existing = coordinators[sourceId] {
            return existing
        }
        
        let coordinator = OAuthCoordinator(sourceId: sourceId, config: config, credential: credential)
        coordinators[sourceId] = coordinator
        return coordinator
    }
    
    /// Remove coordinator for a source
    public func remove(sourceId: UUID) {
        coordinators.removeValue(forKey: sourceId)
    }
    
    /// Get all active coordinators
    public func allCoordinators() -> [OAuthCoordinator] {
        Array(coordinators.values)
    }
    
    /// Get coordinators dictionary for async access
    public func coordinatorsSnapshot() -> [UUID: OAuthCoordinator] {
        coordinators
    }
}

// MARK: - Access Token Stream

/// Stream of access tokens
public struct AccessTokenStream: AsyncSequence {
    public typealias Element = String
    
    private let sourceId: UUID
    private let registry: CoordinatorRegistry
    
    public init(sourceId: UUID, registry: CoordinatorRegistry) {
        self.sourceId = sourceId
        self.registry = registry
    }
    
    public struct AsyncIterator: AsyncIteratorProtocol {
        private var sourceId: UUID
        private var registry: CoordinatorRegistry
        private var lastToken: String?
        private var coordinator: OAuthCoordinator?
        
        init(sourceId: UUID, registry: CoordinatorRegistry) {
            self.sourceId = sourceId
            self.registry = registry
        }
        
        public mutating func next() async -> String? {
            // Get a fresh token each time
            guard let coordinator = await registry.coordinatorsSnapshot()[sourceId] else {
                return nil
            }
            
            do {
                let token = try await coordinator.accessToken()
                if token != lastToken {
                    lastToken = token
                    return token
                }
                // Wait a bit before checking again
                try await Task.sleep(nanoseconds: 1_000_000_000)
                return token
            } catch {
                return nil
            }
        }
    }
    
    public func makeAsyncIterator() -> AsyncIterator {
        AsyncIterator(sourceId: sourceId, registry: registry)
    }
}

// MARK: - OAuth Coordinator

/// Actor for coordinating OAuth token management with mutex, rotation, and wake handling
public actor OAuthCoordinator {
    
    public let sourceId: UUID
    
    private let config: OAuthProviderConfig
    private var credential: Credential
    
    private var currentTokens: OAuthTokens?
    private var refreshTask: Task<OAuthTokens, Error>?
    private var tokenContinuation: AsyncStream<String>.Continuation?
    
    private let keychainService = KeychainService()
    private let logger = Logger(subsystem: "com.core.app", category: "oauth")
    
    // Configuration
    private let proactiveRefreshThreshold: TimeInterval = 30 // seconds before expiry
    private let wakeRefreshThreshold: TimeInterval = 300 // 5 minutes
    
    public init(sourceId: UUID, config: OAuthProviderConfig, credential: Credential) {
        self.sourceId = sourceId
        self.config = config
        self.credential = credential
    }
    
    // MARK: - Public API
    
    /// Get a valid access token, refreshing if necessary
    public func accessToken() async throws -> String {
        // Check if we need to refresh
        if let tokens = currentTokens, !tokens.isExpired {
            // Proactive refresh if within threshold
            let timeUntilExpiry = tokens.expiresIn.map { TimeInterval($0) - Date().timeIntervalSince(tokens.issuedAt) } ?? .infinity
            
            if timeUntilExpiry <= proactiveRefreshThreshold {
                // Trigger background refresh
                if refreshTask == nil {
                    refreshTask = Task {
                        try await refreshTokens()
                    }
                }
                
                // Return current token while refreshing
                return tokens.accessToken
            }
            
            return tokens.accessToken
        }
        
        // Need to refresh or fetch
        if let task = refreshTask {
            return try await task.value.accessToken
        }
        
        // Load from keychain first
        if let tokens = try await loadTokens() {
            currentTokens = tokens
            if !tokens.isExpired {
                return tokens.accessToken
            }
        }
        
        // Perform refresh
        return try await performRefresh().accessToken
    }
    
    /// Force a token refresh
    public func forceRefresh() async throws {
        // Cancel any existing refresh
        refreshTask?.cancel()
        refreshTask = nil
        
        _ = try await performRefresh()
    }
    
    /// Create a stream of access tokens
    public func tokenStream() -> AsyncStream<String> {
        AsyncStream { continuation in
            self.tokenContinuation = continuation
            
            // Cleanup
            continuation.onTermination = { @Sendable _ in
                Task {
                    await self.removeStreamContinuation()
                }
            }
        }
    }
    
    /// Handle a 401/403 response
    public func handleUnauthorizedResponse(response: HTTPURLResponse, body: Data?) async throws -> ShouldRetry {
        // Check if it's an auth error
        let shouldRetry = isAuthError(response: response, body: body)
        
        if shouldRetry && refreshTask == nil {
            // Trigger reactive refresh
            refreshTask = Task {
                try await performRefresh()
            }
            
            return .retry
        }
        
        return .authRequired
    }
    
    /// Clean up resources
    public func cleanup() async {
        refreshTask?.cancel()
        tokenContinuation?.finish()
        await CoordinatorRegistry.shared.remove(sourceId: sourceId)
    }
    
    // MARK: - Private Methods
    
    private func performRefresh() async throws -> OAuthTokens {
        // Check for existing refresh task
        if let existing = refreshTask {
            return try await existing.value
        }
        
        let task = Task<OAuthTokens, Error> {
            do {
                let tokens: OAuthTokens
                
                // Try to refresh with refresh token
                if let existingTokens = currentTokens, existingTokens.refreshToken != nil {
                    tokens = try await OAuthFlow.shared.refreshTokens(for: sourceId, config: config)
                } else {
                    // Need to re-authorize
                    tokens = try await OAuthFlow.shared.authorize(config: config, sourceId: sourceId)
                }
                
                // Rotation atomicity - save NEW token first
                try await saveTokens(tokens)
                
                // Only after successful save, update current
                currentTokens = tokens
                refreshTask = nil
                
                // Broadcast new token
                tokenContinuation?.yield(tokens.accessToken)
                
                logger.info("Token refreshed for source \(self.sourceId.uuidString)")
                
                return tokens
            } catch {
                refreshTask = nil
                
                // Handle invalid_grant (refresh token expired)
                if let oauthError = error as? OAuthError,
                   case .tokenRequestFailed(let code, let message) = oauthError,
                   code == 400, message?.contains("invalid_grant") == true {
                    await markCredentialExpired()
                }
                
                throw error
            }
        }
        
        refreshTask = task
        return try await task.value
    }
    
    private func refreshTokens() async throws -> OAuthTokens {
        return try await performRefresh()
    }
    
    // MARK: - Token Storage
    
    private func saveTokens(_ tokens: OAuthTokens) async throws {
        let key = "oauth_tokens_\(sourceId.uuidString)"
        let data = try JSONEncoder().encode(tokens)
        guard let json = String(data: data, encoding: .utf8) else {
            throw OAuthError.keychainError("Failed to encode tokens")
        }
        
        // Use atomic save - write new token, don't delete old until confirmed
        _ = try await keychainService.saveString(json, account: key)
    }
    
    private func loadTokens() async throws -> OAuthTokens? {
        let key = "oauth_tokens_\(sourceId.uuidString)"
        let ref = KeychainItemRef(uuid: UUID(), account: key, service: KeychainService.defaultService)
        
        do {
            let json = try await keychainService.loadString(ref: ref)
            if let data = json.data(using: .utf8) {
                return try JSONDecoder().decode(OAuthTokens.self, from: data)
            }
        } catch {
            // No tokens stored
        }
        return nil
    }
    
    private func markCredentialExpired() async {
        credential.authStatus = .expired
        
        // Post notification for UI
        await MainActor.run {
            NotificationCenter.default.post(
                name: .oauthCredentialExpired,
                object: nil,
                userInfo: ["sourceId": sourceId]
            )
        }
    }
    
    // MARK: - Error Detection
    
    private func isAuthError(response: HTTPURLResponse, body: Data?) -> Bool {
        guard response.statusCode == 401 || response.statusCode == 403 else {
            return false
        }
        
        // Check body for specific error codes
        if let body = body, let text = String(data: body, encoding: .utf8) {
            let lowercased = text.lowercased()
            let errorPatterns = ["invalid_token", "token_expired", "expired_token", "unauthorized"]
            return errorPatterns.contains { lowercased.contains($0) }
        }
        
        return response.statusCode == 401
    }
    
    // MARK: - Stream Management
    
    private func removeStreamContinuation() {
        tokenContinuation = nil
    }
}

// MARK: - Retry Decision

public enum ShouldRetry {
    case retry
    case authRequired
}

// MARK: - Notifications

extension Notification.Name {
    public static let oauthCredentialExpired = Notification.Name("oauth.credential.expired")
}

// MARK: - Wake Handler

/// Handler for wake from sleep events
@MainActor
public final class WakeHandler: ObservableObject {
    
    public static let shared = WakeHandler()
    
    private var cancellables = Set<AnyCancellable>()
    private var isMonitoring = false
    
    private init() {}
    
    /// Start monitoring for wake events
    public func startMonitoring() {
        guard !isMonitoring else { return }
        isMonitoring = true
        
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
        
        logger.info("Wake handler started")
    }
    
    /// Stop monitoring
    public func stopMonitoring() {
        NSWorkspace.shared.notificationCenter.removeObserver(
            self,
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
        isMonitoring = false
    }
    
    @objc private func handleWake() {
        Task {
            await checkAllCredentials()
        }
    }
    
    /// Check all OAuth credentials and refresh if needed
    public func checkAllCredentials() async {
        let registry = CoordinatorRegistry.shared
        let coordinators = await registry.allCoordinators()
        
        for coordinator in coordinators {
            await checkAndRefresh(coordinator: coordinator)
        }
    }
    
    private func checkAndRefresh(coordinator: OAuthCoordinator) async {
        do {
            // This will trigger proactive refresh if needed
            _ = try await coordinator.accessToken()
        } catch {
            let logger = Logger(subsystem: "com.core.app", category: "oauth")
            logger.error("Failed to refresh token after wake: \(error.localizedDescription)")
        }
    }
    
    private var logger: Logger {
        Logger(subsystem: "com.core.app", category: "wake")
    }
}

// MARK: - Auth Status Extension

// Note: authStatus is already defined in Models.swift/Credential class
// This extension is removed to avoid duplicate declaration