import Foundation
import SwiftData
import SwiftUI

enum EnergyLevel: String, Codable, CaseIterable {
    case veryLow = "极低"
    case low = "低"
    case medium = "中"
    case high = "高"
    case veryHigh = "爆表"
    
    var emoji: String {
        switch self {
        case .veryLow: return "😴"
        case .low: return "😐"
        case .medium: return "🙂"
        case .high: return "😊"
        case .veryHigh: return "🤩"
        }
    }
    
    var range: ClosedRange<Int> {
        switch self {
        case .veryLow: return 0...2
        case .low: return 3...4
        case .medium: return 5...6
        case .high: return 7...8
        case .veryHigh: return 9...10
        }
    }
    
    static func fromValue(_ value: Int) -> EnergyLevel {
        switch value {
        case 0...2: return .veryLow
        case 3...4: return .low
        case 5...6: return .medium
        case 7...9: return .high
        case 10: return .veryHigh
        default: return .medium
        }
    }
    
    static func representativeValue(for level: EnergyLevel) -> Int {
        switch level {
        case .veryLow: return 1
        case .low: return 3
        case .medium: return 5
        case .high: return 8
        case .veryHigh: return 10
        }
    }
}

enum MoodChartGroup: String, CaseIterable {
    case veryBad = "很差"
    case bad = "较差"
    case normal = "一般"
    case good = "不错"
    case veryGood = "很好"
    
    var emoji: String {
        switch self {
        case .veryBad: return "😢"
        case .bad: return "😔"
        case .normal: return "😐"
        case .good: return "🙂"
        case .veryGood: return "😊"
        }
    }
    
    var range: ClosedRange<Int> {
        switch self {
        case .veryBad: return 1...2
        case .bad: return 3...4
        case .normal: return 5...6
        case .good: return 7...8
        case .veryGood: return 9...10
        }
    }
}

enum SleepChartGroup: String, CaseIterable {
    case insufficient = "<6h"
    case adequate = "6-8h"
    case sufficient = ">8h"
    
    var range: Range<Int> {
        switch self {
        case .insufficient: return 0..<360
        case .adequate: return 360..<480
        case .sufficient: return 480..<1440
        }
    }
}

@Model
final class JournalEntry {
    var id: UUID
    var date: Date
    var moodScore: Int
    var energyValue: Int
    var energyLevel: EnergyLevel
    var sleepHours: Int
    var sleepMinutes: Int
    var content: String
    var tags: [String]
    var createdAt: Date
    
    init(
        date: Date = Date(),
        moodScore: Int = 5,
        energyValue: Int = 5,
        energyLevel: EnergyLevel? = nil,
        sleepHours: Int = 7,
        sleepMinutes: Int = 0,
        content: String = "",
        tags: [String] = []
    ) {
        self.id = UUID()
        self.date = date
        self.moodScore = moodScore
        self.energyValue = energyValue
        self.energyLevel = energyLevel ?? EnergyLevel.fromValue(energyValue)
        self.sleepHours = sleepHours
        self.sleepMinutes = sleepMinutes
        self.content = content
        self.tags = tags
        self.createdAt = Date()
    }
    
    var sleepDurationText: String {
        "\(sleepHours)小时\(sleepMinutes)分钟"
    }
    
    var sleepTotalHours: Double {
        Double(sleepHours) + Double(sleepMinutes) / 60.0
    }
    
    static func moodColor(for score: Int) -> Color {
        switch score {
        case 1...2: return .red
        case 3...4: return .orange
        case 5...6: return .yellow
        case 7...8: return .green
        case 9...10: return .mint
        default: return .gray
        }
    }
}
