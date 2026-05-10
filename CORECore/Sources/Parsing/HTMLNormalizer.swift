import Foundation
import SwiftSoup

// MARK: - Section Tree

/// Represents the hierarchy of headings in a document
public struct SectionTree: Sendable {
    public let root: SectionNode
    
    public init(root: SectionNode = SectionNode(title: "Root", level: 0)) {
        self.root = root
    }
}

/// A node in the section hierarchy
public final class SectionNode: Sendable, Identifiable {
    public let id: UUID
    public let title: String
    public let level: Int // 1 = H1, 2 = H2, etc.
    public var children: [SectionNode]
    public weak var parent: SectionNode?
    
    public init(id: UUID = UUID(), title: String, level: Int, parent: SectionNode? = nil) {
        self.id = id
        self.title = title
        self.level = level
        self.children = []
        self.parent = parent
    }
    
    /// Get the full path of section titles
    public var path: [String] {
        var result = parent?.path ?? []
        result.append(title)
        return result
    }
}

// MARK: - Text Range

/// Range in the original text
public struct TextRange: Hashable, Sendable {
    public let start: Int
    public let end: Int
    
    public init(start: Int, end: Int) {
        self.start = start
        self.end = end
    }
    
    public var length: Int { end - start }
}

// MARK: - Chunk

/// A chunk of text for LLM processing
public struct Chunk: Sendable, Identifiable {
    public let id: UUID
    public let text: String
    public let sectionPath: [String]
    public let originalSpan: TextRange
    public let tokenEstimate: Int
    public let index: Int
    public let totalChunks: Int
    
    public init(
        id: UUID = UUID(),
        text: String,
        sectionPath: [String],
        originalSpan: TextRange,
        tokenEstimate: Int,
        index: Int = 0,
        totalChunks: Int = 1
    ) {
        self.id = id
        self.text = text
        self.sectionPath = sectionPath
        self.originalSpan = originalSpan
        self.tokenEstimate = tokenEstimate
        self.index = index
        self.totalChunks = totalChunks
    }
}

// MARK: - HTML Normalizer

/// Actor for normalizing HTML to clean text for LLM processing
public actor HTMLNormalizer {
    
    public static let shared = HTMLNormalizer()
    
    private let keepCodeBlocks: Bool
    private let preserveWhitespace: Bool
    
    public init(keepCodeBlocks: Bool = true, preserveWhitespace: Bool = true) {
        self.keepCodeBlocks = keepCodeBlocks
        self.preserveWhitespace = preserveWhitespace
    }
    
    /// Normalize HTML to clean text
    /// - Parameter html: Raw HTML input
    /// - Returns: Normalized text with markdown formatting
    public func normalize(_ html: String) throws -> String {
        let document = try SwiftSoup.parse(html)
        
        // Remove comments
        try document.select("comment").remove()
        
        // Remove noscript
        try document.select("noscript").remove()
        
        // Remove scripts and styles
        try document.select("script, style").remove()
        
        // Remove navigation, footer, header
        try document.select("nav, footer, header, aside").remove()
        
        // Remove data attributes
        for element in try document.select("[data-*]") {
            for attr in try element.getAttributes()?.asList() ?? [] {
                if attr.getKey().starts(with: "data-") {
                    try element.removeAttr(attr.getKey())
                }
            }
        }
        
        // Remove inline styles
        try document.select("[style]").removeAttr("style")
        
        // Remove class attributes (keep class for code block detection)
        for element in try document.select("*") {
            let className = try? element.className()
            let hasClass = !(className?.isEmpty ?? true)
            if hasClass {
                let tagName = try element.tagName()
                if tagName != "code" && tagName != "pre" {
                    try element.removeAttr("class")
                }
            }
        }
        
        var result = ""
        
        // Convert headings
        for tag in ["h1", "h2", "h3", "h4", "h5", "h6"] {
            for element in try document.select(tag) {
                let text = try element.text()
                if !text.isEmpty {
                    let prefix = String(repeating: "#", count: Int(tag.dropFirst())!)
                    result += "\n\n\(prefix) \(text)\n\n"
                }
            }
        }
        
        // Convert paragraphs
        for element in try document.select("p") {
            let text = try element.text()
            if !text.isEmpty {
                result += "\(text)\n\n"
            }
        }
        
        // Convert lists
        for element in try document.select("ul, ol") {
            for (index, item) in try element.select("li").array().enumerated() {
                let text = try item.text()
                let prefix = try element.tagName() == "ul" ? "• " : "\(index + 1). "
                result += "\(prefix)\(text)\n"
            }
            result += "\n"
        }
        
        // Convert code blocks (pre/code)
        if keepCodeBlocks {
            for element in try document.select("pre, code") {
                let code = try element.text()
                let tagName = try element.tagName()
                if tagName == "pre" || (try element.parent()?.tagName() != "pre") {
                    result += "\n```\n\(code)\n```\n\n"
                }
            }
        }
        
        // Convert tables to markdown
        for element in try document.select("table") {
            result += try convertTableToMarkdown(element)
        }
        
        // Convert divs to sections
        for element in try document.select("div") {
            let text = try element.text()
            if !text.isEmpty && text.count > 20 {
                result += "\n---\n\(text)\n---\n"
            }
        }
        
        // Get remaining text
        let bodyText = try document.body()?.text() ?? ""
        if bodyText.isEmpty {
            result += try document.text()
        }
        
        return cleanupWhitespace(result)
    }
    
    /// Normalize with section tree extraction
    public func normalizeWithSections(_ html: String) throws -> (text: String, sectionTree: SectionTree) {
        let document = try SwiftSoup.parse(html)
        
        // Build section tree from headings
        let sectionTree = SectionTree()
        var currentNode = sectionTree.root
        var headingStack: [SectionNode] = [sectionTree.root]
        
        for tag in ["h1", "h2", "h3", "h4", "h5", "h6"] {
            for element in try document.select(tag) {
                let text = try element.text()
                let level = Int(tag.dropFirst())!
                
                let newNode = SectionNode(title: text, level: level)
                
                // Find parent
                while headingStack.count > 1 && headingStack.last!.level >= level {
                    headingStack.removeLast()
                }
                
                newNode.parent = headingStack.last
                headingStack.last?.children.append(newNode)
                headingStack.append(newNode)
                
                currentNode = newNode
            }
        }
        
        // Now normalize the content
        let normalizedText = try normalize(html)
        
        return (normalizedText, sectionTree)
    }
    
    // MARK: - Private
    
    private func convertTableToMarkdown(_ table: Element) throws -> String {
        var markdown = "\n\n| "
        
        // Header row
        let headers = try table.select("thead th, thead td")
        for (index, header) in headers.array().enumerated() {
            markdown += try header.text()
            if index < headers.array().count - 1 {
                markdown += " | "
            }
        }
        markdown += " |\n| "
        
        // Header separator
        for _ in headers.array() {
            markdown += "--- | "
        }
        markdown += "\n"
        
        // Body rows
        let rows = try table.select("tbody tr")
        for row in rows.array() {
            let cells = try row.select("td, th")
            for (index, cell) in cells.array().enumerated() {
                markdown += try cell.text().replacingOccurrences(of: "|", with: "\\|")
                if index < cells.array().count - 1 {
                    markdown += " | "
                }
            }
            markdown += " |\n"
        }
        
        return markdown + "\n"
    }
    
    private func cleanupWhitespace(_ text: String) -> String {
        var result = text
        
        // Replace multiple newlines with double newline
        result = result.replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
        
        // Replace multiple spaces with single space
        result = result.replacingOccurrences(of: "  +", with: " ", options: .regularExpression)
        
        // Trim leading/trailing whitespace
        result = result.trimmingCharacters(in: .whitespacesAndNewlines)
        
        return result
    }
}

// MARK: - Chunker

/// Actor for chunking text into LLM-processable pieces
public actor Chunker {
    
    public static let shared = Chunker()
    
    /// Target chunk size in tokens (with 20% buffer for overestimation)
    private let targetChunkTokens = 4000
    private let minChunkTokens = 1500
    private let charPerToken = 4 // Conservative estimate
    
    public init() {}
    
    /// Chunk normalized text
    /// - Parameters:
    ///   - text: Normalized text to chunk
    ///   - sectionTree: Optional section hierarchy
    /// - Returns: Array of chunks
    public func chunk(_ text: String, sectionTree: SectionTree? = nil) -> [Chunk] {
        var chunks: [Chunk] = []
        
        // Split by double newlines to preserve paragraphs
        let paragraphs = text.components(separatedBy: "\n\n")
        
        var currentChunk = ""
        var currentTokens = 0
        var chunkStart = 0
        var chunkIndex = 0
        
        for paragraph in paragraphs {
            let paragraphTokens = estimateTokens(paragraph)
            
            // Check if paragraph alone exceeds max
            if paragraphTokens > targetChunkTokens {
                // Flush current chunk
                if !currentChunk.isEmpty {
                    let span = TextRange(start: chunkStart, end: chunkStart + currentChunk.count)
                    let sectionPath = sectionTree?.root.path ?? []
                    
                    chunks.append(Chunk(
                        text: currentChunk,
                        sectionPath: sectionPath,
                        originalSpan: span,
                        tokenEstimate: currentTokens,
                        index: chunkIndex,
                        totalChunks: 0 // Will be updated
                    ))
                    chunkIndex += 1
                    currentChunk = ""
                    currentTokens = 0
                    chunkStart = text.distance(from: text.startIndex, to: currentChunk.startIndex)
                }
                
                // Split large paragraph
                let subChunks = splitLargeParagraph(paragraph, sectionTree: sectionTree)
                for (index, subChunk) in subChunks.enumerated() {
                    let offset = text.distance(from: text.startIndex, to: paragraph.startIndex)
                    chunks.append(Chunk(
                        text: subChunk.text,
                        sectionPath: sectionTree?.root.path ?? [],
                        originalSpan: TextRange(start: offset + subChunk.start, end: offset + subChunk.end),
                        tokenEstimate: subChunk.tokens,
                        index: chunkIndex + index,
                        totalChunks: 0
                    ))
                }
                chunkIndex += subChunks.count
                continue
            }
            
            // Check if adding this paragraph exceeds target
            if currentTokens + paragraphTokens > targetChunkTokens && currentTokens >= minChunkTokens {
                // Flush current chunk
                let span = TextRange(start: chunkStart, end: chunkStart + currentChunk.count)
                let sectionPath = sectionTree?.root.path ?? []
                
                chunks.append(Chunk(
                    text: currentChunk,
                    sectionPath: sectionPath,
                    originalSpan: span,
                    tokenEstimate: currentTokens,
                    index: chunkIndex,
                    totalChunks: 0
                ))
                chunkIndex += 1
                currentChunk = ""
                currentTokens = 0
                chunkStart = text.distance(from: text.startIndex, to: paragraph.startIndex)
            }
            
            // Add paragraph to current chunk
            if currentChunk.isEmpty {
                currentChunk = paragraph
            } else {
                currentChunk += "\n\n" + paragraph
            }
            currentTokens += paragraphTokens
        }
        
        // Flush remaining chunk
        if !currentChunk.isEmpty {
            let span = TextRange(start: chunkStart, end: chunkStart + currentChunk.count)
            chunks.append(Chunk(
                text: currentChunk,
                sectionPath: sectionTree?.root.path ?? [],
                originalSpan: span,
                tokenEstimate: currentTokens,
                index: chunkIndex,
                totalChunks: 0
            ))
        }
        
        // Update totalChunks
        let total = chunks.count
        return chunks.map { chunk in
            Chunk(
                id: chunk.id,
                text: chunk.text,
                sectionPath: chunk.sectionPath,
                originalSpan: chunk.originalSpan,
                tokenEstimate: chunk.tokenEstimate,
                index: chunk.index,
                totalChunks: total
            )
        }
    }
    
    /// Estimate token count (pessimistic - overestimates by 20%)
    public func estimateTokens(_ text: String) -> Int {
        // Approximate: 1 token ≈ 4 characters, with 20% buffer
        let baseEstimate = text.count / charPerToken
        return Int(Double(baseEstimate) * 1.2)
    }
    
    // MARK: - Private
    
    private struct ParagraphPiece {
        let text: String
        let start: Int
        let end: Int
        let tokens: Int
    }
    
    private func splitLargeParagraph(_ paragraph: String, sectionTree: SectionTree?) -> [ParagraphPiece] {
        var pieces: [ParagraphPiece] = []
        let maxSize = targetChunkTokens * charPerToken
        
        if paragraph.count <= maxSize {
            pieces.append(ParagraphPiece(
                text: paragraph,
                start: 0,
                end: paragraph.count,
                tokens: estimateTokens(paragraph)
            ))
            return pieces
        }
        
        // Split by sentences or lines
        let sentences = paragraph.components(separatedBy: CharacterSet(charactersIn: ".!?\n"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        
        var currentPiece = ""
        var currentStart = 0
        var position = 0
        
        for sentence in sentences {
            if currentPiece.count + sentence.count > maxSize && !currentPiece.isEmpty {
                pieces.append(ParagraphPiece(
                    text: currentPiece,
                    start: currentStart,
                    end: position,
                    tokens: estimateTokens(currentPiece)
                ))
                currentPiece = sentence
                currentStart = position
            } else {
                if currentPiece.isEmpty {
                    currentPiece = sentence
                    currentStart = position
                } else {
                    currentPiece += ". " + sentence
                }
            }
            position += sentence.count + 2
        }
        
        if !currentPiece.isEmpty {
            pieces.append(ParagraphPiece(
                text: currentPiece,
                start: currentStart,
                end: paragraph.count,
                tokens: estimateTokens(currentPiece)
            ))
        }
        
        return pieces
    }
}