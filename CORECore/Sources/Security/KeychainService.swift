import Foundation
import Security
import OSLog

// MARK: - Keychain Errors

/// Errors that can occur during Keychain operations
public enum KeychainError: LocalizedError {
    case duplicateItem
    case itemNotFound
    case userInteractionRequired
    case unhandled(OSStatus, String)
    case invalidData
    case accessDenied
    
    public var errorDescription: String? {
        switch self {
        case .duplicateItem:
            return "An item with this account and service already exists in the Keychain."
        case .itemNotFound:
            return "The requested item was not found in the Keychain."
        case .userInteractionRequired:
            return "Keychain operation requires user interaction."
        case .unhandled(let status, let context):
            return "Keychain error (\(status)): \(context)"
        case .invalidData:
            return "The data stored in the Keychain is invalid."
        case .accessDenied:
            return "Access to the Keychain was denied."
        }
    }
    
    /// Initialize from an OSStatus code
    init(osStatus: OSStatus) {
        switch osStatus {
        case errSecSuccess:
            self = .itemNotFound // Shouldn't happen
        case errSecDuplicateItem:
            self = .duplicateItem
        case errSecItemNotFound:
            self = .itemNotFound
        case errSecAuthFailed:
            self = .userInteractionRequired
        case errSecInteractionNotAllowed:
            self = .userInteractionRequired
        case errSecNotAvailable:
            self = .accessDenied
        default:
            self = .unhandled(osStatus, "Unknown error")
        }
    }
}

// MARK: - Keychain Accessibility

/// Controls when the Keychain item becomes accessible
public enum KeychainAccessible {
    /// Accessible after the first unlock of the device, only on this device
    case afterFirstUnlockThisDeviceOnly
    
    /// Accessible when the device is unlocked
    case whenUnlocked
    
    /// Accessible when the device is unlocked, only on this device
    case whenUnlockedThisDeviceOnly
    
    /// Accessible after the first unlock
    case afterFirstUnlock
    
    /// Convert to SecItem accessible constant
    var secAttrAccessible: CFString {
        switch self {
        case .afterFirstUnlockThisDeviceOnly:
            return kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        case .whenUnlocked:
            return kSecAttrAccessibleWhenUnlocked
        case .whenUnlockedThisDeviceOnly:
            return kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        case .afterFirstUnlock:
            return kSecAttrAccessibleAfterFirstUnlock
        }
    }
}

// MARK: - Keychain Item Reference

/// An opaque reference to a Keychain item, stored in SwiftData
public struct KeychainItemRef: Codable, Hashable, Sendable {
    public let uuid: UUID
    public let account: String
    public let service: String
    public let accessGroup: String?
    
    public init(uuid: UUID = UUID(), account: String, service: String, accessGroup: String? = nil) {
        self.uuid = uuid
        self.account = account
        self.service = service
        self.accessGroup = accessGroup
    }
    
    /// Creates a reference from encoded data
    public init?(data: Data) {
        guard let ref = try? JSONDecoder().decode(KeychainItemRef.self, from: data) else {
            return nil
        }
        self.uuid = ref.uuid
        self.account = ref.account
        self.service = ref.service
        self.accessGroup = ref.accessGroup
    }
    
    /// Encodes this reference to Data for SwiftData storage
    public func encode() -> Data? {
        try? JSONEncoder().encode(self)
    }
}

// MARK: - Keychain Query

/// A query for finding Keychain items
public struct KeychainQuery: Sendable {
    public let account: String?
    public let service: String?
    public let accessGroup: String?
    
    public init(account: String? = nil, service: String? = nil, accessGroup: String? = nil) {
        self.account = account
        self.service = service
        self.accessGroup = accessGroup
    }
}

// MARK: - Keychain Service

/// Thread-safe actor for Keychain operations
/// All secrets (API keys, OAuth tokens, passcode hash) are stored exclusively via this service
public actor KeychainService {
    
    public init() {}
    
    private let logger = Logger(subsystem: "com.core.app", category: "auth")
    
    /// Default service identifier for CORE
    public static let defaultService = "com.core.app"
    
    /// Default access group (set from entitlements)
    public static let defaultAccessGroup = "$(AppIdentifierPrefix)com.core.shared"
    
    private let defaultAccessible: KeychainAccessible = .afterFirstUnlockThisDeviceOnly
    
    // MARK: - Save
    
    /// Saves a value to the Keychain and returns a reference
    /// - Parameters:
    ///   - value: The data to store
    ///   - account: The account name (typically user identifier)
    ///   - service: The service name (defaults to CORE's bundle ID)
    ///   - accessible: When the item should be accessible
    /// - Returns: A reference that can be used to retrieve the item later
    public func save(
        value: Data,
        account: String,
        service: String = KeychainService.defaultService,
        accessible: KeychainAccessible = KeychainAccessible.afterFirstUnlockThisDeviceOnly
    ) throws -> KeychainItemRef {
        // Generate a UUID for this item
        let itemUUID = UUID()
        
        // Build the query
        var query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrAccount: account,
            kSecAttrService: service,
            kSecAttrAccessible: accessible.secAttrAccessible,
            kSecValueData: value,
            kSecAttrLabel: "CORE-\(itemUUID.uuidString)"
        ]
        
        // Add access group if set
        let accessGroup = KeychainService.defaultAccessGroup
        if accessGroup != "$(AppIdentifierPrefix)com.core.shared" {
            query[kSecAttrAccessGroup] = accessGroup
        }
        
        // Try to add the item
        let status = SecItemAdd(query as CFDictionary, nil)
        
        if status == errSecDuplicateItem {
            // Item exists - update it
            let updateQuery: [CFString: Any] = [
                kSecClass: kSecClassGenericPassword,
                kSecAttrAccount: account,
                kSecAttrService: service
            ]
            
            let updateAttributes: [CFString: Any] = [
                kSecValueData: value
            ]
            
            let updateStatus = SecItemUpdate(updateQuery as CFDictionary, updateAttributes as CFDictionary)
            
            if updateStatus != errSecSuccess {
                logger.error("Keychain update failed: \(updateStatus)")
                throw KeychainError(osStatus: updateStatus)
            }
        } else if status != errSecSuccess {
            logger.error("Keychain save failed: \(status)")
            throw KeychainError(osStatus: status)
        }
        
        logger.info("Saved item to Keychain for account: \(account, privacy: .public)")
        
        return KeychainItemRef(
            uuid: itemUUID,
            account: account,
            service: service,
            accessGroup: accessGroup
        )
    }
    
    // MARK: - Load
    
    /// Loads data from the Keychain using a reference
    /// - Parameter ref: The reference to the stored item
    /// - Returns: The stored data
    public func load(ref: KeychainItemRef) throws -> Data {
        var query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrAccount: ref.account,
            kSecAttrService: ref.service,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]
        
        if let accessGroup = ref.accessGroup {
            query[kSecAttrAccessGroup] = accessGroup
        }
        
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        
        if status == errSecItemNotFound {
            logger.warning("Keychain item not found: \(ref.account)")
            throw KeychainError.itemNotFound
        } else if status != errSecSuccess {
            logger.error("Keychain load failed: \(status)")
            throw KeychainError(osStatus: status)
        }
        
        guard let data = result as? Data else {
            throw KeychainError.invalidData
        }
        
        return data
    }
    
    /// Loads data from the Keychain using account and service
    public func load(account: String, service: String = KeychainService.defaultService) throws -> Data {
        let ref = KeychainItemRef(account: account, service: service)
        return try load(ref: ref)
    }
    
    // MARK: - Update
    
    /// Updates an existing Keychain item
    /// - Parameters:
    ///   - ref: The reference to the stored item
    ///   - value: The new data
    public func update(ref: KeychainItemRef, value: Data) throws {
        var query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrAccount: ref.account,
            kSecAttrService: ref.service
        ]
        
        if let accessGroup = ref.accessGroup {
            query[kSecAttrAccessGroup] = accessGroup
        }
        
        let updateAttributes: [CFString: Any] = [
            kSecValueData: value
        ]
        
        let status = SecItemUpdate(query as CFDictionary, updateAttributes as CFDictionary)
        
        if status == errSecItemNotFound {
            // Item doesn't exist - save it instead
            _ = try save(value: value, account: ref.account, service: ref.service)
            return
        } else if status != errSecSuccess {
            logger.error("Keychain update failed: \(status)")
            throw KeychainError(osStatus: status)
        }
        
        logger.info("Updated item in Keychain for account: \(ref.account, privacy: .public)")
    }
    
    // MARK: - Delete
    
    /// Deletes an item from the Keychain (idempotent)
    /// - Parameter ref: The reference to the stored item
    public func delete(ref: KeychainItemRef) throws {
        var query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrAccount: ref.account,
            kSecAttrService: ref.service
        ]
        
        if let accessGroup = ref.accessGroup {
            query[kSecAttrAccessGroup] = accessGroup
        }
        
        let status = SecItemDelete(query as CFDictionary)
        
        // errSecItemNotFound is not an error (idempotent delete)
        if status == errSecSuccess || status == errSecItemNotFound {
            logger.info("Deleted item from Keychain for account: \(ref.account, privacy: .public)")
            return
        }
        
        logger.error("Keychain delete failed: \(status)")
        throw KeychainError(osStatus: status)
    }
    
    /// Deletes all items matching a query
    /// - Parameter query: The query to match items
    /// - Returns: The number of items deleted
    public func deleteAll(matching query: KeychainQuery) throws -> Int {
        var baseQuery: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword
        ]
        
        if let account = query.account {
            baseQuery[kSecAttrAccount] = account
        }
        
        if let service = query.service {
            baseQuery[kSecAttrService] = service
        }
        
        if let accessGroup = query.accessGroup {
            baseQuery[kSecAttrAccessGroup] = accessGroup
        }
        
        // First, count matching items
        var countQuery = baseQuery
        countQuery[kSecReturnAttributes] = true
        
        var result: AnyObject?
        let countStatus = SecItemCopyMatching(countQuery as CFDictionary, &result)
        
        if countStatus == errSecItemNotFound {
            return 0
        }
        
        // Delete all matching items
        let deleteStatus = SecItemDelete(baseQuery as CFDictionary)
        
        if deleteStatus == errSecItemNotFound {
            return 0
        } else if deleteStatus != errSecSuccess {
            logger.error("Keychain deleteAll failed: \(deleteStatus)")
            throw KeychainError(osStatus: deleteStatus)
        }
        
        // Return the actual count deleted
        let deletedCount = countStatus == errSecSuccess ? (result as? [[String: Any]])?.count ?? 1 : 0
        logger.info("Deleted \(deletedCount) items from Keychain")
        return deletedCount
    }
    
    // MARK: - Verification
    
    /// Verifies that all references still exist in the Keychain
    /// Used at app start to detect cross-device transfer issues
    /// - Parameter refs: The references to check
    /// - Returns: References that are missing from the Keychain
    public func verifyAllRefs(_ refs: [KeychainItemRef]) -> [KeychainItemRef] {
        var missing: [KeychainItemRef] = []
        
        for ref in refs {
            do {
                _ = try load(ref: ref)
            } catch KeychainError.itemNotFound {
                missing.append(ref)
            } catch {
                // Other errors also indicate the item is not accessible
                missing.append(ref)
            }
        }
        
        if !missing.isEmpty {
            logger.warning("Found \(missing.count) missing Keychain items")
        }
        
        return missing
    }
    
    /// Verifies a single reference exists
    public func verify(ref: KeychainItemRef) -> Bool {
        do {
            _ = try load(ref: ref)
            return true
        } catch {
            return false
        }
    }
}

// MARK: - Convenience String Extensions

public extension KeychainService {
    /// Saves a string value to the Keychain
    func saveString(_ value: String, account: String, service: String = KeychainService.defaultService) throws -> KeychainItemRef {
        guard let data = value.data(using: .utf8) else {
            throw KeychainError.invalidData
        }
        return try save(value: data, account: account, service: service)
    }
    
    /// Loads a string value from the Keychain
    func loadString(ref: KeychainItemRef) throws -> String {
        let data = try load(ref: ref)
        guard let string = String(data: data, encoding: .utf8) else {
            throw KeychainError.invalidData
        }
        return string
    }
}

// MARK: - Convenience Codable Extensions

public extension KeychainService {
    /// Saves an Encodable value to the Keychain
    func save<T: Encodable>(_ value: T, account: String, service: String = KeychainService.defaultService) throws -> KeychainItemRef {
        let data = try JSONEncoder().encode(value)
        return try save(value: data, account: account, service: service)
    }
    
    /// Loads a Decodable value from the Keychain
    func load<T: Decodable>(ref: KeychainItemRef, as type: T.Type) throws -> T {
        let data = try load(ref: ref)
        return try JSONDecoder().decode(type, from: data)
    }
}