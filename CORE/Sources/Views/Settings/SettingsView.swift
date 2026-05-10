import SwiftUI
import SwiftData
import CORECore
import CORECore

/// Main Settings view with tabbed interface
struct SettingsView: View {
    @State private var selectedTab = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            GeneralSettingsView()
                .tabItem {
                    Label("General", systemImage: "gear")
                }
                .tag(0)
            
            AISettingsTab()
                .tabItem {
                    Label("AI", systemImage: "cpu")
                }
                .tag(1)
            
            PrivacySecuritySettingsView()
                .tabItem {
                    Label("Privacy & Security", systemImage: "lock.shield")
                }
                .tag(2)
            
            StorageSettingsView()
                .tabItem {
                    Label("Storage", systemImage: "internaldrive")
                }
                .tag(3)
            
            UpdatesSettingsView()
                .tabItem {
                    Label("Updates", systemImage: "arrow.down.circle")
                }
                .tag(4)
            
            NetworkSettingsView()
                .tabItem {
                    Label("Network", systemImage: "network")
                }
                .tag(5)
        }
        .frame(width: 550, height: 450)
    }
}

// MARK: - General Settings

struct GeneralSettingsView: View {
    @AppStorage("appTheme") private var appTheme = "system"
    @AppStorage("autoSaveEnabled") private var autoSaveEnabled = true
    @AppStorage("autoSaveInterval") private var autoSaveInterval = 30.0
    
    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Theme", selection: $appTheme) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
            }
            
            Section("Auto Save") {
                Toggle("Enable Auto Save", isOn: $autoSaveEnabled)
                
                if autoSaveEnabled {
                    HStack {
                        Text("Interval")
                        Spacer()
                        Text("\(Int(autoSaveInterval)) seconds")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            
            Section("Launch") {
                Toggle("Show Welcome on Launch", isOn: .constant(false))
                    .disabled(true) // Will be implemented later
            }
        }
        .formStyle(.grouped)
        .padding()
        .navigationTitle("General")
    }
}

// MARK: - AI Settings Tab

struct AISettingsTab: View {
    @Query private var aiSettings: [AISettings]
    @Query private var providers: [AIProvider]
    @State private var showingAddProvider = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("AI Providers")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Spacer()
                
                Button {
                    showingAddProvider = true
                } label: {
                    Label("Add Provider", systemImage: "plus")
                }
            }
            
            if providers.isEmpty {
                ContentUnavailableView(
                    "No Providers",
                    systemImage: "cpu",
                    description: Text("Add an AI provider to enable LLM extraction and test generation")
                )
            } else {
                List {
                    ForEach(providers) { provider in
                        AIProviderSettingsRow(provider: provider)
                    }
                }
            }
            
            Divider()
            
            HStack {
                Text("Default Parsing Provider")
                    .foregroundStyle(.secondary)
                Spacer()
                if let firstProvider = providers.first {
                    Text(firstProvider.kind.capitalized)
                } else {
                    Text("None")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .sheet(isPresented: $showingAddProvider) {
            AddAIProviderSheetView()
        }
    }
}

struct AIProviderSettingsRow: View {
    let provider: AIProvider
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(provider.kind.capitalized)
                    .font(.headline)
                
                Spacer()
                
                if provider.baseUrl != nil {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.caption)
                }
            }
            
            HStack {
                if let baseUrl = provider.baseUrl {
                    Text(baseUrl)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                if let model = provider.selectedModel {
                    Text(model)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.2))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Privacy & Security Settings

struct PrivacySecuritySettingsView: View {
    @State private var passcodeEnabled = false
    @State private var biometricEnabled = false
    @State private var crashReportsOptIn = false
    @State private var showingSetPasscode = false
    @State private var showingDisableConfirm = false
    
    var body: some View {
        Form {
            Section("App Lock") {
                Toggle("Enable Passcode Lock", isOn: $passcodeEnabled)
                    .onChange(of: passcodeEnabled) { _, newValue in
                        if newValue {
                            showingSetPasscode = true
                        } else {
                            showingDisableConfirm = true
                        }
                    }
                
                if passcodeEnabled {
                    Toggle("Use Touch ID", isOn: $biometricEnabled)
                        .disabled(!isBiometricAvailable())
                    
                    if !isBiometricAvailable() {
                        Text("Touch ID is not available on this Mac")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            
            Section("Crash Reports") {
                Toggle("Send Anonymous Crash Reports", isOn: $crashReportsOptIn)
                
                Text("Help improve CORE by sending anonymous crash reports. No personal data is collected.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .onAppear {
            loadCurrentState()
        }
        .sheet(isPresented: $showingSetPasscode) {
            SetPasscodeSheet(onComplete: { success in
                showingSetPasscode = false
                if success {
                    passcodeEnabled = true
                }
            })
        }
        .alert("Disable App Lock?", isPresented: $showingDisableConfirm) {
            Button("Cancel", role: .cancel) {
                passcodeEnabled = true
            }
            Button("Disable", role: .destructive) {
                Task {
                    try? await AppLockService.shared.disable()
                }
                passcodeEnabled = false
                biometricEnabled = false
            }
        } message: {
            Text("This will remove passcode and biometric protection.")
        }
    }
    
    private func loadCurrentState() {
        Task {
            passcodeEnabled = await AppLockService.shared.isEnabled()
            biometricEnabled = await AppLockService.shared.isBiometricEnabled()
        }
    }
    
    private func isBiometricAvailable() -> Bool {
        AppLockService.shared.isBiometricAvailable()
    }
}

// MARK: - Set Passcode Sheet

struct SetPasscodeSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var passcode = ""
    @State private var confirmPasscode = ""
    @State private var showingError = false
    @State private var errorMessage = ""
    
    var onComplete: (Bool) -> Void
    
    private var isValid: Bool {
        passcode.count >= 4 && passcode == confirmPasscode
    }
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Set Passcode")
                .font(.title2)
                .fontWeight(.bold)
            
            VStack(spacing: 16) {
                SecureField("Enter Passcode", text: $passcode)
                    .textFieldStyle(.roundedBorder)
                
                SecureField("Confirm Passcode", text: $confirmPasscode)
                    .textFieldStyle(.roundedBorder)
                
                if showingError {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
            .padding()
            
            HStack {
                Button("Cancel") {
                    dismiss()
                    onComplete(false)
                }
                
                Spacer()
                
                Button("Set Passcode") {
                    setPasscode()
                }
                .buttonStyle(.borderedProminent)
                .disabled(!isValid)
            }
            .padding()
        }
        .frame(width: 350, height: 280)
    }
    
    private func setPasscode() {
        guard passcode == confirmPasscode else {
            errorMessage = "Passcodes don't match"
            showingError = true
            return
        }
        
        Task {
            do {
                try await AppLockService.shared.enablePasscode(passcode)
                await MainActor.run {
                    dismiss()
                    onComplete(true)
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

// MARK: - Storage Settings

struct StorageSettingsView: View {
    @State private var storeSize: String = "Calculating..."
    @State private var snapshotsSize: String = "Calculating..."
    @State private var auditLogsSize: String = "Calculating..."
    
    var body: some View {
        Form {
            Section("Data Storage") {
                HStack {
                    Text("Database")
                    Spacer()
                    Text(storeSize)
                        .foregroundStyle(.secondary)
                }
                
                HStack {
                    Text("Snapshots")
                    Spacer()
                    Text(snapshotsSize)
                        .foregroundStyle(.secondary)
                }
                
                HStack {
                    Text("Audit Logs")
                    Spacer()
                    Text(auditLogsSize)
                        .foregroundStyle(.secondary)
                }
                
                Button("Reveal in Finder") {
                    revealInFinder()
                }
            }
            
            Section("Retention") {
                Text("Retention settings will be available in a future update.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .onAppear {
            calculateStorageSizes()
        }
    }
    
    private func calculateStorageSizes() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let coreDir = appSupport.appendingPathComponent("CORE")
        
        Task {
            // Database size
            let dbPath = coreDir.appendingPathComponent("store.sqlite")
            if let attrs = try? FileManager.default.attributesOfItem(atPath: dbPath.path),
               let size = attrs[.size] as? Int64 {
                storeSize = ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
            } else {
                storeSize = "0 bytes"
            }
            
            // Snapshots directory size
            let snapshotsDir = coreDir.appendingPathComponent("snapshots")
            let size = directorySize(at: snapshotsDir)
            snapshotsSize = ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
            
            auditLogsSize = "0 bytes" // Will be implemented in §09-02
        }
    }
    
    private func directorySize(at url: URL) -> Int64 {
        var totalSize: Int64 = 0
        if let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) {
            for case let fileURL as URL in enumerator {
                if let attrs = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
                   let size = attrs.fileSize {
                    totalSize += Int64(size)
                }
            }
        }
        return totalSize
    }
    
    private func revealInFinder() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let coreDir = appSupport.appendingPathComponent("CORE")
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: coreDir.path)
    }
}

// MARK: - Updates Settings

struct UpdatesSettingsView: View {
    @AppStorage("updateChannel") private var updateChannel = "stable"
    @AppStorage("checkForUpdates") private var checkForUpdates = true
    
    var body: some View {
        Form {
            Section("Automatic Updates") {
                Toggle("Check for Updates Automatically", isOn: $checkForUpdates)
            }
            
            Section("Update Channel") {
                Picker("Channel", selection: $updateChannel) {
                    Text("Stable").tag("stable")
                    Text("Beta").tag("beta")
                }
                
                Text("Beta versions include newer features but may be less stable.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Section {
                Button("Check for Updates Now") {
                    // Trigger Sparkle update check
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

// MARK: - Network Settings

struct NetworkSettingsView: View {
    @AppStorage("customUserAgent") private var customUserAgent = ""
    @AppStorage("useProxy") private var useProxy = false
    
    var body: some View {
        Form {
            Section("User Agent") {
                TextField("Custom User Agent", text: $customUserAgent)
                    .textFieldStyle(.roundedBorder)
                
                Text("Leave empty to use the default CORE user agent.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Section("Proxy") {
                Toggle("Use System Proxy Settings", isOn: $useProxy)
                
                Text("Proxy settings will be available in a future update.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}

#Preview {
    SettingsView()
        .modelContainer(for: [Project.self, AISettings.self, AIProvider.self], inMemory: true)
}