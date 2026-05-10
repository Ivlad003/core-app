import SwiftUI
import CORECore
import SwiftSoup

// MARK: - Section Info

struct SectionInfo: Identifiable {
    let id: UUID
    let title: String
    let level: Int
    var tokenEstimate: Int
    var isSelected: Bool
    var children: [SectionInfo]
    
    init(
        id: UUID = UUID(),
        title: String,
        level: Int,
        tokenEstimate: Int = 0,
        isSelected: Bool = true,
        children: [SectionInfo] = []
    ) {
        self.id = id
        self.title = title
        self.level = level
        self.tokenEstimate = tokenEstimate
        self.isSelected = isSelected
        self.children = children
    }
    
    var totalTokens: Int {
        tokenEstimate + children.reduce(0) { $0 + $1.totalTokens }
    }
}

// MARK: - Crawl Preview View

struct CrawlPreviewView: View {
    let pages: [FetchedPage]
    let estimatedTokens: Int
    let estimatedCost: Double
    let onProceed: () -> Void
    let onBack: () -> Void
    
    @State private var selectedUrls: Set<UUID> = []
    @State private var acknowledgedCost = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerView
            
            Divider()
            
            // Page list
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(pages) { page in
                        PageRowView(
                            page: page,
                            isSelected: selectedUrls.contains(page.id),
                            onToggle: { toggleSelection(page) }
                        )
                        Divider()
                    }
                }
            }
            
            Divider()
            
            // Footer
            footerView
        }
    }
    
    private var headerView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Crawl Preview")
                .font(.title2)
                .fontWeight(.semibold)
            
            HStack {
                Label("\(pages.count) pages", systemImage: "doc.text")
                Spacer()
                Label("~\(estimatedTokens.formatted()) tokens", systemImage: "number")
                Text("•")
                Text("~\(String(format: "$%.4f", estimatedCost))")
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding()
    }
    
    private var footerView: some View {
        HStack {
            Button("Back") {
                onBack()
            }
            
            Spacer()
            
            Toggle("I understand the cost", isOn: $acknowledgedCost)
                .toggleStyle(.checkbox)
            
            Button("Proceed (\(selectedUrls.count) pages)") {
                onProceed()
            }
            .buttonStyle(.borderedProminent)
            .disabled(selectedUrls.isEmpty || !acknowledgedCost)
        }
        .padding()
    }
    
    private func toggleSelection(_ page: FetchedPage) {
        if selectedUrls.contains(page.id) {
            selectedUrls.remove(page.id)
        } else {
            selectedUrls.insert(page.id)
        }
    }
}

// MARK: - Page Row View

struct PageRowView: View {
    let page: FetchedPage
    let isSelected: Bool
    let onToggle: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            Toggle("", isOn: .init(
                get: { isSelected },
                set: { _ in onToggle() }
            ))
            .labelsHidden()
            
            VStack(alignment: .leading, spacing: 4) {
                Text(page.url.lastPathComponent.isEmpty ? "/" : page.url.lastPathComponent)
                    .font(.system(.body, design: .monospaced))
                    .lineLimit(1)
                
                Text(page.url.host ?? "")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            
            Spacer()
            
            if page.isSuccess {
                Text("\(page.htmlRaw.count / 1024) KB")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                Text(page.error ?? "Error")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(isSelected ? Color.accentColor.opacity(0.1) : Color.clear)
    }
}

// MARK: - Section Picker View

struct SectionPickerView: View {
    let pages: [FetchedPage]
    let onExtract: ([FetchedPage]) -> Void
    let onBack: () -> Void
    let onCancel: () -> Void
    
    @State private var sections: [SectionInfo] = []
    @State private var isLoading = true
    @State private var selectedPages: Set<UUID> = []
    @State private var selectAll = true
    
    var body: some View {
        VStack(spacing: 0) {
            if isLoading {
                loadingView
            } else {
                contentView
            }
        }
        .onAppear {
            loadSections()
        }
    }
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView("Extracting sections...")
            Text("Analyzing document structure")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    @ViewBuilder
    private var contentView: some View {
        VStack(spacing: 0) {
            // Header
            headerView
            
            Divider()
            
            // Main content
            HStack(spacing: 0) {
                // Page list
                pageListPanel
                
                Divider()
                
                // Section tree
                sectionTreePanel
            }
            
            Divider()
            
            // Footer
            footerView
        }
    }
    
    private var headerView: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Section Picker")
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Text("\(totalSelectedTokens.formatted()) tokens • \(String(format: "$%.4f", estimatedCost))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Button(selectAll ? "Deselect All" : "Select All") {
                selectAll.toggle()
                toggleAllSections(selectAll)
            }
            .buttonStyle(.bordered)
        }
        .padding()
    }
    
    private var pageListPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pages")
                .font(.headline)
                .padding(.horizontal)
                .padding(.top)
            
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(pages) { page in
                        PageCheckRow(
                            page: page,
                            isSelected: selectedPages.contains(page.id),
                            onToggle: { togglePage(page) }
                        )
                        Divider()
                    }
                }
            }
        }
        .frame(width: 250)
    }
    
    private var sectionTreePanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sections")
                .font(.headline)
                .padding(.horizontal)
                .padding(.top)
            
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach($sections) { $section in
                        SectionRowView(section: $section, onToggle: { toggleSection(section) })
                    }
                }
                .padding(.horizontal)
            }
        }
    }
    
    private var footerView: some View {
        HStack {
            Button("Cancel") {
                onCancel()
            }
            .foregroundStyle(.red)
            
            Spacer()
            
            Button("Back") {
                onBack()
            }
            
            Button("Extract (\(selectedPageCount) pages, \(totalSelectedTokens.formatted()) tokens)") {
                extractSelected()
            }
            .buttonStyle(.borderedProminent)
            .disabled(selectedPageCount == 0 || totalSelectedTokens == 0)
        }
        .padding()
    }
    
    private var totalSelectedTokens: Int {
        sections.reduce(0) { $0 + ($1.isSelected ? $1.totalTokens : 0) }
    }
    
    private var estimatedCost: Double {
        // GPT-4o pricing: $5/1M input tokens
        Double(totalSelectedTokens) / 1_000_000 * 5.0
    }
    
    private var selectedPageCount: Int {
        selectedPages.count
    }
    
    // MARK: - Actions
    
    private func loadSections() {
        Task {
            var allSections: [SectionInfo] = []
            
            for page in pages {
                let pageSections = extractSections(from: page)
                if !pageSections.isEmpty {
                    var pageInfo = SectionInfo(
                        title: page.url.lastPathComponent,
                        level: 0,
                        tokenEstimate: estimateTokens(page.htmlRaw)
                    )
                    pageInfo.children = pageSections
                    allSections.append(pageInfo)
                    selectedPages.insert(page.id)
                }
            }
            
            await MainActor.run {
                sections = allSections
                isLoading = false
            }
        }
    }
    
    private func extractSections(from page: FetchedPage) -> [SectionInfo] {
        var sections: [SectionInfo] = []
        
        do {
            let document = try SwiftSoup.parse(page.htmlRaw)
            
            for tag in ["h1", "h2", "h3", "h4"] {
                let elements = try document.select(tag)
                
                for element in elements.array() {
                    let title = try element.text()
                    if !title.isEmpty {
                        let level = Int(tag.dropFirst())!
                        let tokenEstimate = estimateTokens(title)
                        
                        sections.append(SectionInfo(
                            title: title,
                            level: level,
                            tokenEstimate: tokenEstimate,
                            isSelected: true
                        ))
                    }
                }
            }
        } catch {
            // Ignore parsing errors
        }
        
        return sections
    }
    
    private func estimateTokens(_ text: String) -> Int {
        // Rough estimate: 4 chars per token
        return text.count / 4
    }
    
    private func togglePage(_ page: FetchedPage) {
        if selectedPages.contains(page.id) {
            selectedPages.remove(page.id)
        } else {
            selectedPages.insert(page.id)
        }
    }
    
    private func toggleSection(_ section: SectionInfo) {
        if let index = sections.firstIndex(where: { $0.id == section.id }) {
            sections[index].isSelected.toggle()
        }
    }
    
    private func toggleAllSections(_ selected: Bool) {
        for i in sections.indices {
            sections[i].isSelected = selected
            for j in sections[i].children.indices {
                sections[i].children[j].isSelected = selected
            }
        }
    }
    
    private func extractSelected() {
        let selectedFetchedPages = pages.filter { selectedPages.contains($0.id) }
        onExtract(selectedFetchedPages)
    }
}

// MARK: - Page Check Row

struct PageCheckRow: View {
    let page: FetchedPage
    let isSelected: Bool
    let onToggle: () -> Void
    
    var body: some View {
        HStack(spacing: 8) {
            Toggle("", isOn: .init(
                get: { isSelected },
                set: { _ in onToggle() }
            ))
            .labelsHidden()
            
            VStack(alignment: .leading, spacing: 2) {
                Text(page.url.lastPathComponent.isEmpty ? "/" : page.url.lastPathComponent)
                    .font(.system(.caption, design: .monospaced))
                    .lineLimit(1)
            }
            
            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }
}

// MARK: - Section Row View

struct SectionRowView: View {
    @Binding var section: SectionInfo
    let onToggle: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                // Indentation
                if section.level > 0 {
                    Spacer()
                        .frame(width: CGFloat(section.level - 1) * 16)
                }
                
                Toggle("", isOn: $section.isSelected)
                    .labelsHidden()
                    .scaleEffect(0.8)
                
                Text(section.title)
                    .font(.system(.caption, design: .default))
                    .lineLimit(2)
                
                Spacer()
                
                Text("~\(section.totalTokens) tok")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            
            // Children
            ForEach($section.children) { $child in
                SectionRowView(section: $child, onToggle: onToggle)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Smart Selection

extension SectionPickerView {
    private func smartSelect() {
        let keywords = ["endpoint", "request", "response", "parameter", "authentication", "authorization"]
        
        for i in sections.indices {
            let title = sections[i].title.lowercased()
            let shouldSelect = keywords.contains { title.contains($0) }
            
            sections[i].isSelected = shouldSelect
            for j in sections[i].children.indices {
                let childTitle = sections[i].children[j].title.lowercased()
                sections[i].children[j].isSelected = keywords.contains { childTitle.contains($0) }
            }
        }
    }
}

#Preview {
    let samplePages = [
        FetchedPage(
            url: URL(string: "https://api.example.com/users")!,
            htmlRaw: "<html><body><h1>Users API</h1><h2>List Users</h2><h3>Request</h3></body></html>",
            contentHash: "abc"
        ),
        FetchedPage(
            url: URL(string: "https://api.example.com/orders")!,
            htmlRaw: "<html><body><h1>Orders API</h1></body></html>",
            contentHash: "def"
        )
    ]
    
    SectionPickerView(
        pages: samplePages,
        onExtract: { _ in },
        onBack: {},
        onCancel: {}
    )
    .frame(width: 800, height: 500)
}