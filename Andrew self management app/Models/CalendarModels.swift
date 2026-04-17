import Foundation
import EventKit

struct CalendarInfo: Identifiable, Hashable {
    let id: String
    let title: String
    let color: String
    let cgColor: CGColor?
    let isImmutable: Bool
    
    init(from ekCalendar: EKCalendar) {
        self.id = ekCalendar.calendarIdentifier
        self.title = ekCalendar.title
        self.cgColor = ekCalendar.cgColor
        self.isImmutable = ekCalendar.isImmutable
        
        if let cgColor = ekCalendar.cgColor {
            let red = cgColor.components?[0] ?? 0
            let green = cgColor.components?[1] ?? 0
            let blue = cgColor.components?[2] ?? 0
            self.color = String(format: "#%02X%02X%02X", 
                              Int(red * 255),
                              Int(green * 255),
                              Int(blue * 255))
        } else {
            self.color = "#007AFF"
        }
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: CalendarInfo, rhs: CalendarInfo) -> Bool {
        lhs.id == rhs.id
    }
}

struct CalendarSyncError: Error, LocalizedError {
    let message: String
    
    var errorDescription: String? {
        message
    }
    
    static let accessDenied = CalendarSyncError(message: "日历访问权限被拒绝，请在设置中开启日历权限")
    static let eventNotFound = CalendarSyncError(message: "未找到该日历事件")
    static let saveFailed = CalendarSyncError(message: "保存日历事件失败")
    static let deleteFailed = CalendarSyncError(message: "删除日历事件失败")
}
