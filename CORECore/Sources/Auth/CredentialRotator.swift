import Foundation
import os.log

// MARK: - Rotation Result

public struct RotationResult: Sendable {
    public let success: Bool
    public let previousKeyId: UUID?
    public let newKeyId: UUID?
    public let error: String?
    
    public init(success: Bool, previousKeyId: UUID? = nil, newKeyId: UUID? = nil, error: String? = nil) {
        self.success = success
        self.previousKeyId = previousKeyId
        self.newKeyId = newKeyId
        self.error = error
    }
}

// MARK: - Revocation Result

public struct RevocationResult: Sendable {
    public let success: Bool
    public let error: String?
    
    public init(success: Bool, error: String? = nil) {
        self.success = success
        self.error = error
    }
}

// MARK: - Credential Rotator

/// Actor for managing credential rotation and revocation
public actor CredentialRotator {
    
    public static let shared = CredentialRotator()
    
    private let keychainService = KeychainService()
    private let credentialAttacher = CredentialAttacher.shared
    private let testService = TestConnectionService.shared
    private let logger = Logger(subsystem: "com.core.app", category: "rotation")
    
    public init() {}
    
    // MARK: - Rotation
    
    /// Rotate API key credentials
    public func rotateAPIKey(
        credential: Credential,
        newKey: String,
        source: Source?
    ) async throws -> RotationResult {
        guard let oldKeychainRef = credential.keychainRef else {
            return RotationResult(success: false, error: "No existing keychain reference")
        }
        
        let account = "credential-\(credential.id.uuidString)"
        
        // Step 1: Save new key to keychain (atomic)
        let newRef = try await keychainService.saveString(newKey, account: account)
        
        // Step 2: Update credential
        credential.apiKey = newKey
        credential.keychainRef = newRef.uuid
        credential.lastRotatedAt = Date()
        
        // Step 3: Test new key if source available
        if let source = source {
            credential.apiKey = nil // Don't expose in memory
            
            let testCredential = Credential(
                name: credential.name,
                scheme: credential.scheme.isEmpty ? "api_key_header" : credential.scheme,
                apiKey: newKey,
                headerName: credential.headerName,
                queryParamName: credential.queryParamName
            )
            
            let result = try await testService.test(credential: testCredential, source: source)
            
            if !result.isSuccess {
                // Rollback: restore old key
                credential.apiKey = nil
                credential.keychainRef = oldKeychainRef
                try await keychainService.delete(ref: KeychainItemRef(uuid: newRef.uuid, account: account, service: KeychainService.defaultService))
                
                return RotationResult(
                    success: false,
                    previousKeyId: oldKeychainRef,
                    error: "New key test failed: \(result.displayMessage)"
                )
            }
        }
        
        // Step 4: Delete old key only after successful test
        // Note: We keep the old key in case of rollback needs, but in production
        // you might want to schedule deletion after a grace period
        logger.info("API key rotated successfully for credential \(credential.id.uuidString)")
        
        return RotationResult(
            success: true,
            previousKeyId: oldKeychainRef,
            newKeyId: newRef.uuid
        )
    }
    
    /// Rotate Bearer token
    public func rotateBearerToken(
        credential: Credential,
        newToken: String,
        source: Source?
    ) async throws -> RotationResult {
        guard let oldKeychainRef = credential.keychainRef else {
            return RotationResult(success: false, error: "No existing keychain reference")
        }
        
        let account = "credential-bearer-\(credential.id.uuidString)"
        
        // Step 1: Save new token (atomic)
        let newRef = try await keychainService.saveString(newToken, account: account)
        
        // Step 2: Update credential
        credential.bearerToken = newToken
        credential.keychainRef = newRef.uuid
        credential.lastRotatedAt = Date()
        
        // Step 3: Test if source available
        if let source = source {
            let testCredential = Credential(
                name: credential.name,
                scheme: "bearer",
                bearerToken: newToken
            )
            
            let result = try await testService.testWithToken(
                token: newToken,
                source: source,
                authScheme: .bearer
            )
            
            if !result.isSuccess {
                // Rollback
                credential.bearerToken = nil
                credential.keychainRef = oldKeychainRef
                try await keychainService.delete(ref: KeychainItemRef(uuid: newRef.uuid, account: account, service: KeychainService.defaultService))
                
                return RotationResult(
                    success: false,
                    previousKeyId: oldKeychainRef,
                    error: "Token test failed: \(result.displayMessage)"
                )
            }
        }
        
        logger.info("Bearer token rotated for credential \(credential.id.uuidString)")
        
        return RotationResult(
            success: true,
            previousKeyId: oldKeychainRef,
            newKeyId: newRef.uuid
        )
    }
    
    // MARK: - OAuth Revocation
    
    /// Revoke OAuth tokens
    public func revokeOAuth(credential: Credential, revocationEndpoint: URL?) async throws -> RevocationResult {
        guard let keychainRef = credential.keychainRef else {
            return RevocationResult(success: false, error: "No keychain reference found")
        }
        
        let account = "oauth_tokens_\(credential.id.uuidString)"
        let ref = KeychainItemRef(uuid: keychainRef, account: account, service: KeychainService.defaultService)
        
        // Try to load tokens to get refresh token for revocation
        var refreshToken: String?
        do {
            let tokensJson = try await keychainService.loadString(ref: ref)
            if let data = tokensJson.data(using: .utf8),
               let tokens = try? JSONDecoder().decode(OAuthTokens.self, from: data) {
                refreshToken = tokens.refreshToken
            }
        } catch {
            // Tokens may not exist
        }
        
        // Revoke at IdP if endpoint provided and we have a token
        if let endpoint = revocationEndpoint, let token = refreshToken {
            do {
                var request = URLRequest(url: endpoint)
                request.httpMethod = "POST"
                request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
                
                let body = "token=\(token)".data(using: .utf8)!
                request.httpBody = body
                
                let (_, response) = try await URLSession.shared.data(for: request)
                
                if let httpResponse = response as? HTTPURLResponse,
                   httpResponse.statusCode != 200 && httpResponse.statusCode != 204 {
                    logger.warning("OAuth revocation returned \(httpResponse.statusCode)")
                    // Continue with local cleanup anyway
                }
            } catch {
                logger.warning("OAuth revocation request failed: \(error.localizedDescription)")
                // Continue with local cleanup anyway
            }
        }
        
        // Delete from keychain
        try await keychainService.delete(ref: ref)
        
        // Update credential status
        credential._authStatus = Credential.AuthStatus.revoked.rawValue
        
        logger.info("OAuth tokens revoked for credential \(credential.id.uuidString)")
        
        return RevocationResult(success: true)
    }
    
    /// Revoke OAuth and re-authenticate
    public func reauthenticateOAuth(
        credential: Credential,
        config: OAuthProviderConfig,
        sourceId: UUID
    ) async throws -> OAuthTokens {
        // Revoke existing tokens
        _ = try await revokeOAuth(credential: credential, revocationEndpoint: nil)
        
        // Start fresh authorization
        let tokens = try await OAuthFlow.shared.authorize(config: config, sourceId: sourceId)
        
        // Update credential
        credential._authStatus = Credential.AuthStatus.active.rawValue
        credential.lastRotatedAt = Date()
        
        // Save new tokens
        let key = "oauth_tokens_\(credential.id.uuidString)"
        let data = try JSONEncoder().encode(tokens)
        if let json = String(data: data, encoding: .utf8) {
            _ = try await keychainService.saveString(json, account: key)
        }
        
        return tokens
    }
    
    // MARK: - Scheduled Rotation
    
    /// Schedule rotation reminder
    public func scheduleRotationReminder(credential: Credential, daysBeforeExpiry: Int) {
        let key = "rotation-reminder-\(credential.id.uuidString)"
        let reminderDate = Calendar.current.date(byAdding: .day, value: -daysBeforeExpiry, to: Date())!
        
        UserDefaults.standard.set(reminderDate, forKey: key)
        UserDefaults.standard.set(credential.name, forKey: "\(key)-name")
    }
    
    /// Check for credentials needing rotation
    public func checkCredentialsNeedingRotation() async -> [Credential] {
        var credentialsNeedingRotation: [Credential] = []
        
        // Check all credentials with rotation reminders
        let defaults = UserDefaults.standard
        let keys = defaults.dictionaryRepresentation().keys
        
        for key in keys where key.hasPrefix("rotation-reminder-") && !key.hasSuffix("-name") {
            let credentialId = String(key.dropFirst("rotation-reminder-".count))
            
            if let reminderDate = defaults.object(forKey: key) as? Date,
               reminderDate <= Date() {
                // This credential needs rotation reminder
                // In a real implementation, we'd load the actual credential
                // and add it to the list
                logger.info("Credential \(credentialId) needs rotation reminder")
            }
        }
        
        return credentialsNeedingRotation
    }
    
    // MARK: - Credential Deletion
    
    /// Securely delete a credential
    public func securelyDelete(_ credential: Credential) async throws {
        // Revoke OAuth if applicable
        if credential.scheme == "oauth2" {
            _ = try await revokeOAuth(credential: credential, revocationEndpoint: nil)
        }
        
        // Delete from keychain
        if let keychainRef = credential.keychainRef {
            let ref = KeychainItemRef(
                uuid: keychainRef,
                account: "credential-\(credential.id.uuidString)",
                service: KeychainService.defaultService
            )
            try await keychainService.delete(ref: ref)
        }
        
        // Delete refresh token specific keychain items
        let refreshAccount = "credential-refresh-\(credential.id.uuidString)"
        let refreshKeyRef = UserDefaults.standard.string(forKey: "refresh-key-\(credential.id.uuidString)")
        if let keyString = refreshKeyRef, let keyUUID = UUID(uuidString: keyString) {
            let ref = KeychainItemRef(uuid: keyUUID, account: refreshAccount, service: KeychainService.defaultService)
            try? await keychainService.delete(ref: ref)
        }
        
        logger.info("Credential \(credential.id.uuidString) securely deleted")
    }
}

// MARK: - Rotation History

public struct RotationHistory: Codable, Sendable {
    public let credentialId: UUID
    public let rotatedAt: Date
    public let rotatedBy: String // "user" or "system"
    public let previousKeyHash: String // SHA-256 of previous key (not the key itself)
    public let newKeyHash: String
    public let success: Bool
    public let errorMessage: String?
    
    public init(
        credentialId: UUID,
        rotatedAt: Date = Date(),
        rotatedBy: String,
        previousKeyHash: String,
        newKeyHash: String,
        success: Bool,
        errorMessage: String? = nil
    ) {
        self.credentialId = credentialId
        self.rotatedAt = rotatedAt
        self.rotatedBy = rotatedBy
        self.previousKeyHash = previousKeyHash
        self.newKeyHash = newKeyHash
        self.success = success
        self.errorMessage = errorMessage
    }
}

// MARK: - Rotation History Storage

extension CredentialRotator {
    /// Record a rotation in history
    public func recordRotation(_ history: RotationHistory) {
        var logs = UserDefaults.standard.array(forKey: "rotation-history") as? [[String: Any]] ?? []
        
        if let encoded = try? JSONEncoder().encode(history),
           let dict = try? JSONSerialization.jsonObject(with: encoded) as? [String: Any] {
            logs.append(dict)
            
            // Keep last 1000 entries
            if logs.count > 1000 {
                logs = Array(logs.suffix(1000))
            }
            UserDefaults.standard.set(logs, forKey: "rotation-history")
        }
    }
    
    /// Get rotation history for a credential
    public func getRotationHistory(for credentialId: UUID) -> [RotationHistory] {
        let logs = UserDefaults.standard.array(forKey: "rotation-history") as? [[String: Any]] ?? []
        
        return logs.compactMap { dict in
            guard let data = try? JSONSerialization.data(withJSONObject: dict),
                  let history = try? JSONDecoder().decode(RotationHistory.self, from: data),
                  history.credentialId == credentialId else {
                return nil
            }
            return history
        }
    }
}