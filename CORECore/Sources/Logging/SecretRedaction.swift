import Foundation

extension String {
    /// Redacts common secret patterns from a string for display purposes.
    /// Uses regex patterns from §4.2 G-P10.
    func redactSecrets() -> String {
        var result = self
        
        // Pattern 1: Bearer tokens (e.g., "bearer abc123xyz...")
        result = result.replacing(pattern: #"bearer\s+[A-Za-z0-9._-]{20,}"#, with: "bearer ••••")
        
        // Pattern 2: API keys (api_key, x-api-key, etc.) - preserve last 4 chars
        result = result.replacingWithTransform(pattern: #"(api[_-]?key|x-api-key)['\"\s:=]+([A-Za-z0-9._-]{16,})"#) { match in
            // Preserve last 4 characters of the secret
            let last4 = String(match.suffix(4))
            return "<key>=\(last4)"
        }
        
        // Pattern 3: JWT tokens (eyJ...header...payload...signature)
        result = result.replacing(pattern: #"eyJ[A-Za-z0-9._-]+\.[A-Za-z0-9._-]+\.[A-Za-z0-9._-]+"#, with: "eyJ•••.•••.•••")
        
        // Pattern 4: PKCS private keys (PEM format)
        result = result.replacing(pattern: #"-----BEGIN [A-Z ]+ KEY-----[\s\S]+?-----END [A-Z ]+ KEY-----"#, with: "<REDACTED:private-key>")
        
        // Pattern 5: Generic long alphanumeric strings that might be tokens
        // Only matches 50+ char strings that look like base64 tokens
        result = result.replacingWithTransform(pattern: #"[A-Za-z0-9+/]{50,}={0,2}"#) { match in
            // Don't redact if it looks like a hash (mostly hex)
            let hexCount = match.filter { $0.isHexDigit || $0 == "-" }.count
            let ratio = Double(hexCount) / Double(match.count)
            if ratio > 0.9 {
                // Looks like a hex hash - don't redact
                return match
            }
            return "••••" + String(match.suffix(4))
        }
        
        return result
    }
    
    /// Simple regex replacement with a string
    private func replacing(pattern: String, with replacement: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return self
        }
        
        let range = NSRange(self.startIndex..., in: self)
        return regex.stringByReplacingMatches(in: self, options: [], range: range, withTemplate: replacement)
    }
    
    /// Replacement with a transform function for the matched string
    private func replacingWithTransform(pattern: String, transform: (String) -> String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return self
        }
        
        let range = NSRange(self.startIndex..., in: self)
        let matches = regex.matches(in: self, options: [], range: range)
        
        var result = self
        for match in matches.reversed() {
            guard let matchRange = Range(match.range, in: result) else { continue }
            let matchedString = String(result[matchRange])
            let replacementString = transform(matchedString)
            result.replaceSubrange(matchRange, with: replacementString)
        }
        
        return result
    }
    
    /// Returns true if this string appears to be a secret that should be masked
    var isLikelySecret: Bool {
        // Check for common secret patterns
        let patterns = [
            #"^[A-Za-z0-9+/]{32,}={0,2}$"#,  // Base64 token
            #"^sk-[A-Za-z0-9]{20,}$"#,       // OpenAI-style key
            #"^sk-ant-[A-Za-z0-9]{20,}$"#,   // Anthropic key
            #"^ghp_[A-Za-z0-9]{36}$"#,       // GitHub token
        ]
        
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               regex.matches(in: self, range: NSRange(self.startIndex..., in: self)).count > 0 {
                return true
            }
        }
        
        return false
    }
}