import SwiftUI
import SwiftData
import CORECore

/// Sheet for creating a new project
struct NewProjectSheet: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var projectName = ""
    @State private var showingError = false
    @State private var errorMessage = ""
    
    var onCreated: ((Project) -> Void)?
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Create New Project")
                .font(.title2)
                .fontWeight(.bold)
            
            Form {
                TextField("Project Name", text: $projectName)
                    .textFieldStyle(.roundedBorder)
            }
            .padding()
            
            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                
                Spacer()
                
                Button("Create") {
                    createProject()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(projectName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .frame(width: 400, height: 200)
        .alert("Error", isPresented: $showingError) {
            Button("OK") {
                showingError = false
            }
        } message: {
            Text(errorMessage)
        }
    }
    
    private func createProject() {
        let trimmedName = projectName.trimmingCharacters(in: .whitespaces)
        
        guard !trimmedName.isEmpty else {
            errorMessage = "Project name cannot be empty"
            showingError = true
            return
        }
        
        let project = Project(name: trimmedName)
        modelContext.insert(project)
        
        do {
            try modelContext.save()
            onCreated?(project)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
}

#Preview {
    NewProjectSheet()
        .modelContainer(for: Project.self, inMemory: true)
}