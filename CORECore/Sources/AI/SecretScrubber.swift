import Foundation
import CryptoKit

// MARK: - Scrubbed Chunk

/// Result of scrubbing secrets from text
public struct ScrubbedChunk: Sendable {
    /// The scrubbed text with placeholders
    public let text: String
    
    /// Map of placeholder -> original value for restoration
    public let replacements: [String: String]
    
    /// SHA-256 hash of original text (for audit)
    public let originalHash: String
    
    /// SHA-256 hash of scrubbed text (for audit)
    public let scrubbedHash: String
    
    public init(text: String, replacements: [String: String], originalHash: String, scrubbedHash: String) {
        self.text = text
        self.replacements = replacements
        self.originalHash = originalHash
        self.scrubbedHash = scrubbedHash
    }
}

// MARK: - Secret Type

/// Types of secrets that can be detected
public enum SecretType: String, CaseIterable, Sendable {
    case bearer = "bearer"
    case apiKey = "apikey"
    case awsKey = "aws-key"
    case jwt = "jwt"
    case privateKey = "private-key"
    case custom = "custom"
}

// MARK: - Secret Pattern

/// A configurable secret detection pattern
public struct SecretPattern: Codable, Sendable, Identifiable, Hashable {
    public let id: UUID
    public var regex: String
    public var isEnabled: Bool
    public var displayName: String
    
    public init(id: UUID = UUID(), regex: String, isEnabled: Bool = true, displayName: String) {
        self.id = id
        self.regex = regex
        self.isEnabled = isEnabled
        self.displayName = displayName
    }
}

// MARK: - Secret Scrubber

/// Actor for scrubbing secrets from text before LLM processing
public actor SecretScrubber {
    
    public static let shared = SecretScrubber()
    
    /// Default patterns (OWASP-aligned)
    static let defaultPatterns: [SecretPattern] = [
        SecretPattern(
            regex: #"bearer\s+([A-Za-z0-9._-]{20,})"#,
            displayName: "Bearer Token"
        ),
        SecretPattern(
            regex: #"(?i)(api[_-]?key|x-api-key|x-auth-token)\s*[:=]\s*['"]?([A-Za-z0-9._-]{16,})"#,
            displayName: "API Key"
        ),
        SecretPattern(
            regex: #"AKIA[0-9A-Z]{16}"#,
            displayName: "AWS Access Key"
        ),
        SecretPattern(
            regex: #"eyJ[A-Za-z0-9._-]+\.[A-Za-z0-9._-]+\.[A-Za-z0-9._-]+"#,
            displayName: "JWT"
        ),
        SecretPattern(
            regex: #"-----BEGIN [A-Z ]+PRIVATE KEY-----[\s\S]+?-----END [A-Z ]+PRIVATE KEY-----"#,
            displayName: "Private Key"
        )
    ]
    
    private var customPatterns: [SecretPattern] = []
    private var counter: [SecretType: Int] = [:]
    
    public init() {}
    
    /// Scrub secrets from text
    /// - Parameter text: Input text to scrub
    /// - Returns: Scrubbed chunk with replacements map
    public func scrub(_ text: String) -> ScrubbedChunk {
        let originalHash = sha256(text)
        var scrubbedText = text
        var replacements: [String: String] = [:]
        
        let allPatterns = customPatterns.isEmpty ? Self.defaultPatterns : (Self.defaultPatterns + customPatterns)
        
        for pattern in allPatterns where pattern.isEnabled {
            guard let regex = try? Regex<Substring>(pattern.regex) else {
                continue
            }
            
            let secretType = SecretType(rawValue: pattern.displayName.lowercased().replacingOccurrences(of: " ", with: "-")) ?? .custom
            
            // Find all matches and process from end to beginning to preserve indices
            let matches = scrubbedText.matches(of: regex)
            
            for match in matches.reversed() {
                // Use full match as the secret value
                let secretValue = String(match.0)
                
                // Generate placeholder
                let placeholder = generatePlaceholder(for: secretType)
                replacements[placeholder] = secretValue
                
                // Replace in text
                scrubbedText = scrubbedText.replacingOccurrences(of: secretValue, with: placeholder)
            }
        }
        
        let scrubbedHash = sha256(scrubbedText)
        
        return ScrubbedChunk(
            text: scrubbedText,
            replacements: replacements,
            originalHash: originalHash,
            scrubbedHash: scrubbedHash
        )
    }
    
    /// Unscrub text by restoring placeholders to original values
    /// - Parameters:
    ///   - chunk: Original scrubbed chunk with replacements map
    ///   - llmOutput: LLM output with placeholders
    /// - Returns: Text with original secrets restored
    public func unscrub(_ chunk: ScrubbedChunk, llmOutput: String) -> String {
        var result = llmOutput
        
        // Sort by length (longest first) to avoid partial replacements
        let sortedReplacements = chunk.replacements.sorted { $0.key.count > $1.key.count }
        
        for (placeholder, originalValue) in sortedReplacements {
            result = result.replacingOccurrences(of: placeholder, with: originalValue)
        }
        
        return result
    }
    
    // MARK: - Pattern Management
    
    /// Get all patterns (default + custom)
    public func getPatterns() -> [SecretPattern] {
        return customPatterns.isEmpty ? Self.defaultPatterns : (Self.defaultPatterns + customPatterns)
    }
    
    /// Add a custom pattern
    public func addPattern(_ pattern: SecretPattern) throws {
        // Validate regex
        _ = try Regex<Substring>(pattern.regex)
        customPatterns.append(pattern)
    }
    
    /// Remove a custom pattern
    public func removePattern(id: UUID) {
        customPatterns.removeAll { $0.id == id }
    }
    
    /// Toggle a pattern
    public func togglePattern(id: UUID, enabled: Bool) {
        if let index = customPatterns.firstIndex(where: { $0.id == id }) {
            customPatterns[index].isEnabled = enabled
        }
    }
    
    /// Validate a regex pattern
    public func validateRegex(_ pattern: String) -> Result<Bool, Error> {
        do {
            _ = try Regex<Substring>(pattern)
            return .success(true)
        } catch {
            return .failure(error)
        }
    }
    
    /// Test scrubbing against sample text
    public func testScrub(_ text: String) -> (scrubbed: String, detected: Int) {
        let result = scrub(text)
        let detected = result.replacements.count
        return (result.text, detected)
    }
    
    // MARK: - Private
    
    private func generatePlaceholder(for type: SecretType) -> String {
        let count = (counter[type] ?? 0) + 1
        counter[type] = count
        return "<REDACTED:\(type.rawValue)-\(count)>"
    }
    
    private func sha256(_ string: String) -> String {
        let data = Data(string.utf8)
        let hash = SHA256.hash(data: data)
        return hash.compactMap { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Secret Scrubber Settings

/// Settings for the secret scrubber
public final class SecretScrubberSettings: ObservableObject {
    
    @Published public var patterns: [SecretPattern] = []
    
    private let userDefaultsKey = "secret-scrubber-patterns"
    
    public init() {
        loadPatterns()
    }
    
    public func loadPatterns() {
        if let data = UserDefaults.standard.data(forKey: userDefaultsKey),
           let decoded = try? JSONDecoder().decode([SecretPattern].self, from: data) {
            patterns = decoded
        } else {
            // Load defaults
            patterns = SecretScrubber.defaultPatterns.map { pattern in
                SecretPattern(
                    id: pattern.id,
                    regex: pattern.regex,
                    isEnabled: pattern.isEnabled,
                    displayName: pattern.displayName
                )
            }
        }
    }
    
    public func savePatterns() {
        if let encoded = try? JSONEncoder().encode(patterns) {
            UserDefaults.standard.set(encoded, forKey: userDefaultsKey)
        }
    }
    
    public func addPattern(regex: String, displayName: String) -> Bool {
        do {
            _ = try Regex<Substring>(regex)
            let pattern = SecretPattern(regex: regex, displayName: displayName)
            patterns.append(pattern)
            savePatterns()
            return true
        } catch {
            return false
        }
    }
    
    public func removePattern(id: UUID) {
        patterns.removeAll { $0.id == id }
        savePatterns()
    }
    
    public func togglePattern(id: UUID, enabled: Bool) {
        if let index = patterns.firstIndex(where: { $0.id == id }) {
            patterns[index].isEnabled = enabled
            savePatterns()
        }
    }
}
