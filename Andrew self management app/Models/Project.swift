import Foundation
import SwiftData

@Model
final class Project {
    var id: UUID
    var name: String
    var projectDescription: String
    var deadline: Date?
    var status: ProjectStatus
    var createdAt: Date

    init(
        name: String,
        projectDescription: String = "",
        deadline: Date? = nil,
        status: ProjectStatus = .active
    ) {
        self.id = UUID()
        self.name = name
        self.projectDescription = projectDescription
        self.deadline = deadline
        self.status = status
        self.createdAt = Date()
    }
}

enum ProjectStatus: String, Codable, CaseIterable {
    case active = "进行中"
    case completed = "已完成"
    case onHold = "暂停"
}
