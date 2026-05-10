import SwiftUI
import SwiftData
import CORECore

/// AI Provider settings view with forms for configuring providers
struct AIProviderSettingsView: View {
    @Query private var providers: [AIProvider]
    @State private var selectedProviderId: UUID?
    @State private var showingEmptyState = true
    
    var body: some View {
        VStack(spacing: 0) {
            if providers.isEmpty {
                NoProvidersEmptyState()
            } else {
                HSplitView {
                    // Provider list
                    List(selection: $selectedProviderId) {
                        ForEach(providers) { provider in
                            ProviderListRow(
                                provider: provider,
                                isSelected: selectedProviderId == provider.id
                            )
                            .tag(provider.id)
                        }
                    }
                    .frame(minWidth: 200)
                    .listStyle(.sidebar)
                    
                    // Provider detail
                    if let selectedId = selectedProviderId,
                       let provider = providers.first(where: { $0.id == selectedId }) {
                        ProviderDetailView(provider: provider)
                            .frame(minWidth: 400)
                    } else {
                        ContentUnavailableView(
                            "Select a Provider",
                            systemImage: "cpu",
                            description: Text("Choose a provider from the list to configure")
                        )
                        .frame(minWidth: 400)
                    }
                }
            }
        }
        .onAppear {
            if let firstProvider = providers.first {
                selectedProviderId = firstProvider.id
            }
        }
    }
}

// MARK: - No Providers Empty State

struct NoProvidersEmptyState: View {
    @State private var showingAddProvider = false
    
    var body: some View {
        VStack(spacing: 16) {
            ContentUnavailableView {
                Label("No AI Providers", systemImage: "cpu")
            } description: {
                Text("Configure an AI provider to enable LLM extraction and test generation features.")
            } actions: {
                Button("Add Provider") {
                    showingAddProvider = true
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .sheet(isPresented: $showingAddProvider) {
            AddAIProviderSheetView()
        }
    }
}

// MARK: - Provider List Row

struct ProviderListRow: View {
    let provider: AIProvider
    let isSelected: Bool
    
    var body: some View {
        HStack {
            Image(systemName: providerIcon(for: provider.kind))
                .foregroundStyle(.blue)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(provider.kind.capitalized)
                    .font(.headline)
                
                if provider.baseUrl != nil {
                    Text("Configured")
                        .font(.caption)
                        .foregroundStyle(.green)
                } else {
                    Text("Not configured")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            Spacer()
            
            if provider.selectedModel != nil {
                Text(provider.selectedModel!)
                    .font(.caption)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.blue.opacity(0.2))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
        }
        .padding(.vertical, 4)
    }
    
    private func providerIcon(for kind: String) -> String {
        switch kind {
        case "openai": return "brain"
        case "anthropic": return "brain.head.profile"
        case "ollama": return "desktopcomputer"
        default: return "cpu"
        }
    }
}

// MARK: - Provider Detail View

struct ProviderDetailView: View {
    let provider: AIProvider
    
    @Environment(\.modelContext) private var modelContext
    @State private var isEditing = false
    @State private var apiKey = ""
    @State private var baseUrl: String
    @State private var selectedModel: String
    @State private var monthlyBudget: String
    @State private var showingSaveError = false
    @State private var errorMessage = ""
    
    @State private var showingTestConnection = false
    
    init(provider: AIProvider) {
        self.provider = provider
        _baseUrl = State(initialValue: provider.baseUrl ?? "")
        _selectedModel = State(initialValue: provider.selectedModel ?? "")
        _monthlyBudget = State(initialValue: provider.monthlyBudgetUsd.map { String($0) } ?? "")
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                HStack {
                    Text(provider.kind.capitalized)
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Spacer()
                    
                    if !isEditing {
                        Button("Edit") {
                            isEditing = true
                        }
                    }
                }
                
                // API Key section
                VStack(alignment: .leading, spacing: 8) {
                    Text("API Key")
                        .font(.headline)
                    
                    if isEditing {
                        SecureField("Enter API key", text: $apiKey)
                            .textFieldStyle(.roundedBorder)
                    } else {
                        HStack {
                            Text("••••••••\(maskedKeySuffix)")
                                .foregroundStyle(.secondary)
                                .font(.system(.body, design: .monospaced))
                            
                            Spacer()
                            
                            Button("Edit Key") {
                                isEditing = true
                            }
                        }
                    }
                }
                
                // Base URL section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Base URL")
                        .font(.headline)
                    
                    TextField("https://api.example.com/v1", text: $baseUrl)
                        .textFieldStyle(.roundedBorder)
                        .disabled(!isEditing)
                    
                    Text("Leave empty to use default for \(provider.kind.capitalized)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                // Model section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Model")
                        .font(.headline)
                    
                    TextField("e.g., gpt-4o, claude-3-5-sonnet", text: $selectedModel)
                        .textFieldStyle(.roundedBorder)
                        .disabled(!isEditing)
                }
                
                // Budget section
                VStack(alignment: .leading, spacing: 8) {
                    Text("Monthly Budget (USD)")
                        .font(.headline)
                    
                    HStack {
                        BudgetTextField(text: $monthlyBudget, isEnabled: isEditing)
                        
                        Text("$/month")
                            .foregroundStyle(.secondary)
                    }
                    
                    Text("Set a budget to receive warnings when spending exceeds this amount")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Divider()
                
                // Test connection
                Button {
                    showingTestConnection = true
                } label: {
                    Label("Test Connection", systemImage: "antenna.radiowaves.left.and.right")
                }
                .buttonStyle(.bordered)
                
                Spacer()
            }
            .padding()
        }
        .toolbar {
            if isEditing {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button("Cancel") {
                        isEditing = false
                    }
                    
                    Button("Save") {
                        saveProvider()
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .alert("Error", isPresented: $showingSaveError) {
            Button("OK") {}
        } message: {
            Text(errorMessage)
        }
        .sheet(isPresented: $showingTestConnection) {
            TestConnectionSheet(provider: provider)
        }
    }
    
    private var maskedKeySuffix: String {
        // Return last 4 chars of the key reference if available
        return "••••"
    }
    
    private func saveProvider() {
        // Update provider
        provider.baseUrl = baseUrl.isEmpty ? nil : baseUrl
        provider.selectedModel = selectedModel.isEmpty ? nil : selectedModel
        provider.monthlyBudgetUsd = Double(monthlyBudget)
        
        // Save API key to Keychain if provided
        if !apiKey.isEmpty {
            Task {
                do {
                    let keychainService = KeychainService()
                    _ = try await keychainService.saveString(
                        apiKey,
                        account: "provider-\(provider.id.uuidString)"
                    )
                    await MainActor.run {
                        try? modelContext.save()
                        isEditing = false
                    }
                } catch {
                    await MainActor.run {
                        errorMessage = "Failed to save API key: \(error.localizedDescription)"
                        showingSaveError = true
                    }
                }
            }
        } else {
            try? modelContext.save()
            isEditing = false
        }
    }
}

// MARK: - Test Connection Sheet

struct TestConnectionSheet: View {
    let providerKind: String
    let providerBaseUrl: String?
    let providerModel: String?
    let providerKeychainRef: UUID?
    
    @Environment(\.dismiss) private var dismiss
    @State private var isTesting = false
    @State private var result: ConnectionResult?
    
    init(provider: AIProvider) {
        self.providerKind = provider.kind
        self.providerBaseUrl = provider.baseUrl
        self.providerModel = provider.selectedModel
        self.providerKeychainRef = provider.keychainKeyRef
    }
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Test Connection")
                .font(.title2)
                .fontWeight(.bold)
            
            if isTesting {
                ProgressView("Testing connection...")
                    .padding()
            } else if let result = result {
                VStack(spacing: 16) {
                    if result.success {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 60))
                            .foregroundStyle(.green)
                        
                        Text("Connection Successful!")
                            .font(.headline)
                        
                        Text("Latency: \(result.latencyMs)ms")
                            .foregroundStyle(.secondary)
                        
                        if !result.models.isEmpty {
                            VStack(alignment: .leading) {
                                Text("Available models:")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                
                                ForEach(result.models, id: \.self) { model in
                                    Text("• \(model)")
                                        .font(.caption)
                                }
                            }
                        }
                    } else {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 60))
                            .foregroundStyle(.red)
                        
                        Text("Connection Failed")
                            .font(.headline)
                        
                        if let error = result.error {
                            Text(error)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
            } else {
                Button("Start Test") {
                    testConnection()
                }
                .buttonStyle(.borderedProminent)
            }
            
            Button("Close") {
                dismiss()
            }
        }
        .frame(width: 300, height: 250)
        .padding()
        .onAppear {
            testConnection()
        }
    }
    
    private func testConnection() {
        isTesting = true
        
        Task {
            // Create a temporary provider for testing
            let tempProvider = AIProvider(kind: providerKind, baseUrl: providerBaseUrl, selectedModel: providerModel)
            if let keychainRef = providerKeychainRef {
                tempProvider.keychainKeyRef = keychainRef
            }
            
            guard let client = await AIProviderManager.shared.client(for: tempProvider) else {
                await MainActor.run {
                    result = ConnectionResult(success: false, error: "Provider not configured")
                    isTesting = false
                }
                return
            }
            
            do {
                let testResult = try await client.testConnection()
                await MainActor.run {
                    result = testResult
                    isTesting = false
                }
            } catch {
                await MainActor.run {
                    result = ConnectionResult(success: false, error: error.localizedDescription)
                    isTesting = false
                }
            }
        }
    }
}

// MARK: - Budget TextField

struct BudgetTextField: View {
    @Binding var text: String
    var isEnabled: Bool
    
    var body: some View {
        TextField("No limit", text: $text)
            .textFieldStyle(.roundedBorder)
            .disabled(!isEnabled)
    }
}

struct PerFeatureOverrideView: View {
    @Query private var providers: [AIProvider]
    @State private var parsingProvider: AIProvider?
    @State private var testGenProvider: AIProvider?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Per-Feature Provider Override")
                .font(.headline)
            
            HStack {
                Text("Parsing:")
                Picker("Parsing Provider", selection: $parsingProvider) {
                    Text("Default").tag(nil as AIProvider?)
                    ForEach(providers) { provider in
                        Text(provider.kind.capitalized).tag(provider as AIProvider?)
                    }
                }
            }
            
            HStack {
                Text("Test Generation:")
                Picker("Test Gen Provider", selection: $testGenProvider) {
                    Text("Default").tag(nil as AIProvider?)
                    ForEach(providers) { provider in
                        Text(provider.kind.capitalized).tag(provider as AIProvider?)
                    }
                }
            }
        }
        .padding()
    }
}

#Preview {
    AIProviderSettingsView()
        .modelContainer(for: AIProvider.self, inMemory: true)
}