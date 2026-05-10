import Foundation
import SwiftData

// MARK: - Schema Versions

enum SchemaVersion: String, Codable, CaseIterable {
    case v1 = "v1"
}

@Model
public final class User {
    public var id: UUID
    public var displayName: String
    public var email: String?
    public var createdAt: Date
    public var keychainAccountRef: UUID?
    
    public init(
        id: UUID = UUID(),
        displayName: String,
        email: String? = nil,
        createdAt: Date = Date(),
        keychainAccountRef: UUID? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.email = email
        self.createdAt = createdAt
        self.keychainAccountRef = keychainAccountRef
    }
}

@Model
public final class AISettings {
    public var id: UUID
    public var parsingProviderId: UUID?
    public var testGenProviderId: UUID?
    public var createdAt: Date
    
    @Relationship(deleteRule: .cascade, inverse: \AIProvider.settings)
    public var providers: [AIProvider] = []
    
    public init(
        id: UUID = UUID(),
        parsingProviderId: UUID? = nil,
        testGenProviderId: UUID? = nil,
        createdAt: Date = Date(),
        providers: [AIProvider] = []
    ) {
        self.id = id
        self.parsingProviderId = parsingProviderId
        self.testGenProviderId = testGenProviderId
        self.createdAt = createdAt
        self.providers = providers
    }
}

@Model
public final class AIProvider {
    public var id: UUID
    public var kind: String
    public var keychainKeyRef: UUID?
    public var baseUrl: String?
    public var selectedModel: String?
    public var monthlyBudgetUsd: Double?
    public var createdAt: Date
    
    public var settings: AISettings?
    
    public init(
        id: UUID = UUID(),
        kind: String,
        keychainKeyRef: UUID? = nil,
        baseUrl: String? = nil,
        selectedModel: String? = nil,
        monthlyBudgetUsd: Double? = nil,
        createdAt: Date = Date(),
        settings: AISettings? = nil
    ) {
        self.id = id
        self.kind = kind
        self.keychainKeyRef = keychainKeyRef
        self.baseUrl = baseUrl
        self.selectedModel = selectedModel
        self.monthlyBudgetUsd = monthlyBudgetUsd
        self.createdAt = createdAt
        self.settings = settings
    }
    
    // MARK: - AIProvider kinds
    static public let kindOpenAI = "openai"
    static public let kindAnthropic = "anthropic"
    static public let kindOllama = "ollama"
    static public let kindCustom = "custom"
}

@Model
public final class Project {
    public var id: UUID
    public var name: String
    public var createdAt: Date
    public var archivedAt: Date?
    public var deletedAt: Date?
    
    @Relationship(deleteRule: .cascade, inverse: \Source.project)
    public var sources: [Source] = []
    
    @Relationship(deleteRule: .cascade, inverse: \Dashboard.project)
    public var dashboards: [Dashboard] = []
    
    @Relationship(deleteRule: .cascade, inverse: \GeneratedArtifact.project)
    public var artifacts: [GeneratedArtifact] = []
    
    public init(
        id: UUID = UUID(),
        name: String,
        createdAt: Date = Date(),
        archivedAt: Date? = nil,
        deletedAt: Date? = nil,
        sources: [Source] = [],
        dashboards: [Dashboard] = [],
        artifacts: [GeneratedArtifact] = []
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.archivedAt = archivedAt
        self.deletedAt = deletedAt
        self.sources = sources
        self.dashboards = dashboards
        self.artifacts = artifacts
    }
    
    public var isArchived: Bool { archivedAt != nil }
    public var isDeleted: Bool { deletedAt != nil }
}

@Model
public final class Source {
    public var id: UUID
    public var kind: String
    public var baseUrl: String
    public var rawInput: String
    public var parsedPayload: Data?
    public var authScheme: Data?
    public var lastRefreshedAt: Date?
    public var createdAt: Date
    public var deletedAt: Date?
    public var logPayloads: Bool
    public var autoRefreshEnabled: Bool
    public var rateLimitOverride: Data?
    
    public var project: Project?
    
    @Relationship(deleteRule: .cascade, inverse: \Credential.source)
    public var credentials: [Credential] = []
    
    @Relationship(deleteRule: .cascade, inverse: \Action.source)
    public var actions: [Action] = []
    
    public init(
        id: UUID = UUID(),
        kind: String,
        baseUrl: String,
        rawInput: String = "",
        parsedPayload: Data? = nil,
        authScheme: Data? = nil,
        lastRefreshedAt: Date? = nil,
        createdAt: Date = Date(),
        deletedAt: Date? = nil,
        logPayloads: Bool = false,
        autoRefreshEnabled: Bool = false,
        rateLimitOverride: Data? = nil,
        project: Project? = nil,
        credentials: [Credential] = [],
        actions: [Action] = []
    ) {
        self.id = id
        self.kind = kind
        self.baseUrl = baseUrl
        self.rawInput = rawInput
        self.parsedPayload = parsedPayload
        self.authScheme = authScheme
        self.lastRefreshedAt = lastRefreshedAt
        self.createdAt = createdAt
        self.deletedAt = deletedAt
        self.logPayloads = logPayloads
        self.autoRefreshEnabled = autoRefreshEnabled
        self.rateLimitOverride = rateLimitOverride
        self.project = project
        self.credentials = credentials
        self.actions = actions
    }
    
    // MARK: - Source kinds
    static public let kindOpenAPI = "openapi"
    static public let kindPostman = "postman"
    static public let kindTextDoc = "text_doc"
    
    public var isDeleted: Bool { deletedAt != nil }
}

@Model
public final class Credential {
    public var id: UUID
    public var name: String
    public var scheme: String  // AuthScheme raw value
    public var keychainRef: UUID?
    
    // API Key fields
    public var apiKey: String?
    public var headerName: String?
    public var queryParamName: String?
    
    // Basic auth fields
    public var username: String?
    public var password: String?
    
    // Bearer auth fields
    public var bearerToken: String?
    
    // Custom headers stored as JSON
    public var customHeadersData: Data?
    
    // OAuth fields
    public var oauthConfigData: Data?
    
    // Auth hint from docs
    public var authHint: String?
    
    // Timestamps
    public var createdAt: Date
    public var lastUsedAt: Date?
    public var lastRotatedAt: Date?
    public var lastFailedAt: Date?
    public var lastFailureReason: String?
    
    // Status
    public var _authStatus: String?
    
    public var source: Source?
    public var sourceId: UUID?
    
    public init(
        id: UUID = UUID(),
        name: String,
        scheme: String = "none",
        keychainRef: UUID? = nil,
        apiKey: String? = nil,
        headerName: String? = nil,
        queryParamName: String? = nil,
        username: String? = nil,
        password: String? = nil,
        bearerToken: String? = nil,
        customHeaders: [CustomHeaderStruct]? = nil,
        authHint: String? = nil,
        createdAt: Date = Date(),
        lastUsedAt: Date? = nil,
        lastRotatedAt: Date? = nil,
        lastFailedAt: Date? = nil,
        lastFailureReason: String? = nil,
        source: Source? = nil,
        sourceId: UUID? = nil
    ) {
        self.id = id
        self.name = name
        self.scheme = scheme
        self.keychainRef = keychainRef
        self.apiKey = apiKey
        self.headerName = headerName
        self.queryParamName = queryParamName
        self.username = username
        self.password = password
        self.bearerToken = bearerToken
        if let headers = customHeaders,
           let data = try? JSONEncoder().encode(headers) {
            self.customHeadersData = data
        }
        self.authHint = authHint
        self.createdAt = createdAt
        self.lastUsedAt = lastUsedAt
        self.lastRotatedAt = lastRotatedAt
        self.lastFailedAt = lastFailedAt
        self.lastFailureReason = lastFailureReason
        self.source = source
        self.sourceId = sourceId
    }
    
    // MARK: - Custom Header Struct (local copy to avoid import issues)
    
    public struct CustomHeaderStruct: Codable, Sendable, Identifiable, Hashable {
        public let id: UUID
        public var name: String
        public var value: String
        
        public init(id: UUID = UUID(), name: String, value: String) {
            self.id = id
            self.name = name
            self.value = value
        }
    }
    
    // MARK: - Computed Properties
    
    public var customHeaders: [CustomHeaderStruct]? {
        get {
            guard let data = customHeadersData else { return nil }
            return try? JSONDecoder().decode([CustomHeaderStruct].self, from: data)
        }
        set {
            customHeadersData = try? JSONEncoder().encode(newValue)
        }
    }
    
    public var authStatus: AuthStatus {
        get { AuthStatus(rawValue: _authStatus ?? "") ?? .active }
        set { _authStatus = newValue.rawValue }
    }
    
    // MARK: - Auth Status
    
    public enum AuthStatus: String, Codable, CaseIterable {
        case active
        case expired
        case revoked
        case pending
    }
}

@Model
public final class Action {
    public var id: UUID
    public var operationId: String?
    public var method: String
    public var path: String
    public var summary: String?
    public var requestSchema: Data?
    public var responseSchema: Data?
    public var origin: String
    public var isSelected: Bool
    public var isDeprecated: Bool
    public var deprecatedAt: Date?
    public var createdAt: Date
    
    public var source: Source?
    
    @Relationship(deleteRule: .cascade, inverse: \Card.action)
    public var cards: [Card] = []
    
    @Relationship(deleteRule: .nullify)
    public var artifacts: [GeneratedArtifact] = []
    
    public init(
        id: UUID = UUID(),
        operationId: String? = nil,
        method: String,
        path: String,
        summary: String? = nil,
        requestSchema: Data? = nil,
        responseSchema: Data? = nil,
        origin: String,
        isSelected: Bool = false,
        isDeprecated: Bool = false,
        deprecatedAt: Date? = nil,
        createdAt: Date = Date(),
        source: Source? = nil,
        cards: [Card] = [],
        artifacts: [GeneratedArtifact] = []
    ) {
        self.id = id
        self.operationId = operationId
        self.method = method
        self.path = path
        self.summary = summary
        self.requestSchema = requestSchema
        self.responseSchema = responseSchema
        self.origin = origin
        self.isSelected = isSelected
        self.isDeprecated = isDeprecated
        self.deprecatedAt = deprecatedAt
        self.createdAt = createdAt
        self.source = source
        self.cards = cards
        self.artifacts = artifacts
    }
    
    // MARK: - Action origins
    static let originOpenAPI = "openapi"
    static let originPostman = "postman"
    static let originLLMExtracted = "llm_extracted"
    static let originManual = "manual"
}

@Model
public final class Dashboard {
    public var id: UUID
    public var name: String
    public var layout: Data?
    public var createdAt: Date
    
    public var project: Project?
    
    @Relationship(deleteRule: .cascade, inverse: \Card.dashboard)
    public var cards: [Card] = []
    
    public init(
        id: UUID = UUID(),
        name: String,
        layout: Data? = nil,
        createdAt: Date = Date(),
        project: Project? = nil,
        cards: [Card] = []
    ) {
        self.id = id
        self.name = name
        self.layout = layout
        self.createdAt = createdAt
        self.project = project
        self.cards = cards
    }
}

@Model
public final class Card {
    public var id: UUID
    public var displayName: String?
    public var position: Data?
    public var defaultValues: Data?
    public var isOrphan: Bool
    public var orphanState: String?
    public var createdAt: Date
    
    public var dashboard: Dashboard?
    public var action: Action?
    
    public init(
        id: UUID = UUID(),
        displayName: String? = nil,
        position: Data? = nil,
        defaultValues: Data? = nil,
        isOrphan: Bool = false,
        orphanState: String? = nil,
        createdAt: Date = Date(),
        dashboard: Dashboard? = nil,
        action: Action? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.position = position
        self.defaultValues = defaultValues
        self.isOrphan = isOrphan
        self.orphanState = orphanState
        self.createdAt = createdAt
        self.dashboard = dashboard
        self.action = action
    }
    
    // MARK: - Orphan states
    static let orphanStateActive = "active"
    static let orphanStateDeprecated = "deprecated"
}

@Model
public final class GeneratedArtifact {
    public var id: UUID
    public var kind: String
    public var content: String
    public var isStale: Bool
    public var createdAt: Date
    public var regeneratedAt: Date?
    
    public var project: Project?
    
    @Relationship(deleteRule: .nullify)
    public var actions: [Action] = []
    
    public init(
        id: UUID = UUID(),
        kind: String,
        content: String,
        isStale: Bool = false,
        createdAt: Date = Date(),
        regeneratedAt: Date? = nil,
        project: Project? = nil,
        actions: [Action] = []
    ) {
        self.id = id
        self.kind = kind
        self.content = content
        self.isStale = isStale
        self.createdAt = createdAt
        self.regeneratedAt = regeneratedAt
        self.project = project
        self.actions = actions
    }
    
    // MARK: - Artifact kinds
    static public let kindCurlTest = "curl_test"
    static public let kindPipelineSh = "pipeline_sh"
    static public let kindPipelineJson = "pipeline_json"
}