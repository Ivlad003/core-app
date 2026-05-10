import Foundation

// MARK: - Anthropic Client

/// Anthropic API client implementation
public final class AnthropicClient: AIProviderClient {
    
    public let kind: AIProviderKind = .anthropic
    
    private let apiKey: String
    private let baseURL: String
    private let model: String
    
    public init(apiKey: String, baseURL: String? = nil, model: String = "claude-3-5-sonnet-20241022") {
        self.apiKey = apiKey
        self.baseURL = baseURL ?? "https://api.anthropic.com/v1"
        self.model = model
    }
    
    public func listModels() async throws -> [AIModel] {
        // Anthropic doesn't have a list models endpoint, return known models
        return [
            AIModel(id: "claude-3-5-sonnet-20241022", name: "Claude 3.5 Sonnet", provider: "anthropic", contextWindow: 200000),
            AIModel(id: "claude-3-opus-20240229", name: "Claude 3 Opus", provider: "anthropic", contextWindow: 200000),
            AIModel(id: "claude-3-haiku-20240307", name: "Claude 3 Haiku", provider: "anthropic", contextWindow: 200000)
        ]
    }
    
    public func extract(messages: [ChatMessage], schema: JSONSchema) async throws -> AIResponse {
        return try await chat(messages: messages, maxTokens: 4096)
    }
    
    public func costEstimate(promptTokens: Int, completionTokens: Int) -> Double {
        // Claude 3.5 Sonnet pricing (per 1M tokens)
        let inputCostPerM = 3.0
        let outputCostPerM = 15.0
        
        let inputCost = Double(promptTokens) / 1_000_000 * inputCostPerM
        let outputCost = Double(completionTokens) / 1_000_000 * outputCostPerM
        
        return inputCost + outputCost
    }
    
    public func testConnection() async throws -> ConnectionResult {
        let startTime = Date()
        
        do {
            // Make a simple request to test connection
            let response = try await chat(messages: [ChatMessage.user("Hi")], maxTokens: 10)
            let latencyMs = Int(Date().timeIntervalSince(startTime) * 1000)
            
            return ConnectionResult(success: true, latencyMs: latencyMs, models: ["claude-3-5-sonnet-20241022"])
        } catch {
            return ConnectionResult(success: false, error: error.localizedDescription)
        }
    }
    
    public func chat(messages: [ChatMessage], maxTokens: Int? = nil) async throws -> AIResponse {
        guard let url = URL(string: "\(baseURL)/messages") else {
            throw AIProviderError.configurationMissing
        }
        
        struct Message: Encodable {
            let role: String
            let content: String
        }
        
        struct ChatRequest: Encodable {
            let model: String
            let messages: [Message]
            let max_tokens: Int
        }
        
        let requestBody = ChatRequest(
            model: model,
            messages: messages.map { Message(role: $0.role, content: $0.content) },
            max_tokens: maxTokens ?? 4096
        )
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "x-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONEncoder().encode(requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AIProviderError.invalidResponse
        }
        
        if httpResponse.statusCode == 401 {
            throw AIProviderError.invalidAPIKey
        }
        
        if httpResponse.statusCode == 429 {
            throw AIProviderError.rateLimitExceeded(retryAfter: nil)
        }
        
        guard httpResponse.statusCode == 200 else {
            throw AIProviderError.providerError(message: "HTTP \(httpResponse.statusCode)")
        }
        
        struct ChatResponse: Codable {
            struct Content: Codable {
                let text: String
            }
            let content: [Content]
        }
        
        let chatResponse = try JSONDecoder().decode(ChatResponse.self, from: data)
        
        guard let firstContent = chatResponse.content.first else {
            throw AIProviderError.invalidResponse
        }
        
        return AIResponse(content: firstContent.text, rawResponse: data)
    }
}

// MARK: - Ollama Client

/// Ollama API client (local models)
public final class OllamaClient: AIProviderClient {
    
    public let kind: AIProviderKind = .ollama
    
    private let baseURL: String
    private let model: String
    
    public init(baseURL: String = "http://localhost:11434", model: String = "llama3") {
        self.baseURL = baseURL
        self.model = model
    }
    
    public func listModels() async throws -> [AIModel] {
        guard let url = URL(string: "\(baseURL)/api/tags") else {
            throw AIProviderError.configurationMissing
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw AIProviderError.networkError(underlying: URLError(.badServerResponse))
        }
        
        struct ModelsResponse: Codable {
            struct Model: Codable {
                let name: String
            }
            let models: [Model]
        }
        
        let decoded = try JSONDecoder().decode(ModelsResponse.self, from: data)
        return decoded.models.map { AIModel(id: $0.name, name: $0.name, provider: "ollama") }
    }
    
    public func extract(messages: [ChatMessage], schema: JSONSchema) async throws -> AIResponse {
        return try await chat(messages: messages, maxTokens: 4096)
    }
    
    public func costEstimate(promptTokens: Int, completionTokens: Int) -> Double {
        // Ollama is free (local), but compute cost is still relevant
        return 0.0
    }
    
    public func testConnection() async throws -> ConnectionResult {
        let startTime = Date()
        
        do {
            let models = try await listModels()
            let latencyMs = Int(Date().timeIntervalSince(startTime) * 1000)
            let modelNames = models.map { $0.name }
            
            return ConnectionResult(success: true, latencyMs: latencyMs, models: modelNames)
        } catch {
            return ConnectionResult(success: false, error: "Ollama not running at \(baseURL)")
        }
    }
    
    public func chat(messages: [ChatMessage], maxTokens: Int? = nil) async throws -> AIResponse {
        guard let url = URL(string: "\(baseURL)/api/chat") else {
            throw AIProviderError.configurationMissing
        }
        
        struct Message: Encodable {
            let role: String
            let content: String
        }
        
        struct ChatRequest: Encodable {
            let model: String
            let messages: [Message]
            let stream: Bool
        }
        
        let requestBody = ChatRequest(
            model: model,
            messages: messages.map { Message(role: $0.role, content: $0.content) },
            stream: false
        )
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw AIProviderError.networkError(underlying: URLError(.badServerResponse))
        }
        
        struct ChatResponse: Codable {
            struct Message: Codable {
                let content: String
            }
            let message: Message
        }
        
        let chatResponse = try JSONDecoder().decode(ChatResponse.self, from: data)
        return AIResponse(content: chatResponse.message.content, rawResponse: data)
    }
}

// MARK: - Custom Client

/// Generic OpenAI-compatible API client
public final class CustomClient: AIProviderClient {
    
    public let kind: AIProviderKind = .custom
    
    private let apiKey: String
    private let baseURL: String
    private let model: String
    
    public init(apiKey: String, baseURL: String, model: String = "gpt-4") {
        self.apiKey = apiKey
        self.baseURL = baseURL
        self.model = model
    }
    
    public func listModels() async throws -> [AIModel] {
        // Try to fetch from /models endpoint
        guard let url = URL(string: "\(baseURL)/models") else {
            throw AIProviderError.configurationMissing
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                throw AIProviderError.invalidResponse
            }
            
            struct ModelsResponse: Codable {
                struct Model: Codable {
                    let id: String
                }
                let data: [Model]
            }
            
            let decoded = try JSONDecoder().decode(ModelsResponse.self, from: data)
            return decoded.data.map { AIModel(id: $0.id, name: $0.id, provider: "custom") }
        } catch {
            // Fallback to just returning the configured model
            return [AIModel(id: model, name: model, provider: "custom")]
        }
    }
    
    public func extract(messages: [ChatMessage], schema: JSONSchema) async throws -> AIResponse {
        return try await chat(messages: messages, maxTokens: 4096)
    }
    
    public func costEstimate(promptTokens: Int, completionTokens: Int) -> Double {
        // Unknown for custom providers
        return 0.0
    }
    
    public func testConnection() async throws -> ConnectionResult {
        let startTime = Date()
        
        do {
            let models = try await listModels()
            let latencyMs = Int(Date().timeIntervalSince(startTime) * 1000)
            
            return ConnectionResult(success: true, latencyMs: latencyMs, models: models.map { $0.name })
        } catch {
            return ConnectionResult(success: false, error: error.localizedDescription)
        }
    }
    
    public func chat(messages: [ChatMessage], maxTokens: Int? = nil) async throws -> AIResponse {
        guard let url = URL(string: "\(baseURL)/chat/completions") else {
            throw AIProviderError.configurationMissing
        }
        
        struct ChatRequest: Encodable {
            let model: String
            let messages: [[String: String]]
            let max_tokens: Int?
        }
        
        let requestBody = ChatRequest(
            model: model,
            messages: messages.map { ["role": $0.role, "content": $0.content] },
            max_tokens: maxTokens
        )
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw AIProviderError.invalidResponse
        }
        
        struct ChatResponse: Codable {
            struct Choice: Codable {
                struct Message: Codable {
                    let content: String
                }
                let message: Message
            }
            let choices: [Choice]
        }
        
        let chatResponse = try JSONDecoder().decode(ChatResponse.self, from: data)
        
        guard let firstChoice = chatResponse.choices.first else {
            throw AIProviderError.invalidResponse
        }
        
        return AIResponse(content: firstChoice.message.content, rawResponse: data)
    }
}