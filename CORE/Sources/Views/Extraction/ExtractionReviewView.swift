import SwiftUI
import CORECore
import SwiftData

// MARK: - Review Filter

enum ReviewFilter: String, CaseIterable {
    case all = "All"
    case accepted = "Accepted"
    case rejected = "Rejected"
    case lowConfidence = "Low Confidence"
}

// MARK: - Candidate Status

enum CandidateStatus: String, Codable {
    case pending
    case accepted
    case rejected
}

// MARK: - Editable Candidate

struct EditableCandidate: Identifiable {
    let id: UUID
    var status: CandidateStatus
    var method: String
    var path: String
    var summary: String
    var parameters: [APIParameter]
    var requestBodySchema: String
    var authHint: String
    var sourceSpan: String
    var confidence: Double
    var originalCandidate: APICandidate
    
    init(from candidate: APICandidate, status: CandidateStatus = .pending) {
        self.id = candidate.id
        self.status = status
        self.method = candidate.method
        self.path = candidate.path
        self.summary = candidate.summary
        self.parameters = candidate.parameters
        self.requestBodySchema = Self.formatSchema(candidate.requestBodySchema)
        self.authHint = candidate.authHint ?? ""
        self.sourceSpan = candidate.sourceSpan
        self.confidence = candidate.confidence
        self.originalCandidate = candidate
    }
    
    static func formatSchema(_ schema: Data?) -> String {
        guard let schema = schema,
              let string = String(data: schema, encoding: .utf8) else {
            return ""
        }
        return string
    }
    
    func toAPICandidate() -> APICandidate {
        var requestBody: [String: Any]?
        if !requestBodySchema.isEmpty,
           let data = requestBodySchema.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            requestBody = json
        }
        
        return APICandidate(
            id: id,
            method: method,
            path: path,
            summary: summary,
            parameters: parameters,
            requestBodySchema: requestBody,
            authHint: authHint.isEmpty ? nil : authHint,
            sourceSpan: sourceSpan,
            confidence: confidence,
            chunkId: originalCandidate.chunkId
        )
    }
}

// MARK: - Extraction Review View

struct ExtractionReviewView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let extractionResult: ExtractionResult
    let source: Source
    let onSave: ([APICandidate], [Rejection]) -> Void
    
    @State private var candidates: [EditableCandidate] = []
    @State private var selectedCandidateId: UUID?
    @State private var filter: ReviewFilter = .all
    @State private var showingDiscardAlert = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerView
            
            Divider()
            
            // Main content
            HStack(spacing: 0) {
                // Left panel - Candidate list
                candidateListPanel
                
                Divider()
                
                // Center panel - Detail form
                detailFormPanel
                
                Divider()
                
                // Right panel - Source span
                sourceSpanPanel
            }
            
            Divider()
            
            // Footer
            footerView
        }
        .frame(minWidth: 1000, minHeight: 600)
        .onAppear {
            initializeCandidates()
        }
    }
    
    // MARK: - Header
    
    private var headerView: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Review Extracted Endpoints")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Text("\(candidates.count) candidates • \(acceptedCount) accepted • \(rejectedCount) rejected")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            // Filter picker
            Picker("Filter", selection: $filter) {
                ForEach(ReviewFilter.allCases, id: \.self) { filter in
                    Text(filter.rawValue).tag(filter)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 300)
            
            // Stats
            HStack(spacing: 16) {
                statBadge("High", count: highConfidenceCount, color: .green)
                statBadge("Low", count: lowConfidenceCount, color: .orange)
            }
        }
        .padding()
    }
    
    private func statBadge(_ label: String, count: Int, color: Color) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text("\(count) \(label)")
                .font(.caption)
        }
    }
    
    // MARK: - Candidate List Panel
    
    private var candidateListPanel: some View {
        VStack(spacing: 0) {
            // Bulk actions
            HStack(spacing: 8) {
                Button("Accept High") {
                    acceptAllHighConfidence()
                }
                .buttonStyle(.bordered)
                .disabled(highConfidenceCount == 0)
                
                Button("Reject Low") {
                    rejectAllLowConfidence()
                }
                .buttonStyle(.bordered)
                .disabled(lowConfidenceCount == 0)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            
            Divider()
            
            // List
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(filteredCandidates) { candidate in
                        CandidateRowView(
                            candidate: candidate,
                            isSelected: candidate.id == selectedCandidateId,
                            onSelect: { selectedCandidateId = candidate.id }
                        )
                        
                        Divider()
                    }
                }
            }
        }
        .frame(width: 250)
    }
    
    // MARK: - Detail Form Panel
    
    @ViewBuilder
    private var detailFormPanel: some View {
        if let candidate = selectedCandidate {
            ScrollView {
                CandidateDetailForm(candidate: binding(for: candidate))
            }
        } else {
            ContentUnavailableView(
                "Select a Candidate",
                systemImage: "hand.tap",
                description: Text("Select a candidate from the list to view and edit details")
            )
        }
    }
    
    private func binding(for candidate: EditableCandidate) -> Binding<EditableCandidate> {
        Binding(
            get: { candidates.first { $0.id == candidate.id }! },
            set: { newValue in
                if let index = candidates.firstIndex(where: { $0.id == candidate.id }) {
                    candidates[index] = newValue
                }
            }
        )
    }
    
    // MARK: - Source Span Panel
    
    private var sourceSpanPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Source Span")
                    .font(.headline)
                
                Spacer()
                
                Button("Copy") {
                    if let candidate = selectedCandidate {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(candidate.sourceSpan, forType: .string)
                    }
                }
                .buttonStyle(.bordered)
            }
            
            if let candidate = selectedCandidate {
                ScrollView {
                    Text(highlightSourceSpan(candidate.sourceSpan, in: candidate.sourceSpan))
                        .font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                }
                .padding()
                .background(Color(nsColor: .textBackgroundColor))
                .cornerRadius(8)
            } else {
                Spacer()
            }
        }
        .padding()
        .frame(minWidth: 280)
    }
    
    private func highlightSourceSpan(_ span: String, in text: String) -> AttributedString {
        var attributed = AttributedString(text)
        
        if let range = attributed.range(of: span, options: .caseInsensitive) {
            attributed[range].backgroundColor = .yellow.opacity(0.3)
        }
        
        return attributed
    }
    
    // MARK: - Footer
    
    private var footerView: some View {
        HStack {
            Button("Discard All") {
                showingDiscardAlert = true
            }
            .foregroundStyle(.red)
            
            Spacer()
            
            Text("\(acceptedCount) actions to save")
                .foregroundStyle(.secondary)
            
            Button("Cancel") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
            
            Button("Save Actions") {
                saveActions()
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
        }
        .padding()
    }
    
    // MARK: - Computed Properties
    
    private var filteredCandidates: [EditableCandidate] {
        switch filter {
        case .all:
            return candidates
        case .accepted:
            return candidates.filter { $0.status == .accepted }
        case .rejected:
            return candidates.filter { $0.status == .rejected }
        case .lowConfidence:
            return candidates.filter { $0.confidence < 1.0 }
        }
    }
    
    private var selectedCandidate: EditableCandidate? {
        candidates.first { $0.id == selectedCandidateId }
    }
    
    private var acceptedCount: Int {
        candidates.filter { $0.status == .accepted }.count
    }
    
    private var rejectedCount: Int {
        candidates.filter { $0.status == .rejected }.count
    }
    
    private var highConfidenceCount: Int {
        candidates.filter { $0.confidence >= 1.0 && $0.status == .pending }.count
    }
    
    private var lowConfidenceCount: Int {
        candidates.filter { $0.confidence < 1.0 }.count
    }
    
    // MARK: - Actions
    
    private func initializeCandidates() {
        candidates = extractionResult.candidates.map { EditableCandidate(from: $0) }
        
        // Set initial status based on confidence
        for i in candidates.indices {
            if candidates[i].confidence >= 1.0 {
                candidates[i].status = .pending // High confidence, ready to accept
            }
        }
        
        if let first = candidates.first {
            selectedCandidateId = first.id
        }
    }
    
    private func acceptAllHighConfidence() {
        for i in candidates.indices {
            if candidates[i].confidence >= 1.0 {
                candidates[i].status = .accepted
            }
        }
    }
    
    private func rejectAllLowConfidence() {
        for i in candidates.indices {
            if candidates[i].confidence < 1.0 {
                candidates[i].status = .rejected
            }
        }
    }
    
    private func saveActions() {
        let accepted = candidates
            .filter { $0.status == .accepted }
            .map { $0.toAPICandidate() }
        
        let rejected = candidates
            .filter { $0.status == .rejected }
            .map { Rejection(candidate: $0.toAPICandidate(), reason: .validationFailed, originalChunkId: $0.originalCandidate.chunkId) }
        
        onSave(accepted, rejected)
        dismiss()
    }
}

// MARK: - Candidate Row View

struct CandidateRowView: View {
    let candidate: EditableCandidate
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        HStack(spacing: 8) {
            // Status indicator
            statusIndicator
            
            // Method badge
            Text(candidate.method)
                .font(.system(.caption, design: .monospaced))
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(methodColor)
                .cornerRadius(4)
            
            // Path
            Text(candidate.path)
                .font(.system(.caption, design: .monospaced))
                .lineLimit(1)
            
            Spacer()
            
            // Confidence badge
            if candidate.confidence < 1.0 {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help("Low confidence - LLM couldn't accurately bind endpoint to text")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isSelected ? Color.accentColor.opacity(0.2) : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }
    
    private var statusIndicator: some View {
        Group {
            switch candidate.status {
            case .pending:
                Circle()
                    .strokeBorder(Color.gray, lineWidth: 2)
            case .accepted:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            case .rejected:
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.red)
            }
        }
        .frame(width: 20, height: 20)
    }
    
    private var methodColor: Color {
        switch candidate.method.uppercased() {
        case "GET": return .blue
        case "POST": return .green
        case "PUT": return .orange
        case "DELETE": return .red
        case "PATCH": return .purple
        default: return .gray
        }
    }
}

// MARK: - Candidate Detail Form

struct CandidateDetailForm: View {
    @Binding var candidate: EditableCandidate
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Status
            HStack {
                Text("Status")
                    .frame(width: 100, alignment: .trailing)
                
                Picker("Status", selection: $candidate.status) {
                    Text("Pending").tag(CandidateStatus.pending)
                    Text("Accepted").tag(CandidateStatus.accepted)
                    Text("Rejected").tag(CandidateStatus.rejected)
                }
                .pickerStyle(.segmented)
            }
            
            // Method
            HStack {
                Text("Method")
                    .frame(width: 100, alignment: .trailing)
                
                TextField("GET", text: $candidate.method)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 100)
            }
            
            // Path
            HStack(alignment: .top) {
                Text("Path")
                    .frame(width: 100, alignment: .trailing)
                
                TextField("/users/{id}", text: $candidate.path)
                    .textFieldStyle(.roundedBorder)
            }
            
            // Summary
            HStack(alignment: .top) {
                Text("Summary")
                    .frame(width: 100, alignment: .trailing)
                
                TextField("Get user by ID", text: $candidate.summary)
                    .textFieldStyle(.roundedBorder)
            }
            
            // Auth Hint
            HStack(alignment: .top) {
                Text("Auth")
                    .frame(width: 100, alignment: .trailing)
                
                TextField("Bearer token", text: $candidate.authHint)
                    .textFieldStyle(.roundedBorder)
            }
            
            // Parameters
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Parameters")
                        .frame(width: 100, alignment: .trailing)
                    
                    Text("\(candidate.parameters.count) parameters")
                        .foregroundStyle(.secondary)
                }
                
                ForEach(candidate.parameters) { param in
                    HStack {
                        Text(param.name)
                            .font(.system(.caption, design: .monospaced))
                        Text("(\(param.location))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(param.type)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if param.required {
                            Text("required")
                                .font(.caption2)
                                .foregroundStyle(.red)
                        }
                    }
                    .padding(.leading, 108)
                }
            }
            
            // Request Body Schema
            VStack(alignment: .leading, spacing: 8) {
                Text("Request Body Schema")
                    .frame(width: 100, alignment: .trailing)
                
                TextEditor(text: $candidate.requestBodySchema)
                    .font(.system(.caption, design: .monospaced))
                    .frame(height: 150)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )
            }
        }
        .padding()
    }
}

#Preview {
    let sampleCandidates = [
        APICandidate(
            method: "GET",
            path: "/users/{id}",
            summary: "Get user by ID",
            parameters: [
                APIParameter(name: "id", location: "path", type: "string", required: true)
            ],
            sourceSpan: "GET /users/{id} - Get a user by their unique identifier",
            chunkId: UUID()
        ),
        APICandidate(
            method: "POST",
            path: "/users",
            summary: "Create new user",
            parameters: [],
            sourceSpan: "POST /users - Create a new user account",
            confidence: 0.5,
            chunkId: UUID()
        )
    ]
    
    let result = ExtractionResult(candidates: sampleCandidates)
    
    ExtractionReviewView(
        extractionResult: result,
        source: Source(kind: "openapi", baseUrl: "https://api.example.com"),
        onSave: { _, _ in }
    )
    .frame(width: 1000, height: 600)
}