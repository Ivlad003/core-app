import SwiftUI
import SwiftData
import CORECore

/// Main content view with NavigationSplitView sidebar
struct MainContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var projects: [Project]
    @Query private var sources: [Source]
    @Query private var dashboards: [Dashboard]
    
    @State private var selectedProject: Project?
    @State private var selectedSource: Source?
    @State private var selectedDashboard: Dashboard?
    @State private var showingNewProjectSheet = false
    @State private var showingNewSourceSheet = false
    
    var body: some View {
        NavigationSplitView {
            SidebarView(
                projects: projects,
                selectedProject: $selectedProject,
                sources: sources,
                selectedSource: $selectedSource,
                dashboards: dashboards,
                selectedDashboard: $selectedDashboard,
                onNewProject: { showingNewProjectSheet = true },
                onNewSource: { showingNewSourceSheet = true }
            )
        } detail: {
            DetailView(
                selectedProject: selectedProject,
                selectedDashboard: selectedDashboard,
                onCreateDashboard: createDashboard
            )
        }
        .sheet(isPresented: $showingNewProjectSheet) {
            NewProjectSheet(onCreated: { project in
                selectedProject = project
                showingNewProjectSheet = false
            })
        }
        .onAppear {
            // Auto-select first project if available
            if selectedProject == nil, let first = projects.first {
                selectedProject = first
            }
        }
    }
    
    private func createDashboard(name: String) {
        guard let project = selectedProject else { return }
        
        let dashboard = Dashboard(name: name, project: project)
        modelContext.insert(dashboard)
        
        selectedDashboard = dashboard
    }
}

// MARK: - Sidebar View

struct SidebarView: View {
    let projects: [Project]
    @Binding var selectedProject: Project?
    let sources: [Source]
    @Binding var selectedSource: Source?
    let dashboards: [Dashboard]
    @Binding var selectedDashboard: Dashboard?
    var onNewProject: () -> Void
    var onNewSource: () -> Void
    
    var body: some View {
        List(selection: $selectedProject) {
            Section("Projects") {
                ForEach(projects) { project in
                    NavigationLink(value: project) {
                        Label(project.name, systemImage: "folder")
                    }
                }
            }
            
            if let project = selectedProject {
                Section("Sources") {
                    let projectSources = sources.filter { $0.project?.id == project.id }
                    ForEach(projectSources) { source in
                        Button {
                            selectedSource = source
                        } label: {
                            Label(source.baseUrl, systemImage: sourceIcon(for: source.kind))
                        }
                    }
                    
                    Button(action: onNewSource) {
                        Label("Add Source", systemImage: "plus")
                    }
                }
                
                Section("Dashboards") {
                    let projectDashboards = dashboards.filter { $0.project?.id == project.id }
                    ForEach(projectDashboards) { dashboard in
                        Button {
                            selectedDashboard = dashboard
                        } label: {
                            Label(dashboard.name, systemImage: "square.grid.2x2")
                        }
                    }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: onNewProject) {
                    Label("New Project", systemImage: "plus")
                }
            }
        }
        .navigationTitle("CORE")
        .navigationDestination(for: Project.self) { project in
            ProjectDetailView(project: project)
        }
    }
    
    private func sourceIcon(for kind: String) -> String {
        switch kind {
        case Source.kindOpenAPI:
            return "doc.text"
        case Source.kindPostman:
            return "shippingbox"
        case Source.kindTextDoc:
            return "doc.richtext"
        default:
            return "link"
        }
    }
}

// MARK: - Detail View

struct DetailView: View {
    let selectedProject: Project?
    let selectedDashboard: Dashboard?
    var onCreateDashboard: (String) -> Void
    
    @State private var newDashboardName = ""
    @State private var showingNewDashboard = false
    
    var body: some View {
        if let dashboard = selectedDashboard {
            DashboardGridView(dashboard: dashboard)
        } else if let project = selectedProject {
            ProjectDetailView(project: project)
        } else {
            EmptyStateView(onCreateProject: {})
        }
    }
}

// MARK: - Project Detail View

struct ProjectDetailView: View {
    let project: Project
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(project.name)
                .font(.title)
                .fontWeight(.bold)
            
            if project.sources.isEmpty {
                ContentUnavailableView(
                    "No Sources",
                    systemImage: "link.badge.plus",
                    description: Text("Add a source to import API documentation")
                )
            } else {
                List {
                    ForEach(project.sources) { source in
                        SourceRowView(source: source)
                    }
                }
            }
        }
        .padding()
    }
}

// MARK: - Source Row View

struct SourceRowView: View {
    let source: Source
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(source.baseUrl)
                    .font(.headline)
                Text("Kind: \(source.kind)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            if let lastRefreshed = source.lastRefreshedAt {
                Text("Refreshed: \(lastRefreshed, style: .relative)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Dashboard View

struct DashboardView: View {
    let dashboard: Dashboard
    
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(dashboard.name)
                    .font(.title)
                    .fontWeight(.bold)
                
                Spacer()
                
                Button {
                    // Add card action
                } label: {
                    Label("Add Card", systemImage: "plus")
                }
            }
            
            if dashboard.cards.isEmpty {
                ContentUnavailableView(
                    "No Cards",
                    systemImage: "square.on.square",
                    description: Text("Add cards to this dashboard")
                )
            } else {
                ScrollView {
                    LazyVGrid(columns: [
                        GridItem(.adaptive(minimum: 300))
                    ], spacing: 16) {
                        ForEach(dashboard.cards) { card in
                            CardView(card: card)
                        }
                    }
                    .padding()
                }
            }
        }
    }
}

// MARK: - Card View

struct CardView: View {
    let card: Card
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let action = card.action {
                HStack {
                    Text(action.method)
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(cardColor(for: action.method))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    
                    Text(action.summary ?? action.path)
                        .font(.headline)
                        .lineLimit(1)
                }
                
                Text(action.path)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .shadow(radius: 2)
    }
    
    private func cardColor(for method: String) -> Color {
        switch method.uppercased() {
        case "GET": return .green.opacity(0.2)
        case "POST": return .blue.opacity(0.2)
        case "PUT": return .orange.opacity(0.2)
        case "DELETE": return .red.opacity(0.2)
        case "PATCH": return .purple.opacity(0.2)
        default: return .gray.opacity(0.2)
        }
    }
}

// MARK: - Empty State View

struct EmptyStateView: View {
    var onCreateProject: () -> Void
    
    var body: some View {
        ContentUnavailableView {
            Label("No Project Selected", systemImage: "folder")
        } description: {
            Text("Create a new project to get started")
        } actions: {
            Button("Create Project") {
                onCreateProject()
            }
            .buttonStyle(.borderedProminent)
        }
    }
}