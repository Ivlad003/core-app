import SwiftUI
import CORECore
import SwiftData

// MARK: - Grid Position

public struct GridPosition: Codable, Sendable, Hashable {
    public var x: Int
    public var y: Int
    public var width: Int
    public var height: Int
    
    public init(x: Int = 0, y: Int = 0, width: Int = 4, height: Int = 3) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
    
    public var frame: (row: Int, column: Int, rowSpan: Int, columnSpan: Int) {
        (y, x, height, width)
    }
}

// MARK: - Card Extension

extension Card {
    public var gridPosition: GridPosition {
        get {
            guard let data = position else { return GridPosition() }
            return (try? JSONDecoder().decode(GridPosition.self, from: data)) ?? GridPosition()
        }
        set {
            position = try? JSONEncoder().encode(newValue)
        }
    }
}

// MARK: - Dashboard View

struct DashboardGridView: View {
    @Environment(\.modelContext) private var modelContext
    
    @Bindable var dashboard: Dashboard
    
    @State private var cards: [Card] = []
    @State private var draggedCard: Card?
    @State private var resizingCard: Card?
    @State private var showingAddCards = false
    @State private var visibleRange: Range<Int> = 0..<0
    
    private let gridColumns = 12
    private let cellSize: CGFloat = 80
    private let cellSpacing: CGFloat = 8
    private let softCapWarning = 300
    
    var body: some View {
        VStack(spacing: 0) {
            // Toolbar
            toolbarView
            
            // Soft cap warning
            if cards.count > softCapWarning {
                softCapBanner
            }
            
            // Grid content
            ScrollView {
                gridContent
                    .padding()
            }
        }
        .onAppear {
            loadCards()
        }
        .sheet(isPresented: $showingAddCards) {
            ActionPickerView(
                project: dashboard.project ?? Project(name: "Default"),
                onAddToDashboard: addCardsToDashboard
            )
        }
    }
    
    // MARK: - Toolbar
    
    private var toolbarView: some View {
        HStack {
            Text(dashboard.name)
                .font(.title2)
                .fontWeight(.semibold)
            
            Spacer()
            
            Text("\(cards.count) cards")
                .foregroundStyle(.secondary)
            
            Divider()
                .frame(height: 20)
            
            Button {
                showingAddCards = true
            } label: {
                Label("Add Cards", systemImage: "plus")
            }
            .buttonStyle(.bordered)
        }
        .padding()
    }
    
    private var softCapBanner: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(.yellow)
            
            Text("This dashboard has \(cards.count) cards. Consider splitting it into multiple dashboards for better performance.")
                .font(.caption)
            
            Spacer()
        }
        .padding()
        .background(Color.yellow.opacity(0.1))
    }
    
    // MARK: - Grid Content
    
    private var gridContent: some View {
        GeometryReader { geometry in
            let availableWidth = geometry.size.width - CGFloat(gridColumns - 1) * cellSpacing
            let columnWidth = availableWidth / CGFloat(gridColumns)
            
            ZStack(alignment: .topLeading) {
                // Grid background (optional, for visual reference)
                gridBackground(columnWidth: columnWidth)
                
                // Cards
                ForEach(cards) { card in
                    CardGridItem(
                        card: card,
                        columnWidth: columnWidth,
                        cellSpacing: cellSpacing,
                        cellSize: cellSize,
                        gridColumns: gridColumns,
                        onDragStart: { draggedCard = card },
                        onDragEnd: { position in
                            handleDragEnd(card: card, newPosition: position)
                        },
                        onResizeStart: { resizingCard = card },
                        onResizeEnd: { newSize in
                            handleResizeEnd(card: card, newSize: newSize)
                        }
                    )
                }
            }
            .frame(minHeight: calculateGridHeight())
        }
    }
    
    private func gridBackground(columnWidth: CGFloat) -> some View {
        HStack(spacing: cellSpacing) {
            ForEach(0..<gridColumns, id: \.self) { _ in
                Rectangle()
                    .fill(Color.gray.opacity(0.05))
                    .frame(width: columnWidth)
            }
        }
        .allowsHitTesting(false)
    }
    
    // MARK: - Grid Calculations
    
    private func calculateGridHeight() -> CGFloat {
        let maxY = cards.map { $0.gridPosition.y + $0.gridPosition.height }.max() ?? 0
        return CGFloat(maxY + 2) * (cellSize + cellSpacing)
    }
    
    // MARK: - Actions
    
    private func loadCards() {
        cards = dashboard.cards
    }
    
    private func addCardsToDashboard(_ actions: [Action], _ dashboard: Dashboard) {
        for (index, action) in actions.enumerated() {
            let card = Card(
                displayName: action.summary,
                position: encodePosition(findNextAvailablePosition(startingIndex: index))
            )
            card.action = action
            card.dashboard = dashboard
            modelContext.insert(card)
        }
        
        try? modelContext.save()
        loadCards()
    }
    
    private func findNextAvailablePosition(startingIndex: Int) -> GridPosition {
        // Simple algorithm: place cards in a grid pattern
        let column = (startingIndex * 4) % gridColumns
        let row = (startingIndex * 4) / gridColumns * 3
        return GridPosition(x: column, y: row, width: 4, height: 3)
    }
    
    private func encodePosition(_ pos: GridPosition) -> Data? {
        try? JSONEncoder().encode(pos)
    }
    
    private func handleDragEnd(card: Card, newPosition: GridPosition) {
        card.gridPosition = newPosition
        saveLayout()
    }
    
    private func handleResizeEnd(card: Card, newSize: GridPosition) {
        var pos = card.gridPosition
        pos.width = newSize.width
        pos.height = newSize.height
        card.gridPosition = pos
        saveLayout()
    }
    
    private func saveLayout() {
        // Debounced auto-save is handled elsewhere (12-01)
        dashboard.layout = encodeCardOrder()
        try? modelContext.save()
    }
    
    private func encodeCardOrder() -> Data? {
        let order = cards.map { $0.id }
        return try? JSONEncoder().encode(order)
    }
}

// MARK: - Card Grid Item

struct CardGridItem: View {
    @Bindable var card: Card
    let columnWidth: CGFloat
    let cellSpacing: CGFloat
    let cellSize: CGFloat
    let gridColumns: Int
    
    let onDragStart: () -> Void
    let onDragEnd: (GridPosition) -> Void
    let onResizeStart: () -> Void
    let onResizeEnd: (GridPosition) -> Void
    
    @State private var dragOffset: CGSize = .zero
    @State private var isDragging = false
    @State private var isVisible = false
    
    var body: some View {
        let position = card.gridPosition
        let x = CGFloat(position.x) * (columnWidth + cellSpacing)
        let y = CGFloat(position.y) * (cellSize + cellSpacing)
        let width = CGFloat(position.width) * columnWidth + CGFloat(position.width - 1) * cellSpacing
        let height = CGFloat(position.height) * cellSize + CGFloat(position.height - 1) * cellSpacing
        
        VStack(spacing: 0) {
            // Header (always visible)
            CardHeaderView(card: card)
            
            // Body (lazy loaded)
            if isVisible {
                CardBodyPlaceholder(card: card)
            }
        }
        .frame(width: width + (isDragging ? dragOffset.width : 0),
               height: height + (isDragging ? dragOffset.height : 0))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
        )
        .shadow(color: .black.opacity(isDragging ? 0.2 : 0.05), radius: isDragging ? 8 : 2)
        .background(Color(nsColor: .controlBackgroundColor))
        .position(
            x: x + width / 2,
            y: y + height / 2
        )
        .gesture(dragGesture(position: position))
        .overlay(alignment: .bottomTrailing) {
            // Resize handle
            if isVisible {
                resizeHandle
            }
        }
        .onAppear {
            // Lazy mount: only mark visible when in viewport
            DispatchQueue.main.async {
                isVisible = true
            }
        }
        .onDisappear {
            isVisible = false
        }
    }
    
    private var resizeHandle: some View {
        Image(systemName: "arrow.up.left.and.arrow.down.right")
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(4)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(Circle())
            .offset(x: -8, y: -8)
    }
    
    private func dragGesture(position: GridPosition) -> some Gesture {
        DragGesture()
            .onChanged { value in
                if !isDragging {
                    isDragging = true
                    onDragStart()
                }
                dragOffset = value.translation
            }
            .onEnded { value in
                isDragging = false
                let translation = value.translation
                
                // Calculate new grid position
                let columnShift = Int(translation.width / (columnWidth + cellSpacing))
                let rowShift = Int(translation.height / (cellSize + cellSpacing))
                
                var newPos = position
                newPos.x = max(0, min(gridColumns - position.width, position.x + columnShift))
                newPos.y = max(0, position.y + rowShift)
                
                dragOffset = .zero
                onDragEnd(newPos)
            }
    }
}

// MARK: - Card Header View

struct CardHeaderView: View {
    @Bindable var card: Card
    
    var body: some View {
        HStack(spacing: 8) {
            // Method badge
            if let action = card.action {
                MethodBadge(method: action.method)
            }
            
            // Display name
            Text(card.displayName ?? card.action?.summary ?? "Card")
                .font(.headline)
                .lineLimit(1)
            
            Spacer()
            
            // Status indicator
            if card.isOrphan {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
        }
        .padding(8)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.8))
    }
}

// MARK: - Card Body Placeholder

struct CardBodyPlaceholder: View {
    let card: Card
    
    var body: some View {
        VStack {
            if let action = card.action {
                Text(action.path)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                
                Spacer()
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Dashboard Grid View Model

@MainActor
final class DashboardGridViewModel: ObservableObject {
    @Published var dashboard: Dashboard?
    @Published var cards: [Card] = []
    @Published var isLoading = false
    
    func loadDashboard(_ dashboard: Dashboard) {
        self.dashboard = dashboard
        self.cards = dashboard.cards
    }
    
    func addCard(from action: Action) {
        guard let dashboard = dashboard else { return }
        
        let card = Card(
            displayName: action.summary,
            position: try? JSONEncoder().encode(GridPosition())
        )
        card.action = action
        card.dashboard = dashboard
        
        cards.append(card)
    }
    
    func removeCard(_ card: Card) {
        cards.removeAll { $0.id == card.id }
    }
    
    func updateCardPosition(_ card: Card, position: GridPosition) {
        if let index = cards.firstIndex(where: { $0.id == card.id }) {
            cards[index].gridPosition = position
        }
    }
    
    func moveCard(from source: IndexSet, to destination: Int) {
        cards.move(fromOffsets: source, toOffset: destination)
        saveLayout()
    }
    
    private func saveLayout() {
        guard let dashboard = dashboard else { return }
        let order = cards.map { $0.id }
        dashboard.layout = try? JSONEncoder().encode(order)
    }
}