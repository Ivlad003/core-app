import SwiftUI
import CORECore
import SwiftData

// MARK: - Credential Editor Sheet

struct CredentialEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    let credential: Credential?
    let source: Source?
    let onSave: (Credential) -> Void
    
    @State private var name: String = ""
    @State private var scheme: AuthScheme = .none
    @State private var apiKey: String = ""
    @State private var headerName: String = "X-API-Key"
    @State private var queryParamName: String = "api_key"
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var bearerToken: String = ""
    @State private var customHeaders: [Credential.CustomHeaderStruct] = []
    @State private var authHint: String = ""
    @State private var isEditing = false
    @State private var showDeleteConfirmation = false
    @State private var showingError = false
    @State private var errorMessage = ""
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerView
            
            Divider()
            
            // Form
            Form {
                // Basic info
                Section {
                    TextField("Name", text: $name)
                    
                    Picker("Authentication Type", selection: $scheme) {
                        ForEach(AuthScheme.allCases, id: \.self) { type in
                            Text(type.displayName).tag(type)
                        }
                    }
                    .onChange(of: scheme) { _, newValue in
                        configureDefaultsForScheme(newValue)
                    }
                } header: {
                    Text("General")
                }
                
                // Scheme-specific fields
                schemeFields
                
                // Auth hint
                Section {
                    TextField("Hint from documentation", text: $authHint, axis: .vertical)
                        .lineLimit(2...4)
                } header: {
                    Text("Documentation Hint")
                } footer: {
                    Text("Extract the auth type hint from the API docs to help detect the correct auth scheme")
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            
            Divider()
            
            // Footer
            footerView
        }
        .frame(width: 450, height: 500)
        .onAppear {
            if let credential = credential {
                loadCredential(credential)
            }
        }
        .alert("Error", isPresented: $showingError) {
            Button("OK") { }
        } message: {
            Text(errorMessage)
        }
        .confirmationDialog("Delete Credential?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                deleteCredential()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This action cannot be undone.")
        }
    }
    
    // MARK: - Header
    
    private var headerView: some View {
        HStack {
            Text(credential == nil ? "Add Credential" : "Edit Credential")
                .font(.title2)
                .fontWeight(.semibold)
            
            Spacer()
            
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding()
    }
    
    // MARK: - Scheme Fields
    
    @ViewBuilder
    private var schemeFields: some View {
        switch scheme {
        case .none:
            Section {
                Text("No authentication required")
                    .foregroundStyle(.secondary)
            }
            
        case .apiKeyHeader:
            Section {
                SecureField("API Key", text: $apiKey)
                    .textContentType(.password)
                
                TextField("Header Name", text: $headerName)
                    
            } header: {
                Text("API Key (Header)")
            } footer: {
                Text("Common header names: X-API-Key, Api-Key, Authorization")
            }
            
        case .apiKeyQuery:
            Section {
                SecureField("API Key", text: $apiKey)
                    .textContentType(.password)
                
                TextField("Query Parameter Name", text: $queryParamName)
                    
            } header: {
                Text("API Key (Query)")
            } footer: {
                Text("The API key will be appended to the URL as a query parameter")
            }
            
        case .basic:
            Section {
                TextField("Username", text: $username)
                    .textContentType(.username)
                    
                
                SecureField("Password", text: $password)
                    .textContentType(.password)
            } header: {
                Text("Basic Auth")
            }
            
        case .bearer:
            Section {
                SecureField("Bearer Token", text: $bearerToken)
                    .textContentType(.password)
            } header: {
                Text("Bearer Token")
            } footer: {
                Text("Enter the OAuth2 access token or JWT")
            }
            
        case .custom:
            Section {
                ForEach($customHeaders) { $header in
                    HStack {
                        TextField("Header Name", text: $header.name)
                            
                        
                        SecureField("Value", text: $header.value)
                            .textContentType(.password)
                        
                        Button {
                            customHeaders.removeAll { $0.id == header.id }
                        } label: {
                            Image(systemName: "minus.circle.fill")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                    }
                }
                
                Button {
                    customHeaders.append(Credential.CustomHeaderStruct(name: "", value: ""))
                } label: {
                    Label("Add Header", systemImage: "plus")
                }
            } header: {
                Text("Custom Headers")
            } footer: {
                Text("Add any custom headers needed for authentication")
            }
        }
    }
    
    // MARK: - Footer
    
    private var footerView: some View {
        HStack {
            if let credential = credential, !isEditing {
                Button("Delete", role: .destructive) {
                    showDeleteConfirmation = true
                }
            }
            
            Spacer()
            
            Button("Cancel") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
            
            Button("Save") {
                saveCredential()
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(name.isEmpty)
        }
        .padding()
    }
    
    // MARK: - Actions
    
    private func loadCredential(_ credential: Credential) {
        isEditing = true
        name = credential.name
        scheme = AuthScheme(rawValue: credential.scheme) ?? .none
        headerName = credential.headerName ?? "X-API-Key"
        queryParamName = credential.queryParamName ?? "api_key"
        authHint = credential.authHint ?? ""
        
        // Note: Sensitive data (apiKey, password, etc.) is loaded from Keychain separately
        // For the UI, we show a masked version
    }
    
    private func configureDefaultsForScheme(_ scheme: AuthScheme) {
        switch scheme {
        case .apiKeyHeader:
            if headerName == "X-API-Key" {
                headerName = "X-API-Key"
            }
        case .apiKeyQuery:
            if queryParamName == "api_key" {
                queryParamName = "api_key"
            }
        default:
            break
        }
    }
    
    private func saveCredential() {
        let cred: Credential
        
        if let existing = credential {
            cred = existing
            cred.name = name
            cred.scheme = scheme.rawValue
            cred.headerName = scheme == .apiKeyHeader ? headerName : nil
            cred.queryParamName = scheme == .apiKeyQuery ? queryParamName : nil
            cred.authHint = authHint.isEmpty ? nil : authHint
            cred.customHeaders = scheme == .custom ? customHeaders : nil
        } else {
            cred = Credential(
                name: name,
                scheme: scheme.rawValue,
                headerName: scheme == .apiKeyHeader ? headerName : nil,
                queryParamName: scheme == .apiKeyQuery ? queryParamName : nil,
                authHint: authHint.isEmpty ? nil : authHint
            )
            
            if let source = source {
                cred.sourceId = source.id
            }
        }
        
        // Save secrets to Keychain
        Task {
            do {
                let repo = CredentialRepository.shared
                
                // Set the secret values on the credential
                switch scheme {
                case .apiKeyHeader, .apiKeyQuery:
                    cred.apiKey = apiKey
                case .bearer:
                    cred.bearerToken = bearerToken
                case .basic:
                    cred.username = username
                    cred.password = password
                default:
                    break
                }
                
                try await repo.save(cred)
                
                await MainActor.run {
                    onSave(cred)
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    showingError = true
                }
            }
        }
    }
    
    private func deleteCredential() {
        guard let credential = credential else { return }
        
        Task {
            do {
                let repo = CredentialRepository.shared
                try await repo.delete(credential)
                
                await MainActor.run {
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    errorMessage = error.localizedDescription
                    showingError = true
                }
            }
        }
    }
}

// MARK: - Masked Value View

struct MaskedValueView: View {
    let value: String?
    let lastChars: Int
    
    var body: some View {
        if let value = value, !value.isEmpty {
            Text("••••" + String(value.suffix(lastChars)))
                .foregroundStyle(.secondary)
                .font(.system(.body, design: .monospaced))
        } else {
            Text("Not set")
                .foregroundStyle(.secondary)
                .italic()
        }
    }
}

// MARK: - Credential List View

struct CredentialListView: View {
    let credentials: [Credential]
    let onSelect: (Credential) -> Void
    let onDelete: (Credential) -> Void
    
    var body: some View {
        if credentials.isEmpty {
            ContentUnavailableView(
                "No Credentials",
                systemImage: "key.slash",
                description: Text("Add a credential to authenticate with this API")
            )
        } else {
            List(credentials) { credential in
                CredentialRowView(credential: credential)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        onSelect(credential)
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            onDelete(credential)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
            }
        }
    }
}

// MARK: - Credential Row View

struct CredentialRowView: View {
    let credential: Credential
    
    var body: some View {
        HStack(spacing: 12) {
            // Icon
            Image(systemName: iconName)
                .font(.title2)
                .foregroundStyle(iconColor)
                .frame(width: 32)
            
            // Info
            VStack(alignment: .leading, spacing: 2) {
                Text(credential.name)
                    .font(.headline)
                
                Text(AuthScheme(rawValue: credential.scheme)?.displayName ?? credential.scheme)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            // Last used
            if let lastUsed = credential.lastUsedAt {
                Text(lastUsed, style: .relative)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
    
    private var iconName: String {
        let scheme = AuthScheme(rawValue: credential.scheme) ?? .none
        switch scheme {
        case .none: return "key.slash"
        case .apiKeyHeader, .apiKeyQuery: return "key"
        case .basic: return "person.badge.key"
        case .bearer: return "lock.open"
        case .custom: return "slider.horizontal.3"
        }
    }
    
    private var iconColor: Color {
        let scheme = AuthScheme(rawValue: credential.scheme) ?? .none
        switch scheme {
        case .none: return .gray
        case .apiKeyHeader, .apiKeyQuery: return .blue
        case .basic: return .purple
        case .bearer: return .green
        case .custom: return .orange
        }
    }
}

#Preview {
    CredentialEditorSheet(
        credential: nil as Credential?,
        source: nil as Source?,
        onSave: { _ in }
    )
}