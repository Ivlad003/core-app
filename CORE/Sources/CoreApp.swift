import AppKit
import SwiftUI
import SwiftData
import CORECore

// MARK: - App Delegate

final class CoreAppDelegate: NSObject, NSApplicationDelegate {
    
    nonisolated(unsafe) static weak var shared: CoreAppDelegate?
    
    var modelContainer: ModelContainer?
    
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            handleIncomingURL(url)
        }
    }
    
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        setupModelContainer()
    }
    
    private func handleIncomingURL(_ url: URL) {
        if url.scheme == "core-api" {
            NotificationCenter.default.post(
                name: .handleOAuthCallback,
                object: nil,
                userInfo: ["url": url]
            )
        }
    }
    
    private func setupModelContainer() {
        do {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let coreDirectory = appSupport.appendingPathComponent("CORE", isDirectory: true)
            
            if !FileManager.default.fileExists(atPath: coreDirectory.path) {
                try FileManager.default.createDirectory(at: coreDirectory, withIntermediateDirectories: true)
            }
            
            let storeURL = coreDirectory.appendingPathComponent("store.sqlite")
            
            let schema = Schema([
                User.self, AISettings.self, AIProvider.self, Project.self,
                Source.self, Credential.self, Action.self, Dashboard.self,
                Card.self, GeneratedArtifact.self
            ])
            
            let configuration = ModelConfiguration(
                schema: schema,
                url: storeURL,
                allowsSave: true
            )
            
            modelContainer = try ModelContainer(for: schema, configurations: configuration)
        } catch {
            print("Failed to create model container: \(error)")
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let handleOAuthCallback = Notification.Name("handleOAuthCallback")
}

// MARK: - SwiftUI App

@main
struct CoreApp: App {
    @NSApplicationDelegateAdaptor(CoreAppDelegate.self) var appDelegate
    
    var sharedModelContainer: ModelContainer {
        if let container = appDelegate.modelContainer {
            return container
        }
        // Fallback to in-memory container for previews
        let schema = Schema([
            User.self, AISettings.self, AIProvider.self, Project.self,
            Source.self, Credential.self, Action.self, Dashboard.self,
            Card.self, GeneratedArtifact.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: config)
        return container
    }
    
    var body: some Scene {
        WindowGroup(id: "main") {
            WelcomeView()
                .modelContainer(sharedModelContainer)
        }
        .commands {
            CommandMenu("File") {
                Button("New Project") {}
                    .keyboardShortcut("n", modifiers: .command)
                Button("Open...") {}
                    .keyboardShortcut("o", modifiers: .command)
                Divider()
                Button("Close") {}
                    .keyboardShortcut("w", modifiers: .command)
            }
            
            CommandMenu("Edit") {
                Button("Undo") {}.keyboardShortcut("z", modifiers: .command)
                Button("Redo") {}.keyboardShortcut("Z", modifiers: .command)
                Divider()
                Button("Cut") {}.keyboardShortcut("x", modifiers: .command)
                Button("Copy") {}.keyboardShortcut("c", modifiers: .command)
                Button("Paste") {}.keyboardShortcut("v", modifiers: .command)
            }
            
            CommandMenu("View") {
                Button("Enter Full Screen") {}
                    .keyboardShortcut("f", modifiers: .command)
            }
            
            CommandMenu("Window") {
                Button("Minimize") {}
                    .keyboardShortcut("m", modifiers: .command)
                Button("Zoom") {}
            }
        }
    }
}