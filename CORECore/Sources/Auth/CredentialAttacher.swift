import Foundation
import os.log

// MARK: - Auth Scheme Types

/// Authentication scheme types
public enum AuthScheme: String, Codable, CaseIterable, Sendable {
    case none = "none"
    case apiKeyHeader = "api_key_header"
    case apiKeyQuery = "api_key_query"
    case basic = "basic"
    case bearer = "bearer"
    case custom = "custom"
    
    public var displayName: String {
        switch self {
        case .none: return "None"
        case .apiKeyHeader: return "API Key (Header)"
        case .apiKeyQuery: return "API Key (Query)"
        case .basic: return "Basic Auth"
        case .bearer: return "Bearer Token"
        case .custom: return "Custom Headers"
        }
    }
    
    public var description: String {
        switch self {
        case .none: return "No authentication required"
        case .apiKeyHeader: return "API key passed in HTTP header (e.g., X-API-Key)"
        case .apiKeyQuery: return "API key passed as URL query parameter"
        case .basic: return "Username and password (Base64 encoded)"
        case .bearer: return "Bearer token (OAuth2 access token)"
        case .custom: return "Custom headers"
        }
    }
}

// MARK: - Custom Header

/// A custom header for authentication
public struct CustomHeader: Codable, Sendable, Identifiable, Hashable {
    public let id: UUID
    public var name: String
    public var value: String
    
    public init(id: UUID = UUID(), name: String, value: String) {
        self.id = id
        self.name = name
        self.value = value
    }
}

// MARK: - Credential Attacher Error

public enum CredentialAttacherError: LocalizedError {
    case keychainUnavailable
    case credentialNotFound
    case invalidURL
    case encodingFailed
    
    public var errorDescription: String? {
        switch self {
        case .keychainUnavailable:
            return "Keychain is unavailable"
        case .credentialNotFound:
            return "Credential not found"
        case .invalidURL:
            return "Invalid URL"
        case .encodingFailed:
            return "Failed to encode credentials"
        }
    }
}

// MARK: - Credential Attacher

/// Actor for attaching credentials to URL requests
public final class CredentialAttacher: @unchecked Sendable {
    
    public static let shared = CredentialAttacher()
    
    private let keychainService = KeychainService()
    
    public init() {}
    
    /// Attach credential to a URL request
    /// - Parameters:
    ///   - credential: The credential to attach
    ///   - request: The URL request to modify
    public func attach(credential: Credential, to request: inout URLRequest) async throws {
        let scheme = AuthScheme(rawValue: credential.scheme) ?? .none
        switch scheme {
        case .none:
            break
            
        case .apiKeyHeader:
            guard let key = credential.apiKey,
                  let headerName = credential.headerName else {
                throw CredentialAttacherError.credentialNotFound
            }
            request.setValue(key, forHTTPHeaderField: headerName)
            
        case .apiKeyQuery:
            guard let key = credential.apiKey,
                  let paramName = credential.queryParamName,
                  let url = request.url else {
                throw CredentialAttacherError.credentialNotFound
            }
            
            var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            var queryItems = components?.queryItems ?? []
            queryItems.append(URLQueryItem(name: paramName, value: key))
            components?.queryItems = queryItems
            
            if let newUrl = components?.url {
                request.url = newUrl
            } else {
                throw CredentialAttacherError.invalidURL
            }
            
        case .basic:
            guard let username = credential.username,
                  let password = credential.password else {
                throw CredentialAttacherError.credentialNotFound
            }
            
            let credentials = "\(username):\(password)"
            guard let data = credentials.data(using: .utf8) else {
                throw CredentialAttacherError.encodingFailed
            }
            let base64 = data.base64EncodedString()
            request.setValue("Basic \(base64)", forHTTPHeaderField: "Authorization")
            
        case .bearer:
            guard let token = credential.bearerToken else {
                throw CredentialAttacherError.credentialNotFound
            }
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            
        case .custom:
            guard let headers = credential.customHeaders else {
                throw CredentialAttacherError.credentialNotFound
            }
            for header in headers {
                request.setValue(header.value, forHTTPHeaderField: header.name)
            }
        }
        
        // Update last used timestamp
        credential.lastUsedAt = Date()
    }
    
    /// Create a request with credentials already attached
    public func createAuthenticatedRequest(
        credential: Credential,
        method: String,
        url: URL,
        headers: [String: String] = [:],
        body: Data? = nil
    ) async throws -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body
        
        // Add custom headers first
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        
        // Attach credential
        try await attach(credential: credential, to: &request)
        
        return request
    }
}

// MARK: - Credential Repository

/// Actor for CRUD operations on credentials
public final class CredentialRepository: @unchecked Sendable {
    
    public static let shared = CredentialRepository()
    
    private let keychainService = KeychainService()
    
    public init() {}
    
    /// Save a credential
    public func save(_ credential: Credential) async throws {
        // Save to SwiftData
        // The credential model will be persisted via the model context
        
        // Save sensitive data to Keychain
        if let apiKey = credential.apiKey {
            let ref = try await keychainService.saveString(
                apiKey,
                account: "credential-api-key-\(credential.id.uuidString)"
            )
            credential.keychainRef = ref.uuid
        }
        
        if let bearerToken = credential.bearerToken {
            let ref = try await keychainService.saveString(
                bearerToken,
                account: "credential-bearer-\(credential.id.uuidString)"
            )
            credential.keychainRef = ref.uuid
        }
        
        if let username = credential.username,
           let password = credential.password {
            let combined = "\(username):\(password)"
            let ref = try await keychainService.saveString(
                combined,
                account: "credential-basic-\(credential.id.uuidString)"
            )
            credential.keychainRef = ref.uuid
        }
        
        credential.createdAt = Date()
    }
    
    /// Load a credential and decrypt secrets
    public func load(_ credential: Credential) async throws {
        guard let keychainRef = credential.keychainRef else {
            return
        }
        
        let ref = KeychainItemRef(
            uuid: keychainRef,
            account: "credential-\(credential.id.uuidString)",
            service: KeychainService.defaultService
        )
        
        let secret = try await keychainService.loadString(ref: ref)
        
        let scheme = AuthScheme(rawValue: credential.scheme) ?? .none
        switch scheme {
        case .apiKeyHeader, .apiKeyQuery:
            credential.apiKey = secret
        case .bearer:
            credential.bearerToken = secret
        case .basic:
            let parts = secret.split(separator: ":", maxSplits: 1)
            if parts.count == 2 {
                credential.username = String(parts[0])
                credential.password = String(parts[1])
            }
        default:
            break
        }
    }
    
    /// Delete a credential and its keychain items
    public func delete(_ credential: Credential) async throws {
        if let keychainRef = credential.keychainRef {
            let ref = KeychainItemRef(
                uuid: keychainRef,
                account: "credential-\(credential.id.uuidString)",
                service: KeychainService.defaultService
            )
            try await keychainService.delete(ref: ref)
        }
    }
    
    /// Record a failed authentication attempt
    public func recordFailure(_ credential: Credential, reason: String) async {
        credential.lastFailedAt = Date()
        credential.lastFailureReason = reason
        
        // Log for audit (without sensitive data)
        let logger = Logger(subsystem: "com.core.app", category: "auth")
        logger.warning("Auth failed for credential \(credential.id.uuidString): \(reason)")
    }
    
    /// Record successful authentication
    public func recordSuccess(_ credential: Credential) async {
        credential.lastUsedAt = Date()
        credential.lastFailureReason = nil
    }
}

// MARK: - Auth Type Detection

extension Credential {
    /// Attempt to detect auth type from API docs hint
    public static func detectAuthType(from hint: String?) -> AuthScheme {
        guard let hint = hint?.lowercased() else { return .none }
        
        if hint.contains("bearer") || hint.contains("jwt") || hint.contains("oauth") {
            return .bearer
        }
        
        if hint.contains("basic") || hint.contains("username") || hint.contains("password") {
            return .basic
        }
        
        if hint.contains("api-key") || hint.contains("apikey") || hint.contains("x-api-key") {
            return .apiKeyHeader
        }
        
        return .none
    }
}