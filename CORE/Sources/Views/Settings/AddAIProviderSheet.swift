import SwiftUI
import SwiftData
import CORECore

/// Sheet for adding a new AI provider
struct AddAIProviderSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    
    @State private var providerKind = "openai"
    @State private var baseUrl = ""
    @State private var apiKey = ""
    @State private var selectedModel = ""
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Add AI Provider")
                .font(.title2)
                .fontWeight(.bold)
            
            Form {
                Picker("Provider Type", selection: $providerKind) {
                    Text("OpenAI").tag("openai")
                    Text("Anthropic").tag("anthropic")
                    Text("Ollama").tag("ollama")
                    Text("Custom").tag("custom")
                }
                
                TextField("Base URL", text: $baseUrl)
                    .textFieldStyle(.roundedBorder)
                    .help("Leave empty for default endpoints")
                
                if providerKind != "ollama" {
                    SecureField("API Key", text: $apiKey)
                        .textFieldStyle(.roundedBorder)
                }
                
                TextField("Model", text: $selectedModel)
                    .textFieldStyle(.roundedBorder)
                    .help("e.g., gpt-4, claude-3-opus, llama3")
            }
            .padding()
            
            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                
                Spacer()
                
                Button("Add") {
                    addProvider()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .frame(width: 400, height: 320)
    }
    
    private func addProvider() {
        let provider = AIProvider(
            kind: providerKind,
            baseUrl: baseUrl.isEmpty ? nil : baseUrl,
            selectedModel: selectedModel.isEmpty ? nil : selectedModel
        )
        
        modelContext.insert(provider)
        try? modelContext.save()
        
        dismiss()
    }
}

#Preview {
    AddAIProviderSheetView()
        .modelContainer(for: AIProvider.self, inMemory: true)
}