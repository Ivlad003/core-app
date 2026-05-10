import Foundation
import SwiftData

// MARK: - Migration Plan

// Note: SwiftData 6 with Swift 6 has a simpler migration model
// For the initial schema, we use a direct configuration without custom migration
// Future migrations will use SchemaMigrationPlan as per §8.1

/// Migration coordinator for schema versioning
/// Currently handles v1 single-schema setup; migrations added in later versions
struct CoreMigrationPlan {
    /// The current schema version identifier
    static let currentVersion = Schema.Version(1, 0, 0)
    
    /// Creates a model container with the current schema
    static func createContainer() throws -> ModelContainer {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let coreDirectory = appSupport.appendingPathComponent("CORE", isDirectory: true)
        
        // Create directory if needed
        if !FileManager.default.fileExists(atPath: coreDirectory.path) {
            try FileManager.default.createDirectory(at: coreDirectory, withIntermediateDirectories: true)
        }
        
        let storeURL = coreDirectory.appendingPathComponent("store.sqlite")
        
        let schema = Schema([
            User.self,
            AISettings.self,
            AIProvider.self,
            Project.self,
            Source.self,
            Credential.self,
            Action.self,
            Dashboard.self,
            Card.self,
            GeneratedArtifact.self,
        ])
        
        let configuration = ModelConfiguration(
            schema: schema,
            url: storeURL,
            allowsSave: true
        )
        
        return try ModelContainer(for: schema, configurations: configuration)
    }
}