import Foundation
import SwiftData

// MARK: - Extraction Result

/// Result of LLM extraction from chunks
public struct ExtractionResult: Sendable {
    /// Successfully extracted candidates
    public let candidates: [APICandidate]
    
    /// Rejected candidates (low confidence or validation failed)
    public let rejected: [Rejection]
    
    /// Total tokens used
    public let totalTokens: Int
    
    /// Total cost in USD
    public let totalCost: Double
    
    /// Processing time in seconds
    public let processingTime: TimeInterval
    
    public init(
        candidates: [APICandidate],
        rejected: [Rejection] = [],
        totalTokens: Int = 0,
        totalCost: Double = 0,
        processingTime: TimeInterval = 0
    ) {
        self.candidates = candidates
        self.rejected = rejected
        self.totalTokens = totalTokens
        self.totalCost = totalCost
        self.processingTime = processingTime
    }
}

/// Rejected candidate with reason
public struct Rejection: Sendable, Identifiable {
    public let id: UUID
    public let candidate: APICandidate
    public let reason: RejectionReason
    public let originalChunkId: UUID
    
    public init(id: UUID = UUID(), candidate: APICandidate, reason: RejectionReason, originalChunkId: UUID) {
        self.id = id
        self.candidate = candidate
        self.reason = reason
        self.originalChunkId = originalChunkId
    }
}

/// Reason for rejection
public enum RejectionReason: String, Sendable {
    case missingSourceSpan = "missing_source_span"
    case provenanceFailed = "provenance_failed"
    case validationFailed = "validation_failed"
    case duplicate = "duplicate"
    case budgetExceeded = "budget_exceeded"
}

// MARK: - API Candidate

/// Extracted API candidate from LLM
public struct APICandidate: Sendable, Identifiable, Hashable {
    public let id: UUID
    public let method: String
    public let path: String
    public let summary: String
    public let parameters: [APIParameter]
    public let requestBodySchema: Data?
    public let authHint: String?
    public let sourceSpan: String
    public let confidence: Double
    public let chunkId: UUID
    
    public init(
        id: UUID = UUID(),
        method: String,
        path: String,
        summary: String,
        parameters: [APIParameter] = [],
        requestBodySchema: [String: Any]? = nil,
        authHint: String? = nil,
        sourceSpan: String,
        confidence: Double = 1.0,
        chunkId: UUID
    ) {
        self.id = id
        self.method = method
        self.path = path
        self.summary = summary
        self.parameters = parameters
        self.requestBodySchema = requestBodySchema.flatMap { try? JSONSerialization.data(withJSONObject: $0) }
        self.authHint = authHint
        self.sourceSpan = sourceSpan
        self.confidence = confidence
        self.chunkId = chunkId
    }
    
    public static func == (lhs: APICandidate, rhs: APICandidate) -> Bool {
        lhs.method == rhs.method && lhs.path == rhs.path
    }
    
    public func hash(into hasher: inout Hasher) {
        hasher.combine(method)
        hasher.combine(path)
    }
}

/// API parameter
public struct APIParameter: Codable, Sendable, Identifiable, Hashable {
    public let id: UUID
    public let name: String
    public let location: String // query, path, header, cookie
    public let type: String
    public let required: Bool
    public let description: String?
    
    public init(
        id: UUID = UUID(),
        name: String,
        location: String,
        type: String,
        required: Bool,
        description: String? = nil
    ) {
        self.id = id
        self.name = name
        self.location = location
        self.type = type
        self.required = required
        self.description = description
    }
}

// MARK: - LLM Extractor

/// Actor for extracting API candidates from document chunks
public actor LLMExtractor {
    
    public static let shared = LLMExtractor()
    
    private let secretScrubber = SecretScrubber.shared
    private let budgetTracker = BudgetTracker.shared
    private let maxParallelChunks = 3
    private let maxRetries = 3
    private let initialRetryDelay: TimeInterval = 2.0
    
    public init() {}
    
    /// Extract API candidates from chunks
    /// - Parameters:
    ///   - chunks: Text chunks to analyze
    ///   - provider: AI provider client
    /// - Returns: Extraction result with candidates and rejections
    public func extract(
        chunks: [Chunk],
        provider: any AIProviderClient,
        providerId: UUID,
        budget: Double?
    ) async throws -> ExtractionResult {
        let startTime = Date()
        
        // Budget check
        let estimatedCost = estimateTotalCost(chunks: chunks, provider: provider)
        let budgetState = await budgetTracker.wouldExceedBudget(
            providerId: providerId,
            additionalCostUsd: estimatedCost,
            budget: budget
        )
        
        if budgetState.isBlocked {
            return ExtractionResult(
                candidates: [],
                rejected: [],
                processingTime: Date().timeIntervalSince(startTime)
            )
        }
        
        // Scrub secrets from all chunks
        var scrubbedChunks: [(chunk: Chunk, scrubbed: ScrubbedChunk)] = []
        for chunk in chunks {
            let scrubbed = await secretScrubber.scrub(chunk.text)
            scrubbedChunks.append((chunk, scrubbed))
        }
        
        // Extract from chunks in parallel
        var allCandidates: [APICandidate] = []
        var allRejections: [Rejection] = []
        var totalTokens = 0
        var totalCost = 0.0
        
        // Process in batches
        for batch in scrubbedChunks.chunked(into: maxParallelChunks) {
            let results: [ChunkResult] = await withTaskGroup(of: ChunkResult.self) { group in
                for (chunk, scrubbed) in batch {
                    group.addTask { [weak self, provider] in
                        guard let self = self else { return ChunkResult.empty }
                        return await self.extractFromChunk(chunk, scrubbedText: scrubbed.text, provider: provider)
                    }
                }
                
                var results: [ChunkResult] = []
                for await result in group {
                    results.append(result)
                }
                return results
            }
            
            // Aggregate results
            for result in results {
                totalTokens += result.tokensUsed
                totalCost += result.costUsd
                
                // Verify provenance for each candidate
                let (verified, rejected) = verifyProvenance(
                    candidates: result.candidates,
                    chunk: result.chunk,
                    scrubbedText: result.scrubbedText
                )
                
                allCandidates.append(contentsOf: verified)
                allRejections.append(contentsOf: rejected)
            }
        }
        
        // Deduplicate
        let (unique, duplicates) = deduplicateCandidates(allCandidates)
        allCandidates = unique
        allRejections.append(contentsOf: duplicates)
        
        // Record usage
        await budgetTracker.record(
            providerId: providerId,
            feature: .parsing,
            costUsd: totalCost,
            tokens: TokenUsage(promptTokens: totalTokens / 2, completionTokens: totalTokens / 2, totalTokens: totalTokens)
        )
        
        return ExtractionResult(
            candidates: allCandidates,
            rejected: allRejections,
            totalTokens: totalTokens,
            totalCost: totalCost,
            processingTime: Date().timeIntervalSince(startTime)
        )
    }
    
    // MARK: - Private
    
    private struct ChunkResult {
        let chunk: Chunk
        let scrubbedText: String
        let candidates: [APICandidate]
        let tokensUsed: Int
        let costUsd: Double
        
        static let empty = ChunkResult(
            chunk: Chunk(
                text: "",
                sectionPath: [],
                originalSpan: TextRange(start: 0, end: 0),
                tokenEstimate: 0
            ),
            scrubbedText: "",
            candidates: [],
            tokensUsed: 0,
            costUsd: 0
        )
    }
    
    private func extractFromChunk(
        _ chunk: Chunk,
        scrubbedText: String,
        provider: any AIProviderClient
    ) async -> ChunkResult {
        let prompt = buildExtractionPrompt(chunk: chunk, scrubbedText: scrubbedText)
        
        var lastError: Error?
        var retryDelay = initialRetryDelay
        
        for attempt in 0..<maxRetries {
            do {
                let messages = [
                    ChatMessage.system(systemPrompt),
                    ChatMessage.user(prompt)
                ]
                
                let response = try await provider.chat(messages: messages, maxTokens: 8192)
                
                let candidates = parseCandidates(response.content, chunkId: chunk.id)
                let tokens = response.usage?.totalTokens ?? estimateTokens(response.content)
                let cost = provider.costEstimate(promptTokens: tokens / 2, completionTokens: tokens / 2)
                
                return ChunkResult(
                    chunk: chunk,
                    scrubbedText: scrubbedText,
                    candidates: candidates,
                    tokensUsed: tokens,
                    costUsd: cost
                )
            } catch let error as AIProviderError {
                lastError = error
                
                if case .rateLimitExceeded = error {
                    try? await Task.sleep(nanoseconds: UInt64(retryDelay * 1_000_000_000))
                    retryDelay *= 2 // Exponential backoff
                    continue
                }
                break
            } catch {
                lastError = error
                break
            }
        }
        
        // Return empty result on failure
        return ChunkResult(
            chunk: chunk,
            scrubbedText: scrubbedText,
            candidates: [],
            tokensUsed: 0,
            costUsd: 0
        )
    }
    
    private func buildExtractionPrompt(chunk: Chunk, scrubbedText: String) -> String {
        let sectionPath = chunk.sectionPath.joined(separator: " > ")
        let prefix = sectionPath.isEmpty ? "" : "Section: \(sectionPath)\n\n"
        
        return """
        \(prefix)Extract all API endpoints from the following documentation.
        
        Document:
        ```
        \(scrubbedText)
        ```
        
        Return a JSON array of API candidates with method, path, summary, parameters, request_body_schema, auth_hint, and source_span.
        The source_span MUST be an exact substring from the document above.
        """
    }
    
    private let systemPrompt = """
    You are an API documentation analyzer. Extract all REST API endpoints from the provided documentation.
    
    For each endpoint, return a JSON object with:
    - method: HTTP method (GET, POST, PUT, DELETE, PATCH, etc.)
    - path: The API path pattern (e.g., /users/{id})
    - summary: Brief description of the endpoint
    - parameters: Array of parameter objects with name, location (query/path/header), type, required, description
    - request_body_schema: Object schema for request body (if applicable)
    - auth_hint: Authentication requirements (e.g., "Bearer token", "API Key in header")
    - source_span: EXACT substring from the document that describes this endpoint
    
    IMPORTANT: source_span must be an exact match from the input text. Do not paraphrase or summarize.
    
    Return ONLY valid JSON array.
    """
    
    private func parseCandidates(_ json: String, chunkId: UUID) -> [APICandidate] {
        // Clean and parse JSON
        let cleanedJson = json
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
        
        guard let data = cleanedJson.data(using: .utf8) else { return [] }
        
        do {
            let json = try JSONSerialization.jsonObject(with: data)
            
            // Handle both array and object with candidates
            var items: [[String: Any]] = []
            
            if let array = json as? [[String: Any]] {
                items = array
            } else if let dict = json as? [String: Any], let candidates = dict["candidates"] as? [[String: Any]] {
                items = candidates
            }
            
            return items.compactMap { dict -> APICandidate? in
                guard let method = dict["method"] as? String,
                      let path = dict["path"] as? String,
                      let sourceSpan = dict["source_span"] as? String else {
                    return nil
                }
                
                let summary = dict["summary"] as? String ?? ""
                let authHint = dict["auth_hint"] as? String
                
                var parameters: [APIParameter] = []
                if let params = dict["parameters"] as? [[String: Any]] {
                    parameters = params.compactMap { p -> APIParameter? in
                        guard let name = p["name"] as? String,
                              let location = p["location"] as? String,
                              let type = p["type"] as? String else {
                            return nil
                        }
                        return APIParameter(
                            name: name,
                            location: location,
                            type: type,
                            required: p["required"] as? Bool ?? false,
                            description: p["description"] as? String
                        )
                    }
                }
                
                return APICandidate(
                    method: method,
                    path: path,
                    summary: summary,
                    parameters: parameters,
                    requestBodySchema: dict["request_body_schema"] as? [String: Any],
                    authHint: authHint,
                    sourceSpan: sourceSpan,
                    chunkId: chunkId
                )
            }
        } catch {
            return []
        }
    }
    
    private func verifyProvenance(
        candidates: [APICandidate],
        chunk: Chunk,
        scrubbedText: String
    ) -> (verified: [APICandidate], rejected: [Rejection]) {
        var verified: [APICandidate] = []
        var rejected: [Rejection] = []
        
        for candidate in candidates {
            // Check if source_span exists in the chunk (case-insensitive search)
            let normalizedChunk = scrubbedText.lowercased()
            let normalizedSpan = candidate.sourceSpan.lowercased()
            
            if normalizedChunk.contains(normalizedSpan) && normalizedSpan.count >= 10 {
                verified.append(candidate)
            } else {
                // Flag as low confidence but still include
                let lowConfidence = APICandidate(
                    id: candidate.id,
                    method: candidate.method,
                    path: candidate.path,
                    summary: candidate.summary,
                    parameters: candidate.parameters,
                    requestBodySchema: candidate.requestBodySchema.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] },
                    authHint: candidate.authHint,
                    sourceSpan: candidate.sourceSpan,
                    confidence: 0.5,
                    chunkId: candidate.chunkId
                )
                
                rejected.append(Rejection(
                    candidate: lowConfidence,
                    reason: .provenanceFailed,
                    originalChunkId: chunk.id
                ))
            }
        }
        
        return (verified, rejected)
    }
    
    private func deduplicateCandidates(
        _ candidates: [APICandidate]
    ) -> (unique: [APICandidate], duplicates: [Rejection]) {
        var seen: Set<String> = []
        var unique: [APICandidate] = []
        var duplicates: [Rejection] = []
        
        for candidate in candidates {
            let key = "\(candidate.method):\(candidate.path)"
            
            if seen.contains(key) {
                duplicates.append(Rejection(
                    candidate: candidate,
                    reason: .duplicate,
                    originalChunkId: candidate.chunkId
                ))
            } else {
                seen.insert(key)
                unique.append(candidate)
            }
        }
        
        return (unique, duplicates)
    }
    
    private func estimateTotalCost(chunks: [Chunk], provider: any AIProviderClient) -> Double {
        // Estimate ~500 tokens per chunk
        let tokensPerChunk = 500
        let totalTokens = chunks.count * tokensPerChunk
        return provider.costEstimate(promptTokens: totalTokens / 2, completionTokens: totalTokens / 2)
    }
    
    private func estimateTokens(_ text: String) -> Int {
        // Rough estimate: 4 chars per token
        return text.count / 4
    }
}

// MARK: - Array Extension

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}