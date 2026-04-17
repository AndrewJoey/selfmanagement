import Foundation
import SwiftData

enum Priority: String, Codable, CaseIterable {
    case high = "高"
    case medium = "中"
    case low = "低"
    
    var color: String {
        switch self {
        case .high: return "red"
        case .medium: return "orange"
        case .low: return "green"
        }
    }
}

@Model
final class TodoItem {
    var id: UUID
    var title: String
    var itemDescription: String
    var dueDate: Date?
    var isCompleted: Bool
    var priority: Priority
    var createdAt: Date
    var projectId: UUID?

    init(
        title: String,
        itemDescription: String = "",
        dueDate: Date? = nil,
        isCompleted: Bool = false,
        priority: Priority = .medium,
        projectId: UUID? = nil
    ) {
        self.id = UUID()
        self.title = title
        self.itemDescription = itemDescription
        self.dueDate = dueDate
        self.isCompleted = isCompleted
        self.priority = priority
        self.createdAt = Date()
        self.projectId = projectId
    }
}
