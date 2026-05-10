import XCTest
@testable import CORECore

final class KeychainServiceTests: XCTestCase {
    
    var keychainService: KeychainService!
    
    override func setUp() async throws {
        keychainService = KeychainService()
        // Clean up any existing test items
        try? await keychainService.deleteAll(matching: KeychainQuery(service: "com.core.app.tests"))
    }
    
    override func tearDown() async throws {
        // Clean up test items
        try? await keychainService.deleteAll(matching: KeychainQuery(service: "com.core.app.tests"))
    }
    
    // MARK: - Save & Load Tests
    
    func testSaveAndLoad() async throws {
        let testData = "Hello, Keychain!".data(using: .utf8)!
        let account = "test-user-\(UUID().uuidString)"
        
        let ref = try await keychainService.save(
            value: testData,
            account: account,
            service: "com.core.app.tests"
        )
        
        let loadedData = try await keychainService.load(ref: ref)
        
        XCTAssertEqual(loadedData, testData)
    }
    
    func testSaveAndLoadString() async throws {
        let testString = "This is a secret message with special chars: 日本語 emoji 🎉"
        let account = "test-string-\(UUID().uuidString)"
        
        let ref = try await keychainService.saveString(
            testString,
            account: account,
            service: "com.core.app.tests"
        )
        
        let loadedString = try await keychainService.loadString(ref: ref)
        
        XCTAssertEqual(loadedString, testString)
    }
    
    // MARK: - Update Tests
    
    func testUpdate() async throws {
        let originalData = "Original data".data(using: .utf8)!
        let updatedData = "Updated data".data(using: .utf8)!
        let account = "test-update-\(UUID().uuidString)"
        
        let ref = try await keychainService.save(
            value: originalData,
            account: account,
            service: "com.core.app.tests"
        )
        
        try await keychainService.update(ref: ref, value: updatedData)
        
        let loadedData = try await keychainService.load(ref: ref)
        
        XCTAssertEqual(loadedData, updatedData)
    }
    
    func testUpdateNonExistentItem() async throws {
        let data = "New data".data(using: .utf8)!
        let account = "test-update-new-\(UUID().uuidString)"
        
        // Create a ref for an item that doesn't exist
        let ref = KeychainItemRef(account: account, service: "com.core.app.tests")
        
        // Update should save it
        try await keychainService.update(ref: ref, value: data)
        
        // And load should work
        let loadedData = try await keychainService.load(ref: ref)
        XCTAssertEqual(loadedData, data)
    }
    
    // MARK: - Delete Tests
    
    func testDelete() async throws {
        let testData = "Data to delete".data(using: .utf8)!
        let account = "test-delete-\(UUID().uuidString)"
        
        let ref = try await keychainService.save(
            value: testData,
            account: account,
            service: "com.core.app.tests"
        )
        
        try await keychainService.delete(ref: ref)
        
        // Loading should throw
        do {
            _ = try await keychainService.load(ref: ref)
            XCTFail("Should have thrown itemNotFound")
        } catch let error as KeychainError {
            if case .itemNotFound = error {
                // Expected
            } else {
                throw error
            }
        }
    }
    
    func testIdempotentDelete() async throws {
        let testData = "Data".data(using: .utf8)!
        let account = "test-idempotent-\(UUID().uuidString)"
        
        let ref = try await keychainService.save(
            value: testData,
            account: account,
            service: "com.core.app.tests"
        )
        
        // Delete twice should not throw
        try await keychainService.delete(ref: ref)
        try await keychainService.delete(ref: ref)
    }
    
    func testDeleteAll() async throws {
        // Save multiple items
        for i in 0..<3 {
            let testData = "Data \(i)".data(using: .utf8)!
            _ = try await keychainService.save(
                value: testData,
                account: "batch-\(i)-\(UUID().uuidString)",
                service: "com.core.app.tests"
            )
        }
        
        let count = try await keychainService.deleteAll(
            matching: KeychainQuery(service: "com.core.app.tests")
        )
        
        XCTAssertGreaterThan(count, 0)
    }
    
    // MARK: - Verification Tests
    
    func testVerifyAllRefs() async throws {
        let testData = "Verify me".data(using: .utf8)!
        
        // Create refs, some exist, some don't
        let existingRef = try await keychainService.save(
            value: testData,
            account: "verify-\(UUID().uuidString)",
            service: "com.core.app.tests"
        )
        
        let nonExistentRef = KeychainItemRef(
            account: "non-existent-\(UUID().uuidString)",
            service: "com.core.app.tests"
        )
        
        let missing = await keychainService.verifyAllRefs([existingRef, nonExistentRef])
        
        XCTAssertEqual(missing.count, 1)
        XCTAssertEqual(missing.first?.account, nonExistentRef.account)
    }
    
    func testVerifyRef() async throws {
        let testData = "Verify single".data(using: .utf8)!
        
        let ref = try await keychainService.save(
            value: testData,
            account: "verify-single-\(UUID().uuidString)",
            service: "com.core.app.tests"
        )
        
        XCTAssertTrue(await keychainService.verify(ref: ref))
        
        await keychainService.delete(ref: ref)
        
        XCTAssertFalse(await keychainService.verify(ref: ref))
    }
    
    // MARK: - Codable Tests
    
    func testSaveAndLoadCodable() async throws {
        struct TestStruct: Codable {
            let name: String
            let value: Int
        }
        
        let testObject = TestStruct(name: "Test", value: 42)
        let account = "test-codable-\(UUID().uuidString)"
        
        let ref = try await keychainService.save(
            testObject,
            account: account,
            service: "com.core.app.tests"
        )
        
        let loaded: TestStruct = try await keychainService.load(ref: ref, as: TestStruct.self)
        
        XCTAssertEqual(loaded.name, "Test")
        XCTAssertEqual(loaded.value, 42)
    }
    
    // MARK: - Error Handling Tests
    
    func testItemNotFoundError() async throws {
        let ref = KeychainItemRef(
            account: "does-not-exist-\(UUID().uuidString)",
            service: "com.core.app.tests"
        )
        
        do {
            _ = try await keychainService.load(ref: ref)
            XCTFail("Should have thrown")
        } catch let error as KeychainError {
            if case .itemNotFound = error {
                // Expected
            } else {
                XCTFail("Wrong error type: \(error)")
            }
        }
    }
    
    func testDuplicateItem() async throws {
        let testData = "Duplicate test".data(using: .utf8)!
        let account = "duplicate-\(UUID().uuidString)"
        
        // First save should succeed
        _ = try await keychainService.save(
            value: testData,
            account: account,
            service: "com.core.app.tests"
        )
        
        // Second save with same account should update (not throw duplicate)
        let ref = try await keychainService.save(
            value: "Updated".data(using: .utf8)!,
            account: account,
            service: "com.core.app.tests"
        )
        
        // Should be able to load the updated value
        let loaded = try await keychainService.loadString(ref: ref)
        XCTAssertEqual(loaded, "Updated")
    }
    
    // MARK: - KeychainItemRef Tests
    
    func testKeychainItemRefCodable() throws {
        let ref = KeychainItemRef(
            account: "test",
            service: "com.core.app",
            accessGroup: "group"
        )
        
        let data = try XCTUnwrap(ref.encode())
        let decoded = try XCTUnwrap(KeychainItemRef(data: data))
        
        XCTAssertEqual(ref.uuid, decoded.uuid)
        XCTAssertEqual(ref.account, decoded.account)
        XCTAssertEqual(ref.service, decoded.service)
    }
    
    func testKeychainItemRefHashable() throws {
        let ref1 = KeychainItemRef(account: "test", service: "com.core.app")
        let ref2 = KeychainItemRef(account: "test", service: "com.core.app")
        let ref3 = KeychainItemRef(account: "other", service: "com.core.app")
        
        XCTAssertEqual(ref1, ref2)
        XCTAssertNotEqual(ref1, ref3)
        
        let set = Set([ref1, ref2, ref3])
        XCTAssertEqual(set.count, 2)
    }
}