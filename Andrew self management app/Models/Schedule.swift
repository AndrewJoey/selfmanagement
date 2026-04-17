import Foundation
import SwiftData
import EventKit

@Model
final class Schedule {
    var id: UUID
    var title: String
    var startTime: Date
    var endTime: Date
    var isAllDay: Bool
    var location: String
    var notes: String
    var createdAt: Date
    
    var calendarUID: String?
    var eventIdentifier: String?
    var recurrenceRule: String?
    var recurrenceEndDate: Date?
    var isException: Bool
    var masterEventUID: String?
    var exceptionDate: Date?

    // 与 Apple 日历对齐的属性
    var urlString: String?
    var availabilityRaw: Int
    var hasAlarm: Bool
    var alarmOffset: TimeInterval?
    var timeZoneIdentifier: String?

    var availability: EKEventAvailability {
        get { EKEventAvailability(rawValue: availabilityRaw) ?? .busy }
        set { availabilityRaw = newValue.rawValue }
    }

    init(
        title: String,
        startTime: Date,
        endTime: Date,
        isAllDay: Bool = false,
        location: String = "",
        notes: String = "",
        calendarUID: String? = nil,
        eventIdentifier: String? = nil,
        recurrenceRule: String? = nil,
        recurrenceEndDate: Date? = nil,
        isException: Bool = false,
        masterEventUID: String? = nil,
        exceptionDate: Date? = nil,
        urlString: String? = nil,
        availabilityRaw: Int = EKEventAvailability.busy.rawValue,
        hasAlarm: Bool = false,
        alarmOffset: TimeInterval? = nil,
        timeZoneIdentifier: String? = nil
    ) {
        self.id = UUID()
        self.title = title
        self.startTime = startTime
        self.endTime = endTime
        self.isAllDay = isAllDay
        self.location = location
        self.notes = notes
        self.createdAt = Date()
        self.calendarUID = calendarUID
        self.eventIdentifier = eventIdentifier
        self.recurrenceRule = recurrenceRule
        self.recurrenceEndDate = recurrenceEndDate
        self.isException = isException
        self.masterEventUID = masterEventUID
        self.exceptionDate = exceptionDate
        self.urlString = urlString
        self.availabilityRaw = availabilityRaw
        self.hasAlarm = hasAlarm
        self.alarmOffset = alarmOffset
        self.timeZoneIdentifier = timeZoneIdentifier
    }
}
