import Foundation
import Security
import LocalAuthentication
import OSLog

// MARK: - App Lock Error

/// Errors that can occur during App Lock operations
public enum AppLockError: LocalizedError {
    case passcodeTooShort
    case passcodeTooSimple
    case biometricNotAvailable
    case biometricFailed
    case biometricFallback
    case biometricNotEnrolled
    case lockout(duration: TimeInterval)
    case disabled
    case invalidPasscode
    
    public var errorDescription: String? {
        switch self {
        case .passcodeTooShort:
            return "Passcode must be at least 4 characters"
        case .passcodeTooSimple:
            return "Passcode is too simple. Use a mix of letters, numbers, and symbols."
        case .biometricNotAvailable:
            return "Biometric authentication is not available on this Mac"
        case .biometricFailed:
            return "Biometric authentication failed"
        case .biometricFallback:
            return "Please use your passcode"
        case .biometricNotEnrolled:
            return "No biometric is set up. Please set up Touch ID in System Settings."
        case .lockout(let duration):
            return "Too many failed attempts. Try again in \(Int(duration)) seconds."
        case .disabled:
            return "App Lock is not enabled"
        case .invalidPasscode:
            return "Invalid passcode"
        }
    }
}

// MARK: - App Lock State

/// The current state of App Lock
public struct AppLockState: Codable {
    public var isEnabled: Bool
    public var biometricEnabled: Bool
    public var salt: Data?
    public var passwordHash: Data?
    public var iterations: Int
    public var failedAttempts: Int
    public var lockoutUntil: Date?
    
    public init(
        isEnabled: Bool = false,
        biometricEnabled: Bool = false,
        salt: Data? = nil,
        passwordHash: Data? = nil,
        iterations: Int = 600_000,
        failedAttempts: Int = 0,
        lockoutUntil: Date? = nil
    ) {
        self.isEnabled = isEnabled
        self.biometricEnabled = biometricEnabled
        self.salt = salt
        self.passwordHash = passwordHash
        self.iterations = iterations
        self.failedAttempts = failedAttempts
        self.lockoutUntil = lockoutUntil
    }
    
    public var isLockedOut: Bool {
        if let lockoutUntil = lockoutUntil, Date() < lockoutUntil {
            return true
        }
        return false
    }
}

// MARK: - App Lock Service

/// Actor for managing App Lock (passcode + Touch ID)
public actor AppLockService {
    
    public init() {}
    
    public static let shared = AppLockService()
    
    private let logger = Logger(subsystem: "com.core.app", category: "security")
    private let keychainService = KeychainService()
    
    private static let appLockKeychainKey = "app-lock-state"
    private static let maxFailedAttempts = 5
    private static let lockoutDuration: TimeInterval = 60
    
    private var cachedState: AppLockState?
    
    // MARK: - Public API
    
    /// Enables passcode protection
    public func enablePasscode(_ passcode: String) async throws {
        // Validate passcode
        try validatePasscode(passcode)
        
        // Generate salt
        let salt = try generateSalt()
        
        // Hash the passcode with PBKDF2
        let hash = try hashPasscode(passcode, salt: salt)
        
        // Store state
        let state = AppLockState(
            isEnabled: true,
            biometricEnabled: false,
            salt: salt,
            passwordHash: hash,
            iterations: 600_000,
            failedAttempts: 0,
            lockoutUntil: nil
        )
        
        try await storeState(state)
        cachedState = state
        
        logger.info("Passcode enabled successfully")
    }
    
    /// Enables biometric authentication
    public func enableBiometric() async throws {
        // Check if biometrics are available
        let context = LAContext()
        var error: NSError?
        let canEvaluate = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        
        if !canEvaluate {
            if let laError = error as? LAError {
                switch laError.code {
                case .biometryNotEnrolled:
                    throw AppLockError.biometricNotEnrolled
                case .biometryNotAvailable:
                    throw AppLockError.biometricNotAvailable
                default:
                    throw AppLockError.biometricNotAvailable
                }
            }
            throw AppLockError.biometricNotAvailable
        }
        
        // Get current state
        var state = try await getState()
        state.biometricEnabled = true
        state.isEnabled = true
        
        try await storeState(state)
        cachedState = state
        
        logger.info("Biometric enabled successfully")
    }
    
    /// Disables App Lock
    public func disable() async throws {
        let state = AppLockState()
        try await storeState(state)
        cachedState = state
        
        logger.info("App Lock disabled")
    }
    
    /// Verifies passcode or biometric
    public func verify(_ passcode: String? = nil) async throws -> Bool {
        // Check lockout
        var state = try await getState()
        
        if state.isLockedOut {
            let remaining = state.lockoutUntil!.timeIntervalSinceNow
            throw AppLockError.lockout(duration: remaining)
        }
        
        // If biometric is enabled and no passcode provided, use biometric
        if state.biometricEnabled && passcode == nil {
            return try await verifyBiometric()
        }
        
        // Otherwise verify passcode
        guard let pin = passcode else {
            throw AppLockError.invalidPasscode
        }
        
        // Verify the passcode
        guard let salt = state.salt, let storedHash = state.passwordHash else {
            throw AppLockError.disabled
        }
        
        let hash = try hashPasscode(pin, salt: salt)
        
        if hash == storedHash {
            // Reset failed attempts
            state.failedAttempts = 0
            state.lockoutUntil = nil
            try await storeState(state)
            cachedState = state
            
            logger.info("Verification successful")
            return true
        } else {
            // Increment failed attempts
            state.failedAttempts += 1
            
            if state.failedAttempts >= Self.maxFailedAttempts {
                state.lockoutUntil = Date().addingTimeInterval(Self.lockoutDuration)
                logger.warning("Account locked out due to \(state.failedAttempts) failed attempts")
            }
            
            try await storeState(state)
            cachedState = state
            
            throw AppLockError.invalidPasscode
        }
    }
    
    /// Checks if App Lock is enabled
    public func isEnabled() async -> Bool {
        do {
            let state = try await getState()
            return state.isEnabled
        } catch {
            return false
        }
    }
    
    /// Checks if biometric is available
    public func isBiometricAvailable() -> Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }
    
    /// Checks if biometric is enabled
    public func isBiometricEnabled() async -> Bool {
        do {
            let state = try await getState()
            return state.biometricEnabled
        } catch {
            return false
        }
    }
    
    // MARK: - Private Methods
    
    private func validatePasscode(_ passcode: String) throws {
        // Minimum length
        guard passcode.count >= 4 else {
            throw AppLockError.passcodeTooShort
        }
        
        // Complexity check
        let hasLetter = passcode.rangeOfCharacter(from: .letters) != nil
        let hasNumber = passcode.rangeOfCharacter(from: .decimalDigits) != nil
        let hasSpecial = passcode.rangeOfCharacter(from: CharacterSet.alphanumerics.inverted) != nil
        
        let complexityCount = [hasLetter, hasNumber, hasSpecial].filter { $0 }.count
        guard complexityCount >= 2 else {
            throw AppLockError.passcodeTooSimple
        }
    }
    
    private func generateSalt() throws -> Data {
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        
        guard status == errSecSuccess else {
            throw AppLockError.invalidPasscode
        }
        
        return Data(bytes)
    }
    
    private func hashPasscode(_ passcode: String, salt: Data) throws -> Data {
        guard let passcodeData = passcode.data(using: .utf8) else {
            throw AppLockError.invalidPasscode
        }
        
        var derivedKey = [UInt8](repeating: 0, count: 32)
        
        let result = passcodeData.withUnsafeBytes { passcodeBytes in
            salt.withUnsafeBytes { saltBytes in
                CCKeyDerivationPBKDF(
                    CCPBKDFAlgorithm(kCCPBKDF2),
                    passcodeBytes.baseAddress?.assumingMemoryBound(to: Int8.self),
                    passcodeData.count,
                    saltBytes.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    salt.count,
                    CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                    600_000,
                    &derivedKey,
                    derivedKey.count
                )
            }
        }
        
        guard result == kCCSuccess else {
            throw AppLockError.invalidPasscode
        }
        
        return Data(derivedKey)
    }
    
    private func verifyBiometric() async throws -> Bool {
        return try await withCheckedThrowingContinuation { continuation in
            let context = LAContext()
            context.localizedFallbackTitle = "Enter Passcode"
            
            context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: "Unlock CORE"
            ) { success, error in
                if success {
                    continuation.resume(returning: true)
                } else if let laError = error as? LAError {
                    switch laError.code {
                    case .userFallback:
                        continuation.resume(throwing: AppLockError.biometricFallback)
                    case .userCancel:
                        continuation.resume(throwing: AppLockError.biometricFailed)
                    default:
                        continuation.resume(throwing: AppLockError.biometricFailed)
                    }
                } else {
                    continuation.resume(throwing: AppLockError.biometricFailed)
                }
            }
        }
    }
    
    private func getState() async throws -> AppLockState {
        if let cached = cachedState {
            return cached
        }
        
        do {
            let data = try await keychainService.load(
                account: Self.appLockKeychainKey,
                service: KeychainService.defaultService
            )
            
            if let state = try? JSONDecoder().decode(AppLockState.self, from: data) {
                cachedState = state
                return state
            }
        } catch KeychainError.itemNotFound {
            // No state stored yet
        }
        
        return AppLockState()
    }
    
    private func storeState(_ state: AppLockState) async throws {
        let data = try JSONEncoder().encode(state)
        _ = try await keychainService.save(
            value: data,
            account: Self.appLockKeychainKey,
            service: KeychainService.defaultService
        )
    }
}

// MARK: - CommonCrypto Import

import CommonCrypto