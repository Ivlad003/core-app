import Foundation
import SwiftData

/// SwiftData model for tracking AI usage and costs
@Model
public final class AIUsageRecord {
    public var id: UUID
    public var providerId: UUID
    public var feature: String // parsing, test_generation, agent_chat
    public var costUsd: Double
    public var promptTokens: Int
    public var completionTokens: Int
    public var timestamp: Date
    
    public init(
        id: UUID = UUID(),
        providerId: UUID,
        feature: String,
        costUsd: Double,
        promptTokens: Int,
        completionTokens: Int,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.providerId = providerId
        self.feature = feature
        self.costUsd = costUsd
        self.promptTokens = promptTokens
        self.completionTokens = completionTokens
        self.timestamp = timestamp
    }
    
    public var totalTokens: Int {
        promptTokens + completionTokens
    }
}

// MARK: - Budget State

/// Represents the current budget state
public enum BudgetState: Sendable {
    case ok
    case warning(percentage: Double)
    case blocked
    
    public var isBlocked: Bool {
        if case .blocked = self { return true }
        return false
    }
}

// MARK: - Budget Tracker

/// Actor for tracking AI usage and budgets
public actor BudgetTracker {
    
    public static let shared = BudgetTracker()
    
    private let modelContainer: ModelContainer?
    
    private init() {
        // In production, this would be the shared model container
        // For now, use a simple in-memory approach
        self.modelContainer = nil
    }
    
    /// Record a usage event
    public func record(
        providerId: UUID,
        feature: AIFeature,
        costUsd: Double,
        tokens: TokenUsage
    ) async {
        let record = AIUsageRecord(
            providerId: providerId,
            feature: feature.rawValue,
            costUsd: costUsd,
            promptTokens: tokens.promptTokens,
            completionTokens: tokens.completionTokens
        )
        
        // Store the record (in production, save to SwiftData)
        // For now, track in memory
        await saveRecord(record)
    }
    
    /// Get current month spend for a provider
    public func currentMonthSpend(providerId: UUID) -> Double {
        let startOfMonth = Calendar.current.startOfDay(for: Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date()))!)
        let endOfMonth = Calendar.current.date(byAdding: DateComponents(month: 1, day: -1), to: startOfMonth)!
        
        return getSpend(providerId: providerId, from: startOfMonth, to: endOfMonth)
    }
    
    /// Check if adding cost would exceed budget
    public func wouldExceedBudget(
        providerId: UUID,
        additionalCostUsd: Double,
        budget: Double?
    ) -> BudgetState {
        guard let budget = budget, budget > 0 else {
            return .ok // No budget set
        }
        
        let currentSpend = currentMonthSpend(providerId: providerId)
        let projectedSpend = currentSpend + additionalCostUsd
        let percentage = (projectedSpend / budget) * 100
        
        if percentage >= 100 {
            return .blocked
        } else if percentage >= 80 {
            return .warning(percentage: percentage)
        }
        
        return .ok
    }
    
    /// Get usage breakdown by feature
    public func usageBreakdown(providerId: UUID) -> [String: Double] {
        let startOfMonth = Calendar.current.startOfDay(for: Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: Date()))!)
        let endOfMonth = Calendar.current.date(byAdding: DateComponents(month: 1, day: -1), to: startOfMonth)!
        
        var breakdown: [String: Double] = [:]
        for feature in AIFeature.allCases {
            let spend = getFeatureSpend(providerId: providerId, feature: feature.rawValue, from: startOfMonth, to: endOfMonth)
            breakdown[feature.rawValue] = spend
        }
        
        return breakdown
    }
    
    /// Check if 80% warning has been shown this month
    public func hasShown80PercentWarning(providerId: UUID) -> Bool {
        // Track in UserDefaults
        let key = "budget-warning-shown-\(providerId.uuidString)-\(currentMonthYear())"
        return UserDefaults.standard.bool(forKey: key)
    }
    
    /// Mark 80% warning as shown
    public func mark80PercentWarningShown(providerId: UUID) {
        let key = "budget-warning-shown-\(providerId.uuidString)-\(currentMonthYear())"
        UserDefaults.standard.set(true, forKey: key)
    }
    
    // MARK: - Private
    
    private var records: [AIUsageRecord] = []
    
    private func saveRecord(_ record: AIUsageRecord) {
        records.append(record)
    }
    
    private func getSpend(providerId: UUID, from startDate: Date, to endDate: Date) -> Double {
        records
            .filter { $0.providerId == providerId && $0.timestamp >= startDate && $0.timestamp <= endDate }
            .reduce(0) { $0 + $1.costUsd }
    }
    
    private func getFeatureSpend(providerId: UUID, feature: String, from startDate: Date, to endDate: Date) -> Double {
        records
            .filter { $0.providerId == providerId && $0.feature == feature && $0.timestamp >= startDate && $0.timestamp <= endDate }
            .reduce(0) { $0 + $1.costUsd }
    }
    
    private func currentMonthYear() -> String {
        let components = Calendar.current.dateComponents([.year, .month], from: Date())
        return "\(components.year ?? 0)-\(components.month ?? 0)"
    }
}

// MARK: - Budget Tracker Extension for AIProvider

extension BudgetTracker {
    /// Pre-flight check before making an AI call
    public func checkBudget(provider: AIProvider) async -> (allowed: Bool, message: String?) {
        // Estimate cost based on typical prompt
        let estimatedCost = estimateCallCost(provider: provider)
        
        let state = wouldExceedBudget(
            providerId: provider.id,
            additionalCostUsd: estimatedCost,
            budget: provider.monthlyBudgetUsd
        )
        
        switch state {
        case .ok:
            return (true, nil)
        case .warning(let percentage):
            // Show toast, but allow
            return (true, "Budget at \(Int(percentage))%")
        case .blocked:
            return (false, "Monthly budget exhausted. Increase in Settings → AI.")
        }
    }
    
    private func estimateCallCost(provider: AIProvider) -> Double {
        // Use pricing from 02-01
        guard let kind = AIProviderKind(rawValue: provider.kind) else {
            return 0.01 // Default estimate
        }
        
        // Estimate ~1k tokens input, 500 tokens output
        return AIProviderPricing.estimate(
            kind: kind,
            model: provider.selectedModel,
            promptTokens: 1000,
            completionTokens: 500
        )
    }
}