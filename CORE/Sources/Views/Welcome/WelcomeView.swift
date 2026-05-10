import SwiftUI
import SwiftData
import CORECore

/// Welcome view for onboarding new users
struct WelcomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<User> { !$0.displayName.isEmpty }, sort: \User.createdAt) private var users: [User]
    
    @State private var showingNewProjectSheet = false
    @State private var showingImportOptions = false
    
    // Signup form state
    @State private var displayName = ""
    @State private var email = ""
    @State private var crashReportsOptIn = false
    @State private var showingSignupForm = false
    @State private var isLoading = false
    
    var body: some View {
        Group {
            if isUserLoggedIn && !showingSignupForm {
                MainContentView()
            } else if showingSignupForm {
                SignupFormView(
                    displayName: $displayName,
                    email: $email,
                    crashReportsOptIn: $crashReportsOptIn,
                    onSubmit: signup,
                    onBack: { showingSignupForm = false }
                )
            } else {
                WelcomeContentView(
                    onNewProject: { showingNewProjectSheet = true },
                    onImport: { showingImportOptions = true },
                    onGetStarted: { showingSignupForm = true }
                )
            }
        }
        .sheet(isPresented: $showingNewProjectSheet) {
            NewProjectSheet()
        }
        .sheet(isPresented: $showingImportOptions) {
            ImportOptionsSheet()
        }
    }
    
    private var isUserLoggedIn: Bool {
        !users.isEmpty
    }
    
    private func signup() {
        guard !displayName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        
        isLoading = true
        
        // Create Keychain entry for user
        let keychainRef = UUID()
        
        // Create User
        let user = User(
            displayName: displayName.trimmingCharacters(in: .whitespaces),
            email: email.isEmpty ? nil : email,
            keychainAccountRef: keychainRef
        )
        
        modelContext.insert(user)
        
        do {
            try modelContext.save()
            showingSignupForm = false
        } catch {
            print("Failed to save user: \(error)")
        }
        
        isLoading = false
    }
}

// MARK: - Welcome Content View

struct WelcomeContentView: View {
    var onNewProject: () -> Void
    var onImport: () -> Void
    var onGetStarted: () -> Void
    
    var body: some View {
        VStack(spacing: 40) {
            Spacer()
            
            // Logo and title
            VStack(spacing: 16) {
                Image(systemName: "square.stack.3d.up")
                    .font(.system(size: 80))
                    .foregroundStyle(.blue)
                
                Text("Welcome to CORE")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Turn any REST API into a curated dashboard of cards")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            // Getting started options
            VStack(spacing: 16) {
                Button {
                    onNewProject()
                } label: {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                        Text("Create New Project")
                    }
                    .frame(maxWidth: 300)
                }
                .buttonStyle(.borderedProminent)
                
                Button {
                    onImport()
                } label: {
                    HStack {
                        Image(systemName: "square.and.arrow.down")
                        Text("Import API Documentation")
                    }
                    .frame(maxWidth: 300)
                }
                .buttonStyle(.bordered)
            }
            
            // Features overview
            HStack(spacing: 40) {
                FeatureView(
                    icon: "doc.text",
                    title: "OpenAPI / Postman",
                    description: "Import from spec files"
                )
                
                FeatureView(
                    icon: "cpu",
                    title: "LLM Extraction",
                    description: "Extract from docs"
                )
                
                FeatureView(
                    icon: "square.grid.2x2",
                    title: "Dashboards",
                    description: "Organize cards"
                )
                
                FeatureView(
                    icon: "terminal",
                    title: "Test Gen",
                    description: "Generate curl tests"
                )
            }
            
            Spacer()
            
            // Get started button
            Button {
                onGetStarted()
            } label: {
                Text("Get Started")
                    .fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            
            // Version info
            Text("CORE v0.1.0")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.bottom)
        }
        .padding(40)
    }
}

// MARK: - Signup Form View

struct SignupFormView: View {
    @Binding var displayName: String
    @Binding var email: String
    @Binding var crashReportsOptIn: Bool
    
    var onSubmit: () -> Void
    var onBack: () -> Void
    
    private var isFormValid: Bool {
        !displayName.trimmingCharacters(in: .whitespaces).isEmpty
    }
    
    var body: some View {
        VStack(spacing: 24) {
            // Header
            VStack(spacing: 8) {
                Image(systemName: "person.circle.fill")
                    .font(.system(size: 60))
                    .foregroundStyle(.blue)
                
                Text("Create Your Account")
                    .font(.title)
                    .fontWeight(.bold)
                
                Text("This is stored locally on your Mac")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 40)
            
            // Form
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Display Name")
                        .font(.headline)
                    TextField("Enter your name", text: $displayName)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityLabel("Display name, required")
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Email (optional)")
                        .font(.headline)
                    EmailTextField(email: $email)
                }
                
                Toggle("Send anonymous crash reports", isOn: $crashReportsOptIn)
                    .accessibilityLabel("Crash reports opt-in, off by default")
                
                Text("Help improve CORE by sending anonymous crash reports")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 40)
            
            Spacer()
            
            // Actions
            HStack {
                Button("Back") {
                    onBack()
                }
                .keyboardShortcut(.cancelAction)
                
                Spacer()
                
                Button("Get Started") {
                    onSubmit()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!isFormValid)
            }
            .padding(.horizontal, 40)
            .padding(.bottom, 40)
        }
        .frame(width: 450, height: 500)
    }
}

// MARK: - Feature View

struct FeatureView: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title)
                .foregroundStyle(.blue)
            
            Text(title)
                .font(.headline)
            
            Text(description)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(width: 120)
    }
}

// MARK: - Import Options Sheet

struct ImportOptionsSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Import API Documentation")
                .font(.title2)
                .fontWeight(.bold)
            
            VStack(spacing: 16) {
                ImportOptionButton(
                    icon: "doc.text",
                    title: "OpenAPI Specification",
                    description: "Import from URL or file (.yaml, .json)",
                    action: { dismiss() }
                )
                
                ImportOptionButton(
                    icon: "shippingbox",
                    title: "Postman Collection",
                    description: "Import from file (.json)",
                    action: { dismiss() }
                )
                
                ImportOptionButton(
                    icon: "doc.richtext",
                    title: "Documentation URL",
                    description: "Extract using LLM from web pages",
                    action: { dismiss() }
                )
                
                ImportOptionButton(
                    icon: "text.alignleft",
                    title: "Paste Text",
                    description: "Import from clipboard or pasted text",
                    action: { dismiss() }
                )
            }
            .padding()
            
            Button("Cancel") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
        }
        .frame(width: 450, height: 400)
        .padding()
    }
}

// MARK: - Import Option Button

struct ImportOptionButton: View {
    let icon: String
    let title: String
    let description: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .font(.title2)
                    .frame(width: 40)
                    .foregroundStyle(.blue)
                
                VStack(alignment: .leading) {
                    Text(title)
                        .font(.headline)
                    Text(description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
            }
            .padding()
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Email Text Field

struct EmailTextField: View {
    @Binding var email: String
    
    var body: some View {
        TextField("Enter your email", text: $email)
            .textFieldStyle(.roundedBorder)
            .textContentType(.emailAddress)
            .accessibilityLabel("Email address, optional")
    }
}

#Preview {
    WelcomeView()
        .modelContainer(for: User.self, inMemory: true)
}