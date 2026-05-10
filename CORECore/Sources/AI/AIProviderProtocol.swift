import Foundation

// MARK: - AI Provider Types

/// Kinds of AI providers supported by CORE
public enum AIProviderKind: String, Codable, CaseIterable, Sendable {
    case openAI = "openai"
    case anthropic = "anthropic"
    case ollama = "ollama"
    case custom = "custom"
    
    public var displayName: String {
        switch self {
        case .openAI: return "OpenAI"
        case .anthropic: return "Anthropic"
        case .ollama: return "Ollama"
        case .custom: return "Custom"
        }
    }
    
    public var defaultBaseURL: String? {
        switch self {
        case .openAI: return "https://api.openai.com/v1"
        case .anthropic: return "https://api.anthropic.com/v1"
        case .ollama: return "http://localhost:11434"
        case .custom: return nil
        }
    }
}

/// Features that can use AI providers
public enum AIFeature: String, CaseIterable, Sendable {
    case parsing = "parsing"
    case testGeneration = "test_generation"
}

/// Connection test result
public struct ConnectionResult: Sendable {
    public let success: Bool
    public let latencyMs: Int
    public let models: [String]
    public let error: String?
    
    public init(success: Bool, latencyMs: Int = 0, models: [String] = [], error: String? = nil) {
        self.success = success
        self.latencyMs = latencyMs
        self.models = models
        self.error = error
    }
}

/// AI Model information
public struct AIModel: Codable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let provider: String
    public let contextWindow: Int?
    
    public init(id: String, name: String, provider: String, contextWindow: Int? = nil) {
        self.id = id
        self.name = name
        self.provider = provider
        self.contextWindow = contextWindow
    }
}

/// Chat message for AI interactions
public struct ChatMessage: Codable, Sendable {
    public let role: String
    public let content: String
    
    public init(role: String, content: String) {
        self.role = role
        self.content = content
    }
    
    public static func system(_ content: String) -> ChatMessage {
        ChatMessage(role: "system", content: content)
    }
    
    public static func user(_ content: String) -> ChatMessage {
        ChatMessage(role: "user", content: content)
    }
    
    public static func assistant(_ content: String) -> ChatMessage {
        ChatMessage(role: "assistant", content: content)
    }
}

/// AI extraction response
public struct AIResponse: Sendable {
    public let content: String
    public let usage: TokenUsage?
    public let rawResponse: Data?
    
    public init(content: String, usage: TokenUsage? = nil, rawResponse: Data? = nil) {
        self.content = content
        self.usage = usage
        self.rawResponse = rawResponse
    }
}

/// Token usage information
public struct TokenUsage: Codable, Sendable {
    public let promptTokens: Int
    public let completionTokens: Int
    public let totalTokens: Int
    
    public init(promptTokens: Int, completionTokens: Int, totalTokens: Int) {
        self.promptTokens = promptTokens
        self.completionTokens = completionTokens
        self.totalTokens = totalTokens
    }
}

/// JSON Schema for structured extraction
public struct JSONSchema: Codable, Sendable {
    public let type: String
    public let properties: [String: JSONSchemaProperty]?
    public let required: [String]?
    public let description: String?
    
    public init(type: String, properties: [String: JSONSchemaProperty]? = nil, required: [String]? = nil, description: String? = nil) {
        self.type = type
        self.properties = properties
        self.required = required
        self.description = description
    }
    
    public static func object(properties: [String: JSONSchemaProperty], required: [String]? = nil, description: String? = nil) -> JSONSchema {
        JSONSchema(type: "object", properties: properties, required: required, description: description)
    }
}

/// JSON Schema property
public struct JSONSchemaProperty: Codable, Sendable {
    public let type: String
    public let description: String?
    public let format: String?
    
    public init(type: String, description: String? = nil, format: String? = nil) {
        self.type = type
        self.description = description
        self.format = format
    }
}

// MARK: - AI Provider Client Protocol

/// Protocol for AI provider clients
public protocol AIProviderClient {
    /// The kind of this provider
    var kind: AIProviderKind { get }
    
    /// List available models
    func listModels() async throws -> [AIModel]
    
    /// Extract structured data from messages
    func extract(messages: [ChatMessage], schema: JSONSchema) async throws -> AIResponse
    
    /// Estimate cost for a given token count
    func costEstimate(promptTokens: Int, completionTokens: Int) -> Double
    
    /// Test connection to the provider
    func testConnection() async throws -> ConnectionResult
    
    /// Make a chat completion request
    func chat(messages: [ChatMessage], maxTokens: Int?) async throws -> AIResponse
}

// MARK: - AI Provider Client Error

/// Errors that can occur during AI provider operations
public enum AIProviderError: LocalizedError {
    case configurationMissing
    case invalidAPIKey
    case networkError(underlying: Error)
    case invalidResponse
    case rateLimitExceeded(retryAfter: TimeInterval?)
    case contextLengthExceeded
    case providerError(message: String)
    case unknown
    
    public var errorDescription: String? {
        switch self {
        case .configurationMissing:
            return "Provider is not properly configured"
        case .invalidAPIKey:
            return "Invalid API key"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .invalidResponse:
            return "Invalid response from provider"
        case .rateLimitExceeded(let retryAfter):
            if let seconds = retryAfter {
                return "Rate limit exceeded. Retry after \(Int(seconds)) seconds."
            }
            return "Rate limit exceeded"
        case .contextLengthExceeded:
            return "Context length exceeded the model's limit"
        case .providerError(let message):
            return message
        case .unknown:
            return "An unknown error occurred"
        }
    }
}