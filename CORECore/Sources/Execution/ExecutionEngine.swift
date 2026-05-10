import Foundation
import os.log

// MARK: - Execution Request

/// Request for executing an API call
public struct ExecutionRequest {
    public let id: UUID
    public let action: Action
    public let card: Card?
    public let values: [String: Any]
    public let credential: Credential?
    public let timeout: TimeInterval
    
    public init(
        id: UUID = UUID(),
        action: Action,
        card: Card? = nil,
        values: [String: Any] = [:],
        credential: Credential? = nil,
        timeout: TimeInterval = 30
    ) {
        self.id = id
        self.action = action
        self.card = card
        self.values = values
        self.credential = credential
        self.timeout = timeout
    }
}

// MARK: - Execution Response

/// Response from an API call execution
public struct ExecutionResponse: Sendable {
    public let requestId: UUID
    public let statusCode: Int
    public let headers: [String: String]
    public let body: Data
    public let latencyMs: Int
    public let timestamp: Date
    
    public init(
        requestId: UUID,
        statusCode: Int,
        headers: [String: String] = [:],
        body: Data,
        latencyMs: Int,
        timestamp: Date = Date()
    ) {
        self.requestId = requestId
        self.statusCode = statusCode
        self.headers = headers
        self.body = body
        self.latencyMs = latencyMs
        self.timestamp = timestamp
    }
    
    public var isSuccess: Bool {
        (200...299).contains(statusCode)
    }
    
    public var bodyString: String? {
        String(data: body, encoding: .utf8)
    }
    
    public var bodyJSON: Any? {
        guard let json = try? JSONSerialization.jsonObject(with: body) else { return nil }
        return json
    }
}

// MARK: - Execution Error

/// Errors that can occur during execution
public enum ExecutionError: LocalizedError {
    case invalidURL
    case invalidSchema
    case credentialMissing
    case authenticationFailed(String)
    case networkError(String)
    case timeout
    case invalidResponse
    case serverError(statusCode: Int, message: String?)
    case rateLimited(retryAfter: TimeInterval?)
    case quotaExceeded
    case cancelled
    
    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .invalidSchema:
            return "Invalid request schema"
        case .credentialMissing:
            return "No credential available for this source"
        case .authenticationFailed(let reason):
            return "Authentication failed: \(reason)"
        case .networkError(let message):
            return "Network error: \(message)"
        case .timeout:
            return "Request timed out"
        case .invalidResponse:
            return "Invalid response from server"
        case .serverError(let code, let message):
            return "Server error \(code): \(message ?? "Unknown")"
        case .rateLimited(let retryAfter):
            if let seconds = retryAfter {
                return "Rate limited. Retry after \(Int(seconds)) seconds"
            }
            return "Rate limited"
        case .quotaExceeded:
            return "API quota exceeded"
        case .cancelled:
            return "Request cancelled"
        }
    }
}

// MARK: - Execution Event

/// Events during execution for streaming/progress
public enum ExecutionEvent: Sendable {
    case started
    case progress(percent: Double, message: String)
    case headersReceived([String: String])
    case bodyChunk(Data)
    case completed(ExecutionResponse)
    case failed(ExecutionError)
    case cancelled
}

// MARK: - Execution Engine

/// Actor for executing API calls with proper auth and error handling
public actor ExecutionEngine {
    
    public static let shared = ExecutionEngine()
    
    private let credentialAttacher = CredentialAttacher.shared
    private let logger = Logger(subsystem: "com.core.app", category: "execution")
    
    private var activeRequests: [UUID: Task<ExecutionResponse, Error>] = [:]
    private var urlSessions: [UUID: URLSession] = [:]
    
    public init() {}
    
    // MARK: - Execute
    
    /// Execute an API call
    public func execute(_ request: ExecutionRequest) async throws -> ExecutionResponse {
        let action = request.action
        let source = action.source
        
        guard let sourceUrl = source?.baseUrl else {
            throw ExecutionError.invalidURL
        }
        
        // Build URL
        let url = try buildURL(baseUrl: sourceUrl, path: action.path, values: request.values)
        
        // Build request
        var urlRequest = try buildRequest(
            url: url,
            method: action.method,
            action: action,
            values: request.values
        )
        
        // Attach credentials
        if let credential = request.credential {
            try await credentialAttacher.attach(credential: credential, to: &urlRequest)
        }
        
        // Create URLSession for this source
        let session = getOrCreateSession(for: source?.id ?? UUID(), timeout: request.timeout)
        
        // Execute
        let startTime = Date()
        
        do {
            let (data, response) = try await session.data(for: urlRequest)
            let latencyMs = Int(Date().timeIntervalSince(startTime) * 1000)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw ExecutionError.invalidResponse
            }
            
            // Check for auth errors
            if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
                throw ExecutionError.authenticationFailed("Invalid credentials")
            }
            
            // Check for rate limiting
            if httpResponse.statusCode == 429 {
                let retryAfter = httpResponse.value(forHTTPHeaderField: "Retry-After")
                    .flatMap { Double($0) }
                throw ExecutionError.rateLimited(retryAfter: retryAfter)
            }
            
            // Check for server errors
            if httpResponse.statusCode >= 500 {
                let message = String(data: data, encoding: .utf8)
                throw ExecutionError.serverError(statusCode: httpResponse.statusCode, message: message)
            }
            
            // Build headers
            var headers: [String: String] = [:]
            for (key, value) in httpResponse.allHeaderFields {
                if let keyStr = key as? String, let valueStr = value as? String {
                    headers[keyStr] = valueStr
                }
            }
            
            let execResponse = ExecutionResponse(
                requestId: request.id,
                statusCode: httpResponse.statusCode,
                headers: headers,
                body: data,
                latencyMs: latencyMs
            )
            
            logger.info("Execution completed: \(httpResponse.statusCode) in \(latencyMs)ms")
            
            return execResponse
            
        } catch let error as ExecutionError {
            logger.error("Execution failed: \(error.localizedDescription)")
            throw error
        } catch let error as URLError {
            switch error.code {
            case .timedOut:
                throw ExecutionError.timeout
            case .cancelled:
                throw ExecutionError.cancelled
            default:
                throw ExecutionError.networkError(error.localizedDescription)
            }
        } catch {
            throw ExecutionError.networkError(error.localizedDescription)
        }
    }
    
    /// Execute with streaming support
    public func executeStreaming(
        _ request: ExecutionRequest,
        onEvent: @escaping @Sendable (ExecutionEvent) -> Void
    ) async throws {
        onEvent(.started)
        
        let action = request.action
        let source = action.source
        
        guard let sourceUrl = source?.baseUrl else {
            throw ExecutionError.invalidURL
        }
        
        let url = try buildURL(baseUrl: sourceUrl, path: action.path, values: request.values)
        var urlRequest = try buildRequest(url: url, method: action.method, action: action, values: request.values)
        
        if let credential = request.credential {
            try await credentialAttacher.attach(credential: credential, to: &urlRequest)
        }
        
        let session = getOrCreateSession(for: source?.id ?? UUID(), timeout: request.timeout)
        
        onEvent(.progress(percent: 0.1, message: "Connecting..."))
        
        let (data, response) = try await session.data(for: urlRequest)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw ExecutionError.invalidResponse
        }
        
        var headers: [String: String] = [:]
        for (key, value) in httpResponse.allHeaderFields {
            if let keyStr = key as? String, let valueStr = value as? String {
                headers[keyStr] = valueStr
            }
        }
        onEvent(.headersReceived(headers))
        
        // For streaming, we'd use URLSessionStreamTask, but for simplicity
        // we'll just return the complete response
        onEvent(.bodyChunk(data))
        
        if httpResponse.statusCode >= 400 {
            throw ExecutionError.serverError(statusCode: httpResponse.statusCode, message: String(data: data, encoding: .utf8))
        }
        
        onEvent(.completed(ExecutionResponse(
            requestId: request.id,
            statusCode: httpResponse.statusCode,
            headers: headers,
            body: data,
            latencyMs: 0
        )))
    }
    
    /// Cancel an execution
    public func cancel(requestId: UUID) {
        activeRequests[requestId]?.cancel()
        activeRequests.removeValue(forKey: requestId)
    }
    
    /// Cancel all active executions
    public func cancelAll() {
        for (_, task) in activeRequests {
            task.cancel()
        }
        activeRequests.removeAll()
    }
    
    // MARK: - Private Methods
    
    private func buildURL(baseUrl: String, path: String, values: [String: Any]) throws -> URL {
        // Replace path parameters
        var finalPath = path
        for (key, value) in values {
            let placeholder = "{\(key)}"
            if finalPath.contains(placeholder) {
                finalPath = finalPath.replacingOccurrences(of: placeholder, with: "\(value)")
            }
            let altPlaceholder = ":\(key)"
            if finalPath.contains(altPlaceholder) {
                finalPath = finalPath.replacingOccurrences(of: altPlaceholder, with: "\(value)")
            }
        }
        
        // Build URL
        let base = baseUrl.hasSuffix("/") ? String(baseUrl.dropLast()) : baseUrl
        let pathComponent = finalPath.hasPrefix("/") ? finalPath : "/\(finalPath)"
        
        guard let url = URL(string: base + pathComponent) else {
            throw ExecutionError.invalidURL
        }
        
        // Add query parameters from values
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        var queryItems = components?.queryItems ?? []
        
        for (key, value) in values {
            // Skip path parameters (already replaced) and object/array values
            if !path.contains("{\(key)}") && !path.contains(":\(key)") {
                if let stringValue = value as? String {
                    queryItems.append(URLQueryItem(name: key, value: stringValue))
                } else if let numberValue = value as? Int {
                    queryItems.append(URLQueryItem(name: key, value: "\(numberValue)"))
                } else if let boolValue = value as? Bool {
                    queryItems.append(URLQueryItem(name: key, value: boolValue ? "true" : "false"))
                }
            }
        }
        
        components?.queryItems = queryItems.isEmpty ? nil : queryItems
        
        return components?.url ?? url
    }
    
    private func buildRequest(
        url: URL,
        method: String,
        action: Action,
        values: [String: Any]
    ) throws -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        
        // Set content type
        if let schema = action.requestSchema,
           let json = try? JSONSerialization.jsonObject(with: schema) as? [String: Any] {
            if json["type"] as? String == "object" {
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }
        
        // Build body from values
        let body = buildBody(action: action, values: values)
        request.httpBody = body
        
        return request
    }
    
    private func buildBody(action: Action, values: [String: Any]) -> Data? {
        guard let schema = action.requestSchema,
              let json = try? JSONSerialization.jsonObject(with: schema) as? [String: Any] else {
            // Build simple form data
            return buildFormData(values: values)
        }
        
        // Build JSON body from schema and values
        return buildJSONBody(schema: json, values: values)
    }
    
    private func buildFormData(values: [String: Any]) -> Data? {
        var components = URLComponents()
        components.queryItems = values.compactMap { key, value in
            guard let stringValue = value as? String else { return nil }
            return URLQueryItem(name: key, value: stringValue)
        }
        
        return components.query?.data(using: .utf8)
    }
    
    private func buildJSONBody(schema: [String: Any], values: [String: Any]) -> Data? {
        // Extract relevant values based on schema properties
        var body: [String: Any] = [:]
        
        if let properties = schema["properties"] as? [String: Any] {
            for (key, _) in properties {
                if let value = values[key] {
                    body[key] = value
                }
            }
        }
        
        return try? JSONSerialization.data(withJSONObject: body)
    }
    
    private func getOrCreateSession(for sourceId: UUID, timeout: TimeInterval) -> URLSession {
        if let existing = urlSessions[sourceId] {
            return existing
        }
        
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout * 2
        config.httpAdditionalHeaders = [
            "User-Agent": "CORE/1.0 (+https://core.app)",
            "Accept": "application/json, */*"
        ]
        
        let session = URLSession(configuration: config)
        urlSessions[sourceId] = session
        
        return session
    }
}

// MARK: - Response Transformer

/// Transform API responses for display
public struct ResponseTransformer {
    
    /// Format response for display
    public static func format(_ response: ExecutionResponse, format: ResponseFormat) -> String {
        switch format {
        case .json:
            return formatJSON(response.body)
        case .prettyJSON:
            return formatPrettyJSON(response.body)
        case .raw:
            return response.bodyString ?? "<binary data>"
        case .html:
            return formatHTML(response.body)
        }
    }
    
    private static func formatJSON(_ data: Data) -> String {
        guard let json = try? JSONSerialization.jsonObject(with: data),
              let prettyData = try? JSONSerialization.data(withJSONObject: json, options: .prettyPrinted),
              let string = String(data: prettyData, encoding: .utf8) else {
            return String(data: data, encoding: .utf8) ?? "<invalid data>"
        }
        return string
    }
    
    private static func formatPrettyJSON(_ data: Data) -> String {
        formatJSON(data)
    }
    
    private static func formatHTML(_ data: Data) -> String {
        guard let html = String(data: data, encoding: .utf8) else {
            return "<p>Unable to display content</p>"
        }
        return html
    }
}

public enum ResponseFormat: String, CaseIterable {
    case json = "JSON"
    case prettyJSON = "Pretty JSON"
    case raw = "Raw"
    case html = "HTML"
}

// MARK: - History Entry

/// Record of an execution for history
public struct ExecutionHistoryEntry: Codable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let actionId: UUID
    public let method: String
    public let path: String
    public let requestBody: String?
    public let responseStatus: Int
    public let responseBody: String?
    public let latencyMs: Int
    public let error: String?
    
    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        actionId: UUID,
        method: String,
        path: String,
        requestBody: String? = nil,
        responseStatus: Int,
        responseBody: String? = nil,
        latencyMs: Int,
        error: String? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.actionId = actionId
        self.method = method
        self.path = path
        self.requestBody = requestBody
        self.responseStatus = responseStatus
        self.responseBody = responseBody
        self.latencyMs = latencyMs
        self.error = error
    }
}