import Foundation
import SwiftSoup

// MARK: - Crawl Mode

public enum CrawlMode: Codable, Sendable {
    case singlePage
    case sitemap
    case breadthFirst(maxDepth: Int)
    
    public static func breadthFirst() -> CrawlMode {
        .breadthFirst(maxDepth: 1)
    }
}

// MARK: - Fetched Page

public struct FetchedPage: Sendable, Identifiable {
    public let id: UUID
    public let url: URL
    public let htmlRaw: String
    public let contentHash: String
    public let fetchedAt: Date
    public let error: String?
    
    public init(
        id: UUID = UUID(),
        url: URL,
        htmlRaw: String,
        contentHash: String,
        fetchedAt: Date = Date(),
        error: String? = nil
    ) {
        self.id = id
        self.url = url
        self.htmlRaw = htmlRaw
        self.contentHash = contentHash
        self.fetchedAt = fetchedAt
        self.error = error
    }
    
    public var isSuccess: Bool { error == nil }
}

// MARK: - Robots.txt Rule

struct RobotsRule: Sendable {
    let pattern: String
    let allows: Bool
    
    func matches(_ path: String) -> Bool {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else {
            return false
        }
        let range = NSRange(path.startIndex..<path.endIndex, in: path)
        return regex.firstMatch(in: path, options: [], range: range) != nil
    }
}

struct RobotsParser: Sendable {
    let rules: [RobotsRule]
    
    init(content: String) {
        var currentUserAgent = "*"
        var allRules: [RobotsRule] = []
        var currentAllows: [RobotsRule] = []
        var currentDisallows: [RobotsRule] = []
        
        for line in content.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            
            if trimmed.isEmpty || trimmed.hasPrefix("#") {
                continue
            }
            
            let parts = trimmed.split(separator: ":", maxSplits: 1)
            guard parts.count == 2 else { continue }
            
            let key = String(parts[0]).lowercased().trimmingCharacters(in: .whitespaces)
            let value = String(parts[1]).trimmingCharacters(in: .whitespaces)
            
            switch key {
            case "user-agent":
                if currentUserAgent != "*" {
                    // Save previous rules
                    allRules.append(contentsOf: currentAllows)
                    allRules.append(contentsOf: currentDisallows)
                    currentAllows = []
                    currentDisallows = []
                }
                currentUserAgent = value
                
            case "allow":
                if currentUserAgent == "*" || currentUserAgent.lowercased() == "core" {
                    currentAllows.append(RobotsRule(pattern: value, allows: true))
                }
                
            case "disallow":
                if currentUserAgent == "*" || currentUserAgent.lowercased() == "core" {
                    currentDisallows.append(RobotsRule(pattern: value, allows: false))
                }
                
            default:
                break
            }
        }
        
        self.rules = allRules + currentAllows + currentDisallows
    }
    
    func isAllowed(_ path: String) -> Bool {
        var allowed = true
        
        for rule in rules {
            if rule.matches(path) {
                allowed = rule.allows
            }
        }
        
        return allowed
    }
}

// MARK: - URL Crawler

public actor URLCrawler {
    
    public static let shared = URLCrawler()
    
    private let userAgent = "CORE/1.0 (+https://core.app/bot)"
    private let rateLimitDelay: TimeInterval = 1.0
    private let maxConcurrent = 3
    
    private var lastRequestTime: [String: Date] = [:]
    private var robotsCache: [String: RobotsParser] = [:]
    private var fetchedCache: [String: FetchedPage] = [:]
    
    public init() {}
    
    /// Crawl URLs based on mode
    public func crawl(
        seedUrl: URL,
        mode: CrawlMode,
        depth: Int = 1
    ) async throws -> [FetchedPage] {
        let host = seedUrl.host ?? ""
        
        // Load robots.txt
        await loadRobotsTxt(for: host)
        
        switch mode {
        case .singlePage:
            if let page = try? await fetchPage(url: seedUrl) {
                return [page]
            }
            return []
            
        case .sitemap:
            return try await crawlSitemap(seedUrl: seedUrl)
            
        case .breadthFirst(let maxDepth):
            return try await crawlBreadthFirst(seedUrl: seedUrl, maxDepth: maxDepth)
        }
    }
    
    /// Get cached pages
    public func getCachedPages(urls: [URL]) -> [FetchedPage] {
        urls.compactMap { url in
            let key = cacheKey(for: url)
            return fetchedCache[key]
        }
    }
    
    /// Estimate tokens for pages
    public func estimateTokens(for pages: [FetchedPage]) -> Int {
        pages.reduce(0) { $0 + estimateTokensForPage($1) }
    }
    
    /// Estimate tokens for a single page
    private func estimateTokensForPage(_ page: FetchedPage) -> Int {
        // Rough estimate: ~4 characters per token
        return page.htmlRaw.count / 4
    }
    
    /// Estimate cost based on tokens
    public func estimateCost(tokens: Int, provider: any AIProviderClient) -> Double {
        let pricePerM = 5.0 // GPT-4o input
        return Double(tokens) / 1_000_000 * pricePerM
    }
    
    // MARK: - Private
    
    private func loadRobotsTxt(for host: String) async {
        guard robotsCache[host] == nil else { return }
        
        let robotsUrl = URL(string: "https://\(host)/robots.txt")!
        
        do {
            var request = URLRequest(url: robotsUrl)
            request.httpMethod = "GET"
            request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
            
            let (_, response) = try await URLSession.shared.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200,
               let data = try? await URLSession.shared.data(for: request).0,
               let content = String(data: data, encoding: .utf8) {
                robotsCache[host] = RobotsParser(content: content)
            }
        } catch {
            // Silently fail - assume allowed
        }
    }
    
    private func isAllowed(_ url: URL) -> Bool {
        guard let host = url.host,
              let robots = robotsCache[host] else {
            return true // Assume allowed if no robots.txt
        }
        return robots.isAllowed(url.path)
    }
    
    private func shouldRateLimit(for host: String) -> Bool {
        guard let lastRequest = lastRequestTime[host] else {
            return false
        }
        return Date().timeIntervalSince(lastRequest) < rateLimitDelay
    }
    
    private func fetchPage(url: URL) async throws -> FetchedPage {
        // Check robots.txt
        guard isAllowed(url) else {
            return FetchedPage(url: url, htmlRaw: "", contentHash: "", error: "Disallowed by robots.txt")
        }
        
        // Check rate limit
        let host = url.host ?? ""
        if shouldRateLimit(for: host) {
            try? await Task.sleep(nanoseconds: UInt64(rateLimitDelay * 1_000_000_000))
        }
        
        // Check cache
        let key = cacheKey(for: url)
        if let cached = fetchedCache[key] {
            return cached
        }
        
        // Fetch page
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 30
        
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            lastRequestTime[host] = Date()
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw URLError(.badServerResponse)
            }
            
            if httpResponse.statusCode == 429 {
                // Rate limited - wait and retry
                try? await Task.sleep(nanoseconds: 5_000_000_000) // 5 seconds
                return try await fetchPage(url: url)
            }
            
            guard httpResponse.statusCode == 200 else {
                return FetchedPage(
                    url: url,
                    htmlRaw: "",
                    contentHash: "",
                    error: "HTTP \(httpResponse.statusCode)"
                )
            }
            
            guard let html = String(data: data, encoding: .utf8) else {
                return FetchedPage(
                    url: url,
                    htmlRaw: "",
                    contentHash: "",
                    error: "Invalid encoding"
                )
            }
            
            let hash = sha256(html)
            let page = FetchedPage(url: url, htmlRaw: html, contentHash: hash)
            fetchedCache[key] = page
            return page
            
        } catch {
            return FetchedPage(url: url, htmlRaw: "", contentHash: "", error: error.localizedDescription)
        }
    }
    
    private func crawlSitemap(seedUrl: URL) async throws -> [FetchedPage] {
        var sitemapUrl = seedUrl
        sitemapUrl.appendPathComponent("sitemap.xml")
        
        let (data, _) = try await URLSession.shared.data(from: sitemapUrl)
        guard let content = String(data: data, encoding: .utf8) else {
            return []
        }
        
        // Parse sitemap XML
        var urls: [URL] = []
        
        // Simple XML parsing for sitemap
        let pattern = #"<loc>\s*([^<]+)\s*</loc>"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(content.startIndex..<content.endIndex, in: content)
            let matches = regex.matches(in: content, range: range)
            
            for match in matches {
                if let urlRange = Range(match.range(at: 1), in: content) {
                    let urlString = String(content[urlRange])
                    if let url = URL(string: urlString) {
                        urls.append(url)
                    }
                }
            }
        }
        
        // Filter same-origin
        let baseHost = seedUrl.host
        urls = urls.filter { $0.host == baseHost }
        
        // Fetch pages with concurrency limit
        var results: [FetchedPage] = []
        
        for batch in urls.chunked(into: maxConcurrent) {
            let batchResults = await withTaskGroup(of: FetchedPage?.self) { group in
                for url in batch {
                    group.addTask {
                        try? await self.fetchPage(url: url)
                    }
                }
                
                var results: [FetchedPage] = []
                for await result in group {
                    if let page = result {
                        results.append(page)
                    }
                }
                return results
            }
            results.append(contentsOf: batchResults)
        }
        
        return results
    }
    
    private func crawlBreadthFirst(seedUrl: URL, maxDepth: Int) async throws -> [FetchedPage] {
        var allPages: [FetchedPage] = []
        var visitedUrls: Set<String> = []
        var currentUrls: [URL] = [seedUrl]
        
        for _ in 0..<maxDepth {
            var nextUrls: [URL] = []
            
            // Fetch current level
            for batch in currentUrls.chunked(into: maxConcurrent) {
                let batchResults = await withTaskGroup(of: FetchedPage?.self) { group in
                    for url in batch {
                        group.addTask {
                            try? await self.fetchPage(url: url)
                        }
                    }
                    
                    var results: [FetchedPage] = []
                    for await result in group {
                        if let page = result {
                            results.append(page)
                        }
                    }
                    return results
                }
                
                for page in batchResults {
                    allPages.append(page)
                    
                    // Extract links from successful pages
                    if page.isSuccess {
                        let links = extractLinks(from: page, baseHost: seedUrl.host)
                        for link in links where !visitedUrls.contains(link.absoluteString) {
                            visitedUrls.insert(link.absoluteString)
                            nextUrls.append(link)
                        }
                    }
                }
            }
            
            currentUrls = nextUrls
        }
        
        return allPages
    }
    
    private func extractLinks(from page: FetchedPage, baseHost: String?) -> [URL] {
        guard let host = baseHost else { return [] }
        
        do {
            let document = try SwiftSoup.parse(page.htmlRaw)
            let links = try document.select("a[href]")
            
            return links.compactMap { element -> URL? in
                guard let href = try? element.attr("href"),
                      let url = URL(string: href, relativeTo: page.url),
                      url.scheme == "https" || url.scheme == "http",
                      url.host == host else {
                    return nil
                }
                return url
            }
        } catch {
            return []
        }
    }
    
    private func cacheKey(for url: URL) -> String {
        sha256(url.absoluteString)
    }
    
    private func sha256(_ string: String) -> String {
        let data = Data(string.utf8)
        var hash = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        data.withUnsafeBytes {
            _ = CC_SHA256($0.baseAddress, CC_LONG(data.count), &hash)
        }
        return hash.map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - URL Extensions

extension Array where Element == FetchedPage {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}

// MARK: - CC_SHA256 Import

import CommonCrypto