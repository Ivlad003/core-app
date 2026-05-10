import SwiftUI
import CORECore
import SwiftData

// MARK: - Action Picker View

struct ActionPickerView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let project: Project
    let onAddToDashboard: ([Action], Dashboard) -> Void

    @State private var sources: [Source] = []
    @State private var selectedSourceIds: Set<UUID> = []
    @State private var actions: [Action] = []
    @State private var selectedActionIds: Set<UUID> = []
    @State private var previewAction: Action?

    // Filters
    @State private var methodFilter: Set<String> = []
    @State private var pathSearchText = ""
    @State private var tagFilter: Set<String> = []
    @State private var originFilter: Set<String> = []
    @State private var searchText = ""

    // Sorting
    @State private var sortColumn: SortColumn = .source
    @State private var sortAscending = true

    // Dashboard picker
    @State private var showingDashboardPicker = false
    @State private var dashboards: [Dashboard] = []

    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerView

            Divider()

            // Main content
            HSplitView {
                // Left panel - Filters
                filterPanel

                // Center - Actions table
                actionsTable

                // Right - Preview
                previewPane
            }

            Divider()

            // Footer
            footerView
        }
        .frame(minWidth: 900, minHeight: 600)
        .onAppear {
            loadData()
        }
        .sheet(isPresented: $showingDashboardPicker) {
            DashboardPickerView(dashboards: dashboards) { dashboard in
                addSelectedToDashboard(dashboard)
            }
        }
    }

    // MARK: - Header

    private var headerView: some View {
        HStack {
            Text("Select Actions for Dashboard")
                .font(.title2)
                .fontWeight(.semibold)

            Spacer()

            Text("\(filteredActions.count) actions")
                .foregroundStyle(.secondary)
        }
        .padding()
    }

    // MARK: - Filter Panel

    private var filterPanel: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Filters")
                .font(.headline)

            // Source filter
            VStack(alignment: .leading, spacing: 4) {
                Text("Source")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ForEach(sources) { source in
                    HStack {
                        Toggle(source.baseUrl, isOn: Binding(
                            get: { selectedSourceIds.contains(source.id) },
                            set: { selected in
                                if selected {
                                    selectedSourceIds.insert(source.id)
                                } else {
                                    selectedSourceIds.remove(source.id)
                                }
                            }
                        ))
                    }
                }
            }

            Divider()

            // Method filter
            VStack(alignment: .leading, spacing: 4) {
                Text("Method")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ForEach(["GET", "POST", "PUT", "DELETE", "PATCH"], id: \.self) { method in
                    Toggle(method, isOn: Binding(
                        get: { methodFilter.contains(method) },
                        set: { selected in
                            if selected {
                                methodFilter.insert(method)
                            } else {
                                methodFilter.remove(method)
                            }
                        }
                    ))
                }
            }

            Divider()

            // Origin filter
            VStack(alignment: .leading, spacing: 4) {
                Text("Origin")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ForEach(["openapi", "postman", "llm_extracted", "manual"], id: \.self) { origin in
                    Toggle(displayName(for: origin), isOn: Binding(
                        get: { originFilter.contains(origin) },
                        set: { selected in
                            if selected {
                                originFilter.insert(origin)
                            } else {
                                originFilter.remove(origin)
                            }
                        }
                    ))
                }
            }

            Divider()

            // Path search
            VStack(alignment: .leading, spacing: 4) {
                Text("Path contains")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                TextField("e.g., /users", text: $pathSearchText)
                    .textFieldStyle(.roundedBorder)
            }

            Spacer()
        }
        .padding()
        .frame(width: 200)
    }

    // MARK: - Actions Table

    private var actionsTable: some View {
        VStack(spacing: 0) {
            // Search bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)

                TextField("Search actions...", text: $searchText)
                    .textFieldStyle(.plain)

                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
            .background(Color(nsColor: .textBackgroundColor))
            .cornerRadius(8)
            .padding()

            // Table
            Table(
                of: Action.self,
                selection: $selectedActionIds
            ) {
                TableColumn("") { action in
                    Image(systemName: action.isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(action.isSelected ? .green : .secondary)
                }
                .width(30)

                TableColumn("Method") { action in
                    MethodBadge(method: action.method)
                }
                .width(60)

                TableColumn("Path") { action in
                    Text(action.path)
                        .font(.system(.body, design: .monospaced))
                        .lineLimit(1)
                }

                TableColumn("Summary") { action in
                    Text(action.summary ?? "-")
                        .lineLimit(2)
                }
                .width(min: 150, ideal: 200)

                TableColumn("Source") { action in
                    Text(action.source?.baseUrl ?? "Unknown")
                        .foregroundStyle(.secondary)
                }
                .width(100)

                TableColumn("Origin") { action in
                    OriginBadge(origin: action.origin)
                }
                .width(80)
            } rows: {
                ForEach(filteredActions) { action in
                    TableRow(action)
                        .contextMenu {
                            Button("Preview") {
                                previewAction = action
                            }
                            Button(action.isSelected ? "Deselect" : "Select") {
                                toggleSelection(action)
                            }
                        }
                }
            }
        }
    }

    private enum SortColumn: String {
        case source, method, path, summary, origin
    }

    // MARK: - Preview Pane

    @ViewBuilder
    private var previewPane: some View {
        if let action = previewAction {
            VStack(alignment: .leading, spacing: 12) {
                Text("Preview")
                    .font(.headline)

                Divider()

                // Method + Path
                HStack {
                    MethodBadge(method: action.method)
                    Text(action.path)
                        .font(.system(.body, design: .monospaced))
                }

                // Summary
                if let summary = action.summary, !summary.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Summary")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(summary)
                    }
                }

                // Operation ID
                if let operationId = action.operationId, !operationId.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Operation ID")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(operationId)
                            .font(.system(.body, design: .monospaced))
                    }
                }

                // Origin
                VStack(alignment: .leading, spacing: 4) {
                    Text("Origin")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    OriginBadge(origin: action.origin)
                }

                // Source
                if let source = action.source {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Source")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(source.baseUrl)
                    }
                }

                Spacer()
            }
            .padding()
            .frame(width: 280)
        } else {
            ContentUnavailableView(
                "Select an Action",
                systemImage: "hand.tap",
                description: Text("Select an action to preview its details")
            )
            .frame(width: 280)
        }
    }

    // MARK: - Footer

    private var footerView: some View {
        HStack {
            // Bulk actions
            HStack(spacing: 12) {
                Button("Select All Visible") {
                    selectAllVisible()
                }
                .buttonStyle(.bordered)

                Button("Deselect All") {
                    deselectAll()
                }
                .buttonStyle(.bordered)

                Divider()
                    .frame(height: 20)

                Button("Select Selected (\(selectedActionIds.count))") {
                    selectAll()
                }
                .buttonStyle(.bordered)
            }

            Spacer()

            // Actions
            Text("\(selectedActionIds.count) selected")
                .foregroundStyle(.secondary)

            Button("Cancel") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)

            Button("Add to Dashboard") {
                showingDashboardPicker = true
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(selectedActionIds.isEmpty)
        }
        .padding()
    }

    // MARK: - Computed Properties

    private var filteredActions: [Action] {
        actions.filter { action in
            // Source filter
            if !selectedSourceIds.isEmpty {
                guard let sourceId = action.source?.id, selectedSourceIds.contains(sourceId) else {
                    return false
                }
            }

            // Method filter
            if !methodFilter.isEmpty && !methodFilter.contains(action.method.uppercased()) {
                return false
            }

            // Origin filter
            if !originFilter.isEmpty && !originFilter.contains(action.origin) {
                return false
            }

            // Path search
            if !pathSearchText.isEmpty && !action.path.localizedCaseInsensitiveContains(pathSearchText) {
                return false
            }

            // Free-text search
            if !searchText.isEmpty {
                let searchLower = searchText.lowercased()
                let matchesOperationId = action.operationId?.lowercased().contains(searchLower) ?? false
                let matchesSummary = action.summary?.lowercased().contains(searchLower) ?? false
                let matchesPath = action.path.lowercased().contains(searchLower)

                if !matchesOperationId && !matchesSummary && !matchesPath {
                    return false
                }
            }

            return true
        }
    }

    // MARK: - Actions

    private func loadData() {
        // Load sources
        sources = project.sources.filter { $0.deletedAt == nil }

        // Load actions
        actions = sources.flatMap { $0.actions }

        // Load dashboards
        dashboards = project.dashboards

        // Select all by default
        selectedActionIds = Set(actions.filter { $0.isSelected }.map { $0.id })
    }

    private func toggleSelection(_ action: Action) {
        if selectedActionIds.contains(action.id) {
            selectedActionIds.remove(action.id)
            action.isSelected = false
        } else {
            selectedActionIds.insert(action.id)
            action.isSelected = true
        }
    }

    private func selectAll() {
        for action in filteredActions {
            selectedActionIds.insert(action.id)
            action.isSelected = true
        }
    }

    private func selectAllVisible() {
        for action in filteredActions {
            selectedActionIds.insert(action.id)
            action.isSelected = true
        }
    }

    private func deselectAll() {
        for actionId in selectedActionIds {
            if let action = actions.first(where: { $0.id == actionId }) {
                action.isSelected = false
            }
        }
        selectedActionIds.removeAll()
    }

    private func addSelectedToDashboard(_ dashboard: Dashboard) {
        let selectedActions = actions.filter { selectedActionIds.contains($0.id) }
        onAddToDashboard(selectedActions, dashboard)
        dismiss()
    }

    private func displayName(for origin: String) -> String {
        switch origin {
        case "openapi": return "OpenAPI"
        case "postman": return "Postman"
        case "llm_extracted": return "LLM Extracted"
        case "manual": return "Manual"
        default: return origin.capitalized
        }
    }
}

// MARK: - Method Badge

struct MethodBadge: View {
    let method: String

    var body: some View {
        Text(method)
            .font(.system(.caption, design: .monospaced))
            .fontWeight(.bold)
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(methodColor)
            .cornerRadius(4)
    }

    private var methodColor: Color {
        switch method.uppercased() {
        case "GET": return .blue
        case "POST": return .green
        case "PUT": return .orange
        case "DELETE": return .red
        case "PATCH": return .purple
        default: return .gray
        }
    }
}

// MARK: - Origin Badge

struct OriginBadge: View {
    let origin: String

    var body: some View {
        Text(displayName)
            .font(.caption2)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(backgroundColor)
            .foregroundStyle(foregroundColor)
            .cornerRadius(4)
    }

    private var displayName: String {
        switch origin {
        case "openapi": return "OpenAPI"
        case "postman": return "Postman"
        case "llm_extracted": return "LLM"
        case "manual": return "Manual"
        default: return origin.capitalized
        }
    }

    private var backgroundColor: Color {
        switch origin {
        case "openapi": return .blue.opacity(0.2)
        case "postman": return .orange.opacity(0.2)
        case "llm_extracted": return .purple.opacity(0.2)
        case "manual": return .gray.opacity(0.2)
        default: return .gray.opacity(0.2)
        }
    }

    private var foregroundColor: Color {
        switch origin {
        case "openapi": return .blue
        case "postman": return .orange
        case "llm_extracted": return .purple
        case "manual": return .gray
        default: return .gray
        }
    }
}

// MARK: - Dashboard Picker View

struct DashboardPickerView: View {
    @Environment(\.dismiss) private var dismiss

    let dashboards: [Dashboard]
    let onSelect: (Dashboard) -> Void

    @State private var showingNewDashboard = false
    @State private var newDashboardName = ""

    var body: some View {
        VStack(spacing: 16) {
            Text("Select Dashboard")
                .font(.title2)
                .fontWeight(.semibold)

            if dashboards.isEmpty {
                ContentUnavailableView(
                    "No Dashboards",
                    systemImage: "rectangle.grid.2x2",
                    description: Text("Create a dashboard first")
                )
            } else {
                List(dashboards) { dashboard in
                    HStack {
                        Image(systemName: "rectangle.grid.2x2")
                            .foregroundStyle(.secondary)

                        Text(dashboard.name)

                        Spacer()

                        Text("\(dashboard.cards.count) cards")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    .onTapGesture {
                        onSelect(dashboard)
                        dismiss()
                    }
                }
            }

            Divider()

            HStack {
                Button("New Dashboard") {
                    showingNewDashboard.toggle()
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
            }

            if showingNewDashboard {
                HStack {
                    TextField("Dashboard name", text: $newDashboardName)
                        .textFieldStyle(.roundedBorder)

                    Button("Create") {
                        createDashboard()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(newDashboardName.isEmpty)
                }
            }
        }
        .padding()
        .frame(width: 400, height: 300)
    }

    private func createDashboard() {
        let dashboard = Dashboard(name: newDashboardName)
        onSelect(dashboard)
        dismiss()
    }
}

#Preview {
    ActionPickerView(
        project: Project(name: "Test Project"),
        onAddToDashboard: { _, _ in }
    )
}