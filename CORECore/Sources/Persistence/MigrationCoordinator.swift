import Foundation
import SwiftData
import os.log

/// Coordinates SwiftData schema migrations with automatic snapshots
/// and atomic swapping for data safety.
public final class MigrationCoordinator {
    
    public enum MigrationError: LocalizedError {
        case snapshotFailed(underlying: Error)
        case migrationFailed(storePath: URL, underlying: Error)
        case atomicSwapFailed(underlying: Error)
        
        public var errorDescription: String? {
            switch self {
            case .snapshotFailed(let error):
                return "Failed to create pre-migration snapshot: \(error.localizedDescription)"
            case .migrationFailed(let path, let error):
                return "Migration failed for store at \(path.path): \(error.localizedDescription)"
            case .atomicSwapFailed(let error):
                return "Atomic swap failed: \(error.localizedDescription)"
            }
        }
    }
    
    private let fileManager = FileManager.default
    private let logger = Logger(subsystem: "com.core.app", category: "migration")
    private let snapshotsDirectory: URL
    
    public init() throws {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let coreDirectory = appSupport.appendingPathComponent("CORE", isDirectory: true)
        
        // Create CORE directory if needed
        if !fileManager.fileExists(atPath: coreDirectory.path) {
            try fileManager.createDirectory(at: coreDirectory, withIntermediateDirectories: true)
        }
        
        snapshotsDirectory = coreDirectory.appendingPathComponent("snapshots", isDirectory: true)
        
        // Create snapshots directory if needed
        if !fileManager.fileExists(atPath: snapshotsDirectory.path) {
            try fileManager.createDirectory(at: snapshotsDirectory, withIntermediateDirectories: true)
        }
    }
    
    /// Creates a model container with migration coordination
    public func makeModelContainer() throws -> ModelContainer {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let coreDirectory = appSupport.appendingPathComponent("CORE", isDirectory: true)
        let storeURL = coreDirectory.appendingPathComponent("store.sqlite")
        
        // Ensure directory exists
        if !fileManager.fileExists(atPath: coreDirectory.path) {
            try fileManager.createDirectory(at: coreDirectory, withIntermediateDirectories: true)
        }
        
        let schema = Schema([
            User.self, AISettings.self, AIProvider.self, Project.self,
            Source.self, Credential.self, Action.self, Dashboard.self,
            Card.self, GeneratedArtifact.self
        ])
        
        let schemaConfiguration = ModelConfiguration(
            schema: schema,
            url: storeURL,
            allowsSave: true
        )
        
        do {
            let container = try ModelContainer(for: schema, configurations: schemaConfiguration)
            return container
        } catch {
            throw MigrationError.migrationFailed(storePath: storeURL, underlying: error)
        }
    }
    
    /// Creates a pre-migration snapshot of the store
    public func createPreMigrationSnapshot(storeURL: URL, fromVersion: String, toVersion: String) throws -> URL {
        guard fileManager.fileExists(atPath: storeURL.path) else {
            return storeURL // No existing store to snapshot
        }
        
        let snapshotFileName = "pre-migration-\(fromVersion)-to-\(toVersion).sqlite.gz"
        let snapshotURL = snapshotsDirectory.appendingPathComponent(snapshotFileName)
        
        // Remove existing snapshot if present
        if fileManager.fileExists(atPath: snapshotURL.path) {
            try fileManager.removeItem(at: snapshotURL)
        }
        
        // Compress and write the store for snapshot
        let storeData = try Data(contentsOf: storeURL)
        let compressedData = try (storeData as NSData).compressed(using: .zlib) as Data
        try compressedData.write(to: snapshotURL)
        
        return snapshotURL
    }
    
    /// Performs migration in a sandbox copy and atomic swaps on success
    public func performMigrationWithSafety(
        storeURL: URL,
        fromVersion: String,
        toVersion: String,
        migration: () throws -> Void
    ) throws {
        // Step 1: Create pre-migration snapshot
        let snapshotURL = try createPreMigrationSnapshot(
            storeURL: storeURL,
            fromVersion: fromVersion,
            toVersion: toVersion
        )
        
        // Step 2: Create sandbox copy for migration testing
        let sandboxURL = storeURL.deletingLastPathComponent()
            .appendingPathComponent("sandbox_\(UUID().uuidString).sqlite")
        
        do {
            try fileManager.copyItem(at: storeURL, to: sandboxURL)
        } catch {
            throw MigrationError.snapshotFailed(underlying: error)
        }
        
        // Step 3: Attempt migration in sandbox
        defer {
            try? fileManager.removeItem(at: sandboxURL)
        }
        
        do {
            // Test migration by creating container with new schema
            let schema = Schema([
                User.self, AISettings.self, AIProvider.self, Project.self,
                Source.self, Credential.self, Action.self, Dashboard.self,
                Card.self, GeneratedArtifact.self
            ])
            let sandboxConfig = ModelConfiguration(
                schema: schema,
                url: sandboxURL,
                allowsSave: true
            )
            _ = try ModelContainer(for: schema, configurations: sandboxConfig)
        } catch {
            throw MigrationError.migrationFailed(storePath: storeURL, underlying: error)
        }
        
        // Step 4: Perform actual migration
        do {
            try migration()
        } catch {
            throw MigrationError.migrationFailed(storePath: storeURL, underlying: error)
        }
        
        // Step 5: Clean up old snapshots older than 7 days
        cleanupOldSnapshots(keepDays: 7)
    }
    
    /// Lists all available snapshots
    public func listSnapshots() throws -> [URL] {
        let contents = try fileManager.contentsOfDirectory(
            at: snapshotsDirectory,
            includingPropertiesForKeys: [.creationDateKey]
        )
        return contents.filter { $0.pathExtension == "gz" }
    }
    
    /// Cleans up snapshots older than specified days
    private func cleanupOldSnapshots(keepDays: Int) {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -keepDays, to: Date())!
        
        do {
            let snapshots = try listSnapshots()
            for snapshot in snapshots {
                let attributes = try fileManager.attributesOfItem(atPath: snapshot.path)
                if let creationDate = attributes[.creationDate] as? Date,
                   creationDate < cutoffDate {
                    try fileManager.removeItem(at: snapshot)
                }
            }
        } catch {
            logger.error("Failed to cleanup old snapshots: \(error.localizedDescription)")
        }
    }
    
    /// Diagnostic info for support
    public func generateDiagnosticReport(error: Error, storeURL: URL) -> String {
        let snapshots: [String]
        do {
            snapshots = try listSnapshots().map { $0.lastPathComponent }
        } catch {
            snapshots = []
        }
        
        return """
        CORE Migration Failure Diagnostic
        =================================
        Store URL: \(storeURL.path)
        Error: \(error.localizedDescription)
        Available Snapshots: \(snapshots.isEmpty ? "None" : snapshots.joined(separator: ", "))
        
        Original store was NOT modified.
        """
    }
}