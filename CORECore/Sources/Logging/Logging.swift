import Foundation
import OSLog

// MARK: - Subsystem Identifiers

/// Subsystem identifier for all CORE logs
private let subsystem = "com.core.app"

// MARK: - Subsystem Loggers

/// Parser logger for import and parsing operations
public let parserLogger = Logger(subsystem: subsystem, category: "parser")

/// Extractor logger for LLM extraction operations
public let extractorLogger = Logger(subsystem: subsystem, category: "extractor")

/// Auth logger for authentication operations
public let authLogger = Logger(subsystem: subsystem, category: "auth")

/// Execution logger for API execution operations
public let executionLogger = Logger(subsystem: subsystem, category: "execution")

/// Audit logger for audit trail events
public let auditLogger = Logger(subsystem: subsystem, category: "audit")

/// UI logger for user interface events
public let uiLogger = Logger(subsystem: subsystem, category: "ui")

// MARK: - Logger Factory

/// Factory for creating subsystem-specific loggers
public enum CoreLogger {
    /// Available logger subsystems
    public enum Subsystem: String, CaseIterable {
        case parser
        case extractor
        case auth
        case execution
        case audit
        case ui
        case general
        
        var displayName: String { rawValue }
    }
    
    /// Creates a logger for the given subsystem
    public static func logger(for subsystem: Subsystem) -> Logger {
        return Logger(subsystem: subsystem.rawValue, category: subsystem.rawValue)
    }
    
    /// All subsystem loggers
    public static var allLoggers: [Logger] {
        Subsystem.allCases.map { logger(for: $0) }
    }
}

// MARK: - Audit Log Entry

/// Represents an audit event that can be written to both OSLog and AuditStore
public struct AuditLogEntry {
    public let id: UUID
    public let timestamp: Date
    public let category: String
    public let message: String
    public let metadata: [String: String]
    
    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        category: String,
        message: String,
        metadata: [String: String] = [:]
    ) {
        self.id = id
        self.timestamp = timestamp
        self.category = category
        self.message = message
        self.metadata = metadata
    }
    
    /// Creates a string representation suitable for logging
    var logString: String {
        var result = "[\(category.uppercased())] \(message)"
        if !metadata.isEmpty {
            let metaString = metadata.map { "\($0.key)=\($0.value)" }.joined(separator: ", ")
            result += " | \(metaString)"
        }
        return result
    }
}

// MARK: - Audit Logger Extension

public extension Logger {
    /// Writes an audit event to both OSLog and the audit trail
    /// - Parameters:
    ///   - message: The audit message
    ///   - metadata: Additional context for the audit trail
    ///   - level: Log level for OSLog
    func audit(
        _ message: String,
        metadata: [String: String] = [:],
        level: OSLogEntryLog.Level = .info
    ) {
        // Write to OSLog based on level
        switch level {
        case .debug:
            self.debug("\(message)")
        case .info:
            self.info("\(message)")
        case .error:
            self.error("\(message)")
        case .fault:
            self.fault("\(message)")
        default:
            self.log("\(message)")
        }
        
        // Create audit entry for potential storage (handled by AuditStore in §09-01)
        // The category is passed separately for audit trail purposes
        let entry = AuditLogEntry(
            category: "audit",
            message: message,
            metadata: metadata
        )
        
        // In MVP, audit entries are logged to the console
        // Full storage is implemented in §09-01
        print(entry.logString)
    }
    
    /// Logs with automatic secret redaction for the message
    func redactAndLog(_ message: String, level: OSLogEntryLog.Level = .info) {
        let redactedMessage = message.redactSecrets()
        
        switch level {
        case .debug:
            self.debug("\(redactedMessage)")
        case .info:
            self.info("\(redactedMessage)")
        case .error:
            self.error("\(redactedMessage)")
        case .fault:
            self.fault("\(redactedMessage)")
        default:
            self.log("\(redactedMessage)")
        }
    }
}

// MARK: - Convenience Extensions

public extension Logger {
    /// Logs a success event
    func success(_ message: String) {
        self.info("✓ \(message)")
    }
    
    /// Logs a start event
    func started(_ operation: String) {
        self.info("▶ \(operation)")
    }
    
    /// Logs a completion event
    func completed(_ operation: String, duration: TimeInterval? = nil) {
        if let duration = duration {
            self.info("✓ \(operation) [\(String(format: "%.2f", duration * 1000))ms]")
        } else {
            self.info("✓ \(operation)")
        }
    }
    
    /// Logs a failure event
    func failed(_ operation: String, error: (any Error)? = nil) {
        if let error = error {
            self.error("✗ \(operation): \(error.localizedDescription)")
        } else {
            self.error("✗ \(operation)")
        }
    }
}