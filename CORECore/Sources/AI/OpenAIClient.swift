import Foundation

// MARK: - OpenAI Client

/// OpenAI API client implementation
public final class OpenAIClient: AIProviderClient {
    
    public let kind: AIProviderKind = .openAI
    
    private let apiKey: String
    private let baseURL: String
    private let model: String
    
    public init(apiKey: String, baseURL: String? = nil, model: String = "gpt-4o") {
        self.apiKey = apiKey
        self.baseURL = baseURL ?? "https://api.openai.com/v1"
        self.model = model
    }
    
    public func listModels() async throws -> [AIModel] {
        guard let url = URL(string: "\(baseURL)/models") else {
            throw AIProviderError.configurationMissing
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw AIProviderError.invalidResponse
        }
        
        if httpResponse.statusCode == 401 {
            throw AIProviderError.invalidAPIKey
        }
        
        guard httpResponse.statusCode == 200 else {
            throw AIProviderError.providerError(message: "HTTP \(httpResponse.statusCode)")
        }
        
        struct ModelsResponse: Codable {
            struct Model: Codable {
                let id: String
                let name: String?
            }
            let data: [Model]
        }
        
        let decoded = try JSONDecoder().decode(ModelsResponse.self, from: data)
        return decoded.data
            .filter { $0.id.contains("gpt") || $0.id.contains("o1") }
            .map { AIModel(id: $0.id, name: $0.name ?? $0.id, provider: "openai") }
    }
    
    public func extract(messages: [ChatMessage], schema: JSONSchema) async throws -> AIResponse {
        return try await chat(messages: messages, maxTokens: 4096)
    }
    
    public func costEstimate(promptTokens: Int, completionTokens: Int) -> Double {
        // GPT-4o pricing (per 1M tokens)
        let inputCostPerM = 5.0
        let outputCostPerM = 15.0
        
        let inputCost = Double(promptTokens) / 1_000_000 * inputCostPerM
        let outputCost = Double(completionTokens) / 1_000_000 * outputCostPerM
        
        return inputCost + outputCost
    }
    
    public func testConnection() async throws -> ConnectionResult {
        let startTime = Date()
        
        do {
            let models = try await listModels()
            let latencyMs = Int(Date().timeIntervalSince(startTime) * 1000)
            let modelNames = models.map { $0.name }
            
            return ConnectionResult(success: true, latencyMs: latencyMs, models: modelNames)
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
            let response_format: [String: String]?
            let max_tokens: Int?
        }
        
        let requestBody = ChatRequest(
            model: model,
            messages: messages.map { ["role": $0.role, "content": $0.content] },
            response_format: ["type": "json_object"],
            max_tokens: maxTokens
        )
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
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
            if let errorJson = try? JSONDecoder().decode([String: String].self, from: data),
               let errorMessage = errorJson["error"] {
                throw AIProviderError.providerError(message: errorMessage)
            }
            throw AIProviderError.providerError(message: "HTTP \(httpResponse.statusCode)")
        }
        
        struct ChatResponse: Codable {
            struct Choice: Codable {
                struct Message: Codable {
                    let content: String
                }
                let message: Message
            }
            struct Usage: Codable {
                let prompt_tokens: Int
                let completion_tokens: Int
                let total_tokens: Int
            }
            let choices: [Choice]
            let usage: Usage
        }
        
        let chatResponse = try JSONDecoder().decode(ChatResponse.self, from: data)
        
        guard let firstChoice = chatResponse.choices.first else {
            throw AIProviderError.invalidResponse
        }
        
        let usage = TokenUsage(
            promptTokens: chatResponse.usage.prompt_tokens,
            completionTokens: chatResponse.usage.completion_tokens,
            totalTokens: chatResponse.usage.total_tokens
        )
        
        return AIResponse(content: firstChoice.message.content, usage: usage, rawResponse: data)
    }
}