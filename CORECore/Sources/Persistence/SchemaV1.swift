import Foundation
import SwiftData

// MARK: - Schema V1

struct SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var modelVersionName: String { "v1" }
    
    static var models: [any PersistentModel.Type] { [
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
    ] }
}