import Foundation
import SwiftData

struct AIAnalysisResult: Codable {
    let id: UUID
    let summary: String
    let suggestions: [String]
    let timeRange: String
    let analyzedAt: Date
    
    init(summary: String, suggestions: [String], timeRange: String, analyzedAt: Date = Date()) {
        self.id = UUID()
        self.summary = summary
        self.suggestions = suggestions
        self.timeRange = timeRange
        self.analyzedAt = analyzedAt
    }
}

@Model
final class AIAnalysisRecord {
    var id: UUID
    var summary: String
    var suggestions: String
    var timeRange: String
    var analyzedAt: Date
    var entryCount: Int
    
    init(aiResult: AIAnalysisResult, entryCount: Int) {
        self.id = aiResult.id
        self.summary = aiResult.summary
        self.suggestions = aiResult.suggestions.joined(separator: "\n")
        self.timeRange = aiResult.timeRange
        self.analyzedAt = aiResult.analyzedAt
        self.entryCount = entryCount
    }
    
    var suggestionsList: [String] {
        suggestions.components(separatedBy: "\n").filter { !$0.isEmpty }
    }
}
