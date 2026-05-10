import Foundation
import SwiftData

// MARK: - AI Provider Manager

/// Manager for AI providers with per-feature routing
public final class AIProviderManager: @unchecked Sendable {
    
    public static let shared = AIProviderManager()
    
    private var clients: [UUID: any AIProviderClient] = [:]
    private let keychainService = KeychainService()
    
    private init() {}
    
    /// Get or create a client for a provider
    public func client(for provider: AIProvider) async -> (any AIProviderClient)? {
        // Check cache first
        if let cached = clients[provider.id] {
            return cached
        }
        
        // Load API key from Keychain
        guard let keychainRef = provider.keychainKeyRef else {
            return nil
        }
        
        do {
            let ref = KeychainItemRef(uuid: keychainRef, account: "provider-\(provider.id.uuidString)", service: KeychainService.defaultService)
            let apiKey = try await keychainService.loadString(ref: ref)
            let client = createClient(
                kind: AIProviderKind(rawValue: provider.kind) ?? .custom,
                apiKey: apiKey,
                baseURL: provider.baseUrl,
                model: provider.selectedModel ?? "gpt-4"
            )
            
            if let client = client {
                clients[provider.id] = client
            }
            
            return client
        } catch {
            return nil
        }
    }
    
    /// Get client for a specific feature
    public func client(for feature: AIFeature, settings: AISettings) async -> (any AIProviderClient)? {
        let providerId: UUID?
        
        switch feature {
        case .parsing:
            providerId = settings.parsingProviderId
        case .testGeneration:
            providerId = settings.testGenProviderId
        }
        
        // Find the provider
        guard let id = providerId else { return nil }
        
        // This would need access to the providers array from settings
        // For now, return the first available
        return nil
    }
    
    /// Clear cached clients
    public func clearCache() {
        clients.removeAll()
    }
    
    private func createClient(kind: AIProviderKind, apiKey: String, baseURL: String?, model: String) -> (any AIProviderClient)? {
        switch kind {
        case .openAI:
            return OpenAIClient(apiKey: apiKey, baseURL: baseURL, model: model)
        case .anthropic:
            return AnthropicClient(apiKey: apiKey, baseURL: baseURL, model: model)
        case .ollama:
            return OllamaClient(baseURL: baseURL ?? "http://localhost:11434", model: model)
        case .custom:
            guard let url = baseURL else { return nil }
            return CustomClient(apiKey: apiKey, baseURL: url, model: model)
        }
    }
}

// MARK: - Pricing

/// Built-in pricing data for AI providers
public enum AIProviderPricing {
    
    /// OpenAI pricing (per 1M tokens)
    public enum OpenAI {
        public static let gpt4oInput = 5.0
        public static let gpt4oOutput = 15.0
        public static let gpt4oMiniInput = 0.15
        public static let gpt4oMiniOutput = 0.60
    }
    
    /// Anthropic pricing (per 1M tokens)
    public enum Anthropic {
        public static let claude35SonnetInput = 3.0
        public static let claude35SonnetOutput = 15.0
        public static let claude3OpusInput = 15.0
        public static let claude3OpusOutput = 75.0
    }
    
    /// Ollama is free (local)
    public enum Ollama {
        public static let costPerMillionTokens = 0.0
    }
    
    /// Estimate cost for a provider
    public static func estimate(kind: AIProviderKind, model: String?, promptTokens: Int, completionTokens: Int) -> Double {
        switch kind {
        case .openAI:
            let inputCost = Double(promptTokens) / 1_000_000 * OpenAI.gpt4oInput
            let outputCost = Double(completionTokens) / 1_000_000 * OpenAI.gpt4oOutput
            return inputCost + outputCost
            
        case .anthropic:
            let inputCost = Double(promptTokens) / 1_000_000 * Anthropic.claude35SonnetInput
            let outputCost = Double(completionTokens) / 1_000_000 * Anthropic.claude35SonnetOutput
            return inputCost + outputCost
            
        case .ollama, .custom:
            return 0.0
        }
    }
}