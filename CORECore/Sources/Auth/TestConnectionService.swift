import Foundation

// MARK: - Test Connection Result

public enum TestResult: Sendable {
    case success(latencyMs: Int)
    case authError(httpStatus: Int)
    case upstreamError(httpStatus: Int, message: String?)
    case networkError(String)
    case timeout
    case invalidResponse
    
    public var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }
    
    public var isAuthError: Bool {
        if case .authError = self { return true }
        return false
    }
}

// MARK: - Test Connection Service

/// Actor for testing API credentials
public actor TestConnectionService {
    
    public static let shared = TestConnectionService()
    
    private let credentialAttacher = CredentialAttacher.shared
    private let timeoutSeconds: TimeInterval = 10
    
    public init() {}
    
    /// Pick an idempotent endpoint for testing
    public func pickIdempotentEndpoint(source: Source) -> Action? {
        // Get all GET actions
        let getActions = source.actions.filter { $0.method.uppercased() == "GET" }
        
        // Strategy 1: First GET without required path parameters
        for action in getActions {
            let hasRequiredPathParams = action.requestSchema.flatMap { schema -> Bool in
                guard let dict = try? JSONSerialization.jsonObject(with: schema) as? [String: Any],
                      let properties = dict["properties"] as? [String: Any] else {
                    return false
                }
                
                for (key, value) in properties {
                    if let propDict = value as? [String: Any],
                       let required = dict["required"] as? [String],
                       required.contains(key) {
                        // Check if it's a path parameter
                        if action.path.contains("{\(key)}") || action.path.contains(":\(key)") {
                            return true
                        }
                    }
                }
                return false
            } ?? false
            
            if !hasRequiredPathParams {
                return action
            }
        }
        
        // Strategy 2: First GET with all parameters optional
        return getActions.first
        
        // Strategy 3: No suitable endpoint found (user must pick manually)
    }
    
    /// Test a credential against a source
    public func test(credential: Credential, source: Source) async throws -> TestResult {
        // Find or pick a test endpoint
        guard let testAction = pickIdempotentEndpoint(source: source) else {
            return .upstreamError(httpStatus: 0, message: "No suitable test endpoint found")
        }
        
        return try await testWithAction(credential: credential, action: testAction, source: source)
    }
    
    /// Test with a specific action
    public func testWithAction(credential: Credential, action: Action, source: Source) async throws -> TestResult {
        guard let baseUrl = URL(string: source.baseUrl) else {
            return .invalidResponse
        }
        
        let path = action.path.hasPrefix("/") ? action.path : "/\(action.path)"
        guard let url = URL(string: path, relativeTo: baseUrl) else {
            return .invalidResponse
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = action.method
        request.timeoutInterval = timeoutSeconds
        
        // Attach credential
        try await credentialAttacher.attach(credential: credential, to: &request)
        
        // Execute request
        let startTime = Date()
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let latencyMs = Int(Date().timeIntervalSince(startTime) * 1000)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                return .invalidResponse
            }
            
            let statusCode = httpResponse.statusCode
            
            // Map response to result
            switch statusCode {
            case 200...299:
                return .success(latencyMs: latencyMs)
                
            case 401, 403:
                // Check for specific auth error patterns
                let bodyText = String(data: data, encoding: .utf8)?.lowercased() ?? ""
                let authPatterns = ["invalid", "unauthorized", "forbidden", "token"]
                if authPatterns.contains(where: { bodyText.contains($0) }) {
                    return .authError(httpStatus: statusCode)
                }
                return .authError(httpStatus: statusCode)
                
            case 500...599:
                let message = String(data: data, encoding: .utf8)
                return .upstreamError(httpStatus: statusCode, message: message)
                
            default:
                // Any other status - could be a valid response for some endpoints
                if let bodyText = String(data: data, encoding: .utf8), !bodyText.isEmpty {
                    return .upstreamError(httpStatus: statusCode, message: "Unexpected status: \(statusCode)")
                }
                return .success(latencyMs: latencyMs)
            }
            
        } catch let error as URLError {
            if error.code == .timedOut {
                return .timeout
            }
            if error.code == .notConnectedToInternet {
                return .networkError("No internet connection")
            }
            if error.code == .cannotFindHost || error.code == .cannotConnectToHost {
                return .networkError("Cannot reach server: \(error.localizedDescription)")
            }
            return .networkError(error.localizedDescription)
            
        } catch {
            return .networkError(error.localizedDescription)
        }
    }
    
    /// Test with OAuth tokens
    public func testWithToken(token: String, source: Source, authScheme: AuthScheme) async throws -> TestResult {
        guard let baseUrl = URL(string: source.baseUrl) else {
            return .invalidResponse
        }
        
        // Pick test endpoint
        guard let testAction = pickIdempotentEndpoint(source: source) else {
            return .upstreamError(httpStatus: 0, message: "No suitable test endpoint found")
        }
        
        let path = testAction.path.hasPrefix("/") ? testAction.path : "/\(testAction.path)"
        guard let url = URL(string: path, relativeTo: baseUrl) else {
            return .invalidResponse
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = testAction.method
        request.timeoutInterval = timeoutSeconds
        
        // Add auth header
        switch authScheme {
        case .bearer:
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        case .apiKeyHeader:
            request.setValue(token, forHTTPHeaderField: "X-API-Key")
        case .basic:
            request.setValue("Basic \(token)", forHTTPHeaderField: "Authorization")
        default:
            break
        }
        
        // Execute
        let startTime = Date()
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let latencyMs = Int(Date().timeIntervalSince(startTime) * 1000)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                return .invalidResponse
            }
            
            switch httpResponse.statusCode {
            case 200...299:
                return .success(latencyMs: latencyMs)
            case 401, 403:
                return .authError(httpStatus: httpResponse.statusCode)
            case 500...599:
                return .upstreamError(httpStatus: httpResponse.statusCode, message: String(data: data, encoding: .utf8))
            default:
                return .success(latencyMs: latencyMs)
            }
        } catch let error as URLError where error.code == .timedOut {
            return .timeout
        } catch {
            return .networkError(error.localizedDescription)
        }
    }
}

// MARK: - Test Result Display

extension TestResult {
    public var displayTitle: String {
        switch self {
        case .success:
            return "Connection Successful"
        case .authError:
            return "Authentication Failed"
        case .upstreamError:
            return "Server Error"
        case .networkError:
            return "Network Error"
        case .timeout:
            return "Request Timeout"
        case .invalidResponse:
            return "Invalid Response"
        }
    }
    
    public var displayMessage: String {
        switch self {
        case .success(let latency):
            return "Response received in \(latency)ms"
        case .authError(let status):
            return "HTTP \(status): Credentials are invalid or expired"
        case .upstreamError(let status, let message):
            if let msg = message {
                return "HTTP \(status): \(msg.prefix(100))"
            }
            return "HTTP \(status): Server-side error"
        case .networkError(let error):
            return error
        case .timeout:
            return "Request timed out after 10 seconds"
        case .invalidResponse:
            return "Server returned an invalid response"
        }
    }
    
    public var isRetryable: Bool {
        switch self {
        case .upstreamError, .timeout, .networkError:
            return true
        default:
            return false
        }
    }
}

// MARK: - Custom Header (re-exported for convenience)

// CustomHeader is defined in CredentialAttacher.swift
// This file re-exports it for ease of use in Auth module

// MARK: - Auth Scheme Enum

/// AuthScheme is defined in CredentialAttacher.swift
/// This file re-exports it for convenience