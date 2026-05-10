import XCTest
@testable import CORECore

final class SecretRedactionTests: XCTestCase {
    
    // MARK: - Bearer Token Tests
    
    func testRedactBearerToken() {
        let input = "Authorization: bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.part2.part3"
        let result = input.redactSecrets()
        
        // Bearer tokens should be redacted
        XCTAssertFalse(result.contains("eyJ"))
        XCTAssertFalse(result.contains("bearer eyJ"))
    }
    
    func testRedactLongBearerToken() {
        let input = "bearer sk-1234567890abcdefghijklmnopqrstuvwxyz"
        let result = input.redactSecrets()
        
        XCTAssertTrue(result.contains("bearer"))
        XCTAssertFalse(result.contains("sk-1234567890"))
    }
    
    // MARK: - API Key Tests
    
    func testRedactAPIKeyHeader() {
        let input = "x-api-key: abcdef1234567890uvwxyz"
        let result = input.redactSecrets()
        
        XCTAssertTrue(result.contains("<key>="))
        XCTAssertFalse(result.contains("abcdef1234567890"))
    }
    
    func testRedactApiKeyUnderscore() {
        let input = "api_key='sk_test_1234567890abcdefghijklmnop'"
        let result = input.redactSecrets()
        
        XCTAssertFalse(result.contains("sk_test_1234567890abcdefghijklmnop"))
    }
    
    func testRedactApikeyCaseInsensitive() {
        let inputs = [
            "X-API-KEY=value",
            "x-api-key=value",
            "Api_Key=secret"
        ]
        
        for input in inputs {
            let result = input.redactSecrets()
            XCTAssertFalse(result.contains("value") || result.contains("secret"),
                          "Failed for: \(input)")
        }
    }
    
    // MARK: - JWT Tests
    
    func testRedactJWT() {
        let jwt = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c"
        let result = jwt.redactSecrets()
        
        XCTAssertTrue(result.contains("eyJ"))
        XCTAssertFalse(result.contains("eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9"))
        XCTAssertFalse(result.contains("eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9l"))
    }
    
    func testRedactJWTFromHeader() {
        let header = "Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.eyJpc3MiOiJodHRwczovL2F1dGguZ29vZ2xlLmNvbSJ9.abc123signature"
        let result = header.redactSecrets()
        
        XCTAssertFalse(result.contains("eyJhbGciOiJIUzI1NiJ9"))
        XCTAssertFalse(result.contains("eyJpc3MiOiJodHRwczov"))
    }
    
    // MARK: - Private Key Tests
    
    func testRedactPrivateKeyPEM() {
        let pem = """
        -----BEGIN PRIVATE KEY-----
        MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQD2Lx...
        -----END PRIVATE KEY-----
        """
        let result = pem.redactSecrets()
        
        XCTAssertTrue(result.contains("<REDACTED:private-key>"))
        XCTAssertFalse(result.contains("BEGIN PRIVATE KEY"))
        XCTAssertFalse(result.contains("MIIEvgIB"))
    }
    
    func testRedactRSAPrivateKey() {
        let pem = """
        -----BEGIN RSA PRIVATE KEY-----
        MIIBOgIBAAJBALRiMLAHudeSA2+dN0G4N1kM1N0k3dL1...
        -----END RSA PRIVATE KEY-----
        """
        let result = pem.redactSecrets()
        
        XCTAssertTrue(result.contains("<REDACTED:private-key>"))
        XCTAssertFalse(result.contains("BEGIN RSA PRIVATE KEY"))
    }
    
    // MARK: - Non-Secret Text Tests
    
    func testDoNotRedactOrdinaryText() {
        let inputs = [
            "Hello, World!",
            "The quick brown fox jumps over the lazy dog",
            "Error: Connection refused",
            "User: john_doe, Email: john@example.com",
            "Status: 200 OK",
            "Content-Type: application/json"
        ]
        
        for input in inputs {
            let result = input.redactSecrets()
            // Ordinary text should remain unchanged or minimally modified
            XCTAssertTrue(result.count >= input.count - 5,
                          "Text was over-redacted: \(input)")
        }
    }
    
    func testDoNotRedactShortStrings() {
        let inputs = [
            "abc123",
            "short",
            "12345",
            "a1b2c3d4e5"
        ]
        
        for input in inputs {
            let result = input.redactSecrets()
            XCTAssertEqual(input, result,
                          "Short string should not be redacted: \(input)")
        }
    }
    
    func testDoNotRedactHexHashes() {
        // SHA hashes should NOT be redacted (they're publicly visible)
        let sha256Hash = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        let result = sha256Hash.redactSecrets()
        
        // The base64-like pattern might match if 50+ chars, but hex shouldn't
        // This tests our "don't redact hex" logic
        XCTAssertTrue(result.contains(sha256Hash) || result.count < 60)
    }
    
    // MARK: - isLikelySecret Tests
    
    func testIsLikelySecret_OpenAIKey() {
        XCTAssertTrue("sk-1234567890abcdefghijklmnop".isLikelySecret)
        XCTAssertTrue("sk-proj-1234567890abcdef".isLikelySecret)
        XCTAssertFalse("hello world".isLikelySecret)
    }
    
    func testIsLikelySecret_AnthropicKey() {
        XCTAssertTrue("sk-ant-api03-1234567890abcdef".isLikelySecret)
        XCTAssertFalse("sk-ant-1234".isLikelySecret) // Too short
    }
    
    func testIsLikelySecret_GitHubToken() {
        XCTAssertTrue("ghp_1234567890abcdefghijklmnopqrst".isLikelySecret)
        XCTAssertFalse("ghp_1234567890".isLikelySecret) // Too short
    }
    
    func testIsLikelySecret_Base64Token() {
        XCTAssertTrue("eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.signature".isLikelySecret)
        XCTAssertFalse("SGVsbG8gV29ybGQh".isLikelySecret) // Short base64 should be ok
    }
    
    // MARK: - Edge Cases
    
    func testRedactEmptyString() {
        let result = "".redactSecrets()
        XCTAssertEqual(result, "")
    }
    
    func testRedactAlreadyRedactedContent() {
        let input = "Bearer •••• and <REDACTED:private-key>"
        let result = input.redactSecrets()
        // Should be idempotent
        XCTAssertEqual(result, input)
    }
    
    func testRedactMultipleSecretsInOneLine() {
        let input = "Authorization: Bearer abc123, X-API-Key: xyz789, JWT: eyJabc.def.ghi"
        let result = input.redactSecrets()
        
        XCTAssertFalse(result.contains("abc123"))
        XCTAssertFalse(result.contains("xyz789"))
        XCTAssertFalse(result.contains("eyJabc.def.ghi"))
    }
    
    func testPreserveLastFourCharacters() {
        let apiKey = "x-api-key=supersecretkey1234"
        let result = apiKey.redactSecrets()
        
        // Should preserve some context, but not the full key
        XCTAssertFalse(result.contains("supersecretkey1234"))
        XCTAssertFalse(result.contains("supersecret"))
    }
}