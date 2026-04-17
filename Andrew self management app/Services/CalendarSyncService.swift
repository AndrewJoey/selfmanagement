import Foundation
import EventKit
import SwiftData
import Combine

@MainActor
class CalendarSyncService: ObservableObject {
    static let shared = CalendarSyncService()
    
    private let eventStore = EKEventStore()
    
    @Published var calendars: [CalendarInfo] = []
    @Published var isAuthorized = false
    
    private let userDefaults = UserDefaults.standard
    
    private enum Keys {
        static let visibleCalendarIdentifiers = "visibleCalendarIdentifiers"
        static let lastSyncTime = "lastSyncTime"
        static let syncTimeRangeMonths = "syncTimeRangeMonths"
        static let orphanedScheduleUIDs = "orphanedScheduleUIDs"
        static let lastUsedCalendarId = "lastUsedCalendarId"
    }
    
    var orphanedScheduleUIDs: Set<String> {
        get {
            let stored = userDefaults.stringArray(forKey: Keys.orphanedScheduleUIDs) ?? []
            return Set(stored)
        }
        set {
            userDefaults.set(Array(newValue), forKey: Keys.orphanedScheduleUIDs)
        }
    }
    
    var visibleCalendarIdentifiers: [String] {
        get {
            userDefaults.stringArray(forKey: Keys.visibleCalendarIdentifiers) ?? []
        }
        set {
            userDefaults.set(newValue, forKey: Keys.visibleCalendarIdentifiers)
        }
    }
    
    var lastSyncTime: Date? {
        get {
            userDefaults.object(forKey: Keys.lastSyncTime) as? Date
        }
        set {
            userDefaults.set(newValue, forKey: Keys.lastSyncTime)
        }
    }
    
    var syncTimeRangeMonths: Int {
        get {
            let value = userDefaults.integer(forKey: Keys.syncTimeRangeMonths)
            return value > 0 ? value : 6
        }
        set {
            userDefaults.set(newValue, forKey: Keys.syncTimeRangeMonths)
        }
    }
    
    var lastUsedCalendarId: String? {
        get {
            userDefaults.string(forKey: Keys.lastUsedCalendarId)
        }
        set {
            userDefaults.set(newValue, forKey: Keys.lastUsedCalendarId)
        }
    }
    
    func getWritableCalendars() -> [CalendarInfo] {
        return calendars.filter { !$0.isImmutable }
    }
    
    func getEKCalendar(byIdentifier identifier: String) -> EKCalendar? {
        return eventStore.calendar(withIdentifier: identifier)
    }
    
    init() {
        checkAuthorizationStatus()
    }
    
    func checkAuthorizationStatus() {
        let status = EKEventStore.authorizationStatus(for: .event)
        switch status {
        case .fullAccess:
            isAuthorized = true
        default:
            isAuthorized = false
        }
    }
    
    func requestAccess() async -> Bool {
        do {
            if #available(iOS 17.0, *) {
                let granted = try await eventStore.requestFullAccessToEvents()
                await MainActor.run {
                    isAuthorized = granted
                }
                return granted
            } else {
                let granted = try await eventStore.requestAccess(to: .event)
                await MainActor.run {
                    isAuthorized = granted
                }
                return granted
            }
        } catch {
            return false
        }
    }
    
    func fetchAllCalendars() {
        let ekCalendars = eventStore.calendars(for: .event)
        calendars = ekCalendars.map { CalendarInfo(from: $0) }
        
        if visibleCalendarIdentifiers.isEmpty && !calendars.isEmpty {
            visibleCalendarIdentifiers = calendars.map { $0.id }
        }
    }
    
    func getVisibleCalendars() -> [CalendarInfo] {
        let visibleIds = Set(visibleCalendarIdentifiers)
        return calendars.filter { visibleIds.contains($0.id) }
    }
    
    private func getFirstWritableCalendar() -> EKCalendar? {
        let allCalendars = eventStore.calendars(for: .event)
        let visibleIds = visibleCalendarIdentifiers
        return allCalendars.first { visibleIds.contains($0.calendarIdentifier) && !$0.isImmutable }
    }
    
    func fetchEvents(from startDate: Date, to endDate: Date) -> [EKEvent] {
        guard isAuthorized else { return [] }
        
        let visibleIds = visibleCalendarIdentifiers
        guard !visibleIds.isEmpty else { return [] }
        
        let allCalendars = eventStore.calendars(for: .event)
        let selectedCalendars = allCalendars.filter { visibleIds.contains($0.calendarIdentifier) }
        
        guard !selectedCalendars.isEmpty else { return [] }
        
        let predicate = eventStore.predicateForEvents(withStart: startDate, end: endDate, calendars: selectedCalendars)
        let events = eventStore.events(matching: predicate)
        
        return events.sorted { $0.startDate < $1.startDate }
    }
    
    struct CreateEventResult {
        let uid: String?
        let eventIdentifier: String?
    }
    
    private func applyScheduleProperties(to event: EKEvent, from schedule: Schedule) {
        event.title = schedule.title
        event.startDate = schedule.startTime
        event.endDate = schedule.endTime
        event.isAllDay = schedule.isAllDay
        event.location = schedule.location.isEmpty ? nil : schedule.location
        event.notes = schedule.notes.isEmpty ? nil : schedule.notes
        event.url = schedule.urlString.flatMap { URL(string: $0) }
        event.availability = schedule.availability
        if let tzId = schedule.timeZoneIdentifier, let tz = TimeZone(identifier: tzId) {
            event.timeZone = tz
        }

        // Alarms
        event.alarms = nil
        if schedule.hasAlarm, let offset = schedule.alarmOffset {
            event.addAlarm(EKAlarm(relativeOffset: offset))
        }

        // Recurrence rules
        event.recurrenceRules = nil
        if let ruleString = schedule.recurrenceRule, let rule = recurrenceRule(from: ruleString) {
            event.addRecurrenceRule(rule)
        }
    }

    func createEvent(from schedule: Schedule, calendarIdentifier: String? = nil) -> CreateEventResult? {
        guard isAuthorized else { return nil }

        var targetCalendar: EKCalendar?
        if let identifier = calendarIdentifier {
            targetCalendar = eventStore.calendar(withIdentifier: identifier)
        }
        if targetCalendar == nil {
            targetCalendar = getFirstWritableCalendar()
        }

        guard let calendar = targetCalendar else { return nil }

        let event = EKEvent(eventStore: eventStore)
        event.calendar = calendar
        applyScheduleProperties(to: event, from: schedule)

        let span: EKSpan = (schedule.recurrenceRule != nil) ? .futureEvents : .thisEvent
        do {
            try eventStore.save(event, span: span)
            let uid = event.calendarItemIdentifier
            let eventId = event.eventIdentifier
            lastUsedCalendarId = calendar.calendarIdentifier
            return CreateEventResult(uid: uid, eventIdentifier: eventId)
        } catch {
            return nil
        }
    }

    func updateEvent(eventIdentifier: String, with schedule: Schedule) -> Bool {
        guard isAuthorized else { return false }

        guard let event = eventStore.event(withIdentifier: eventIdentifier) else {
            return false
        }

        applyScheduleProperties(to: event, from: schedule)

        let span: EKSpan = (schedule.recurrenceRule != nil) ? .futureEvents : .thisEvent
        do {
            try eventStore.save(event, span: span)
            return true
        } catch {
            return false
        }
    }

    func deleteEvent(eventIdentifier: String) -> Bool {
        guard isAuthorized else { return false }

        guard let event = eventStore.event(withIdentifier: eventIdentifier) else {
            return false
        }

        do {
            try eventStore.remove(event, span: .thisEvent)
            return true
        } catch {
            return false
        }
    }

    func updateExceptionInstance(eventIdentifier: String, with schedule: Schedule) -> Bool {
        guard isAuthorized else { return false }

        guard let event = eventStore.event(withIdentifier: eventIdentifier) else {
            return false
        }

        applyScheduleProperties(to: event, from: schedule)

        do {
            try eventStore.save(event, span: .thisEvent)
            return true
        } catch {
            return false
        }
    }
    
    func shouldForceSync() -> Bool {
        guard let lastSync = lastSyncTime else { return true }
        let thirtyMinutesAgo = Date().addingTimeInterval(-30 * 60)
        return lastSync < thirtyMinutesAgo
    }
    
    func syncToLocalCache(modelContext: ModelContext, from startDate: Date, to endDate: Date) async {
        guard isAuthorized else { return }

        let events = fetchEvents(from: startDate, to: endDate)
        print("[Sync] fetchEvents returned \(events.count) events")
        guard !events.isEmpty else { return }

        // 为每个 UID 查找循环规则与原始 master 开始时间
        // 注意：EKEvent.recurrenceRules 在实例上为 nil，只有通过 calendarItemIdentifier
        // 查询 EKCalendarItem 才能获取主事件的循环规则
        var recurrenceRulesByUID: [String: EKRecurrenceRule] = [:]
        var masterStartDatesByUID: [String: Date] = [:]
        var masterEndDatesByUID: [String: Date] = [:]

        let uniqueUIDs = Set(events.map { $0.calendarItemIdentifier })
        print("[Sync] Unique UIDs: \(uniqueUIDs.count)")
        for uid in uniqueUIDs {
            if let calendarItem = eventStore.calendarItem(withIdentifier: uid) {
                print("[Sync] Found calendarItem for UID: \(uid)")
                if let rules = calendarItem.recurrenceRules, let first = rules.first {
                    print("[Sync] Found rule for UID: \(uid)")
                    recurrenceRulesByUID[uid] = first
                    // EKCalendarItem 没有 startDate/endDate，用实例的时间
                    if let firstEvent = events.first(where: { $0.calendarItemIdentifier == uid }) {
                        masterStartDatesByUID[uid] = firstEvent.startDate
                        masterEndDatesByUID[uid] = firstEvent.endDate
                    }
                }
            } else {
                print("[Sync] calendarItem is nil for UID: \(uid)")
            }
        }

        await MainActor.run {
            let descriptor = FetchDescriptor<Schedule>()
            guard let existingSchedules = try? modelContext.fetch(descriptor) else { return }

            var newOrphanedUIDs: Set<String> = []

            let eventUIDs = Set(events.map { $0.calendarItemIdentifier })
            let eventIdentifiers = Set(events.compactMap { $0.eventIdentifier })

            for schedule in existingSchedules {
                if schedule.isException {
                    if let eventId = schedule.eventIdentifier {
                        if eventIdentifiers.contains(eventId) {
                            if let event = events.first(where: { $0.eventIdentifier == eventId }) {
                                schedule.title = event.title ?? ""
                                schedule.startTime = event.startDate
                                schedule.endTime = event.endDate
                                schedule.isAllDay = event.isAllDay
                                schedule.location = event.location ?? ""
                                schedule.notes = event.notes ?? ""
                                schedule.urlString = event.url?.absoluteString
                                schedule.availabilityRaw = event.availability.rawValue
                                if let alarm = event.alarms?.first {
                                    schedule.hasAlarm = true
                                    schedule.alarmOffset = alarm.relativeOffset
                                } else {
                                    schedule.hasAlarm = false
                                    schedule.alarmOffset = nil
                                }
                            }
                        } else {
                            modelContext.delete(schedule)
                        }
                    }
                } else {
                    if let uid = schedule.calendarUID {
                        if eventUIDs.contains(uid) {
                            if let event = events.first(where: { $0.calendarItemIdentifier == uid }) {
                                schedule.title = event.title ?? ""
                                schedule.isAllDay = event.isAllDay
                                schedule.location = event.location ?? ""
                                schedule.notes = event.notes ?? ""
                                schedule.eventIdentifier = event.eventIdentifier
                                schedule.urlString = event.url?.absoluteString
                                schedule.availabilityRaw = event.availability.rawValue
                                if let alarm = event.alarms?.first {
                                    schedule.hasAlarm = true
                                    schedule.alarmOffset = alarm.relativeOffset
                                } else {
                                    schedule.hasAlarm = false
                                    schedule.alarmOffset = nil
                                }

                                // 对于重复日程，保留原始的 master 开始/结束时间；只在没有时才用实例时间兜底
                                if let masterStart = masterStartDatesByUID[uid] {
                                    schedule.startTime = masterStart
                                }
                                if let masterEnd = masterEndDatesByUID[uid] {
                                    schedule.endTime = masterEnd
                                }

                                if let rule = recurrenceRulesByUID[uid] {
                                    schedule.recurrenceRule = recurrenceRuleToString(rule)
                                    schedule.recurrenceEndDate = rule.recurrenceEnd?.endDate
                                }
                                // 不在这里清除已有的 recurrenceRule：如果这次没找到 master，保留旧值
                            }
                        } else {
                            newOrphanedUIDs.insert(uid)
                        }
                    }
                }
            }

            let existingUIDs = Set(existingSchedules.compactMap { $0.calendarUID })
            print("[Sync] existingUIDs count: \(existingUIDs.count)")
            var insertedUIDs: Set<String> = []

            for event in events {
                let uid = event.calendarItemIdentifier
                if existingUIDs.contains(uid) {
                    print("[Sync] Skipping \(uid) - already exists")
                    continue
                }
                if insertedUIDs.contains(uid) {
                    print("[Sync] Skipping \(uid) - already inserted")
                    continue
                }
                insertedUIDs.insert(uid)
                print("[Sync] Creating schedule for: \(event.title ?? "no title")")

                let scheduleStart = masterStartDatesByUID[uid] ?? event.startDate ?? Date()
                let scheduleEnd = masterEndDatesByUID[uid] ?? event.endDate ?? Date()

                let newSchedule = Schedule(
                    title: event.title ?? "",
                    startTime: scheduleStart,
                    endTime: scheduleEnd,
                    isAllDay: event.isAllDay,
                    location: event.location ?? "",
                    notes: event.notes ?? ""
                )
                newSchedule.calendarUID = event.calendarItemIdentifier
                newSchedule.eventIdentifier = event.eventIdentifier
                newSchedule.urlString = event.url?.absoluteString
                newSchedule.availabilityRaw = event.availability.rawValue
                if let alarm = event.alarms?.first {
                    newSchedule.hasAlarm = true
                    newSchedule.alarmOffset = alarm.relativeOffset
                }

                if let rule = recurrenceRulesByUID[uid] {
                    newSchedule.recurrenceRule = recurrenceRuleToString(rule)
                    newSchedule.recurrenceEndDate = rule.recurrenceEnd?.endDate
                }
                modelContext.insert(newSchedule)
            }

            try? modelContext.save()

            orphanedScheduleUIDs = newOrphanedUIDs
            lastSyncTime = Date()
        }
    }
    
    private func createScheduleFromEvent(_ event: EKEvent) -> Schedule {
        let schedule = Schedule(
            title: event.title ?? "",
            startTime: event.startDate,
            endTime: event.endDate,
            isAllDay: event.isAllDay,
            location: event.location ?? "",
            notes: event.notes ?? ""
        )
        schedule.calendarUID = event.calendarItemIdentifier
        schedule.eventIdentifier = event.eventIdentifier
        schedule.isException = false
        return schedule
    }
    
    private func createExceptionScheduleFromEvent(_ event: EKEvent, masterUID: String) -> Schedule {
        let schedule = Schedule(
            title: event.title ?? "",
            startTime: event.startDate,
            endTime: event.endDate,
            isAllDay: event.isAllDay,
            location: event.location ?? "",
            notes: event.notes ?? ""
        )
        schedule.calendarUID = event.calendarItemIdentifier
        schedule.eventIdentifier = event.eventIdentifier
        schedule.isException = true
        schedule.masterEventUID = masterUID
        schedule.exceptionDate = event.startDate
        return schedule
    }
    
    private func recurrenceRuleToString(_ rule: EKRecurrenceRule?) -> String? {
        guard let rule = rule else { return nil }

        var components: [String] = []

        switch rule.frequency {
        case .daily:
            components.append("FREQ=DAILY")
        case .weekly:
            components.append("FREQ=WEEKLY")
        case .monthly:
            components.append("FREQ=MONTHLY")
        case .yearly:
            components.append("FREQ=YEARLY")
        default:
            return nil
        }

        if rule.interval > 1 {
            components.append("INTERVAL=\(rule.interval)")
        }

        if let recurrenceEnd = rule.recurrenceEnd {
            if let endDate = recurrenceEnd.endDate {
                let formatter = ISO8601DateFormatter()
                formatter.formatOptions = [.withYear, .withMonth, .withDay, .withTime, .withTimeZone]
                let endString = formatter.string(from: endDate).replacingOccurrences(of: "-", with: "").replacingOccurrences(of: ":", with: "")
                components.append("UNTIL=\(endString)")
            }
        }

        if let daysOfWeek = rule.daysOfTheWeek, daysOfWeek.count > 0 {
            let daySymbols: [EKWeekday: String] = [
                .sunday: "SU", .monday: "MO", .tuesday: "TU",
                .wednesday: "WE", .thursday: "TH", .friday: "FR", .saturday: "SA"
            ]
            let days = daysOfWeek.compactMap { dayOfWeek -> String? in
                let weekday = dayOfWeek.dayOfTheWeek
                return daySymbols[weekday]
            }
            if !days.isEmpty {
                components.append("BYDAY=\(days.joined(separator: ","))")
            }
        }

        return components.joined(separator: ";")
    }

    private func recurrenceRule(from string: String) -> EKRecurrenceRule? {
        // 解析 FREQ
        guard let freqRange = string.range(of: "FREQ=") else { return nil }
        let freqStart = freqRange.upperBound
        let freqRemainder = String(string[freqStart...])
        let freqString: String
        if let semi = freqRemainder.firstIndex(of: ";") {
            freqString = String(freqRemainder[..<semi])
        } else {
            freqString = freqRemainder
        }

        let frequency: EKRecurrenceFrequency
        switch freqString {
        case "DAILY": frequency = .daily
        case "WEEKLY": frequency = .weekly
        case "MONTHLY": frequency = .monthly
        case "YEARLY": frequency = .yearly
        default: return nil
        }

        // 解析 INTERVAL
        var interval = 1
        if let intervalRange = string.range(of: "INTERVAL=") {
            let intervalStart = intervalRange.upperBound
            let intervalRemainder = String(string[intervalStart...])
            if let semi = intervalRemainder.firstIndex(of: ";") {
                interval = Int(intervalRemainder[..<semi]) ?? 1
            } else {
                interval = Int(intervalRemainder) ?? 1
            }
        }

        // 解析结束条件
        var recurrenceEnd: EKRecurrenceEnd?
        if let untilRange = string.range(of: "UNTIL=") {
            let untilStart = untilRange.upperBound
            let untilRemainder = String(string[untilStart...])
            let untilString: String
            if let semi = untilRemainder.firstIndex(of: ";") {
                untilString = String(untilRemainder[..<semi])
            } else {
                untilString = untilRemainder
            }
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withYear, .withMonth, .withDay, .withTime, .withTimeZone]
            if let endDate = formatter.date(from: untilString) {
                recurrenceEnd = EKRecurrenceEnd(end: endDate)
            }
        }

        // 解析 BYDAY
        var daysOfTheWeek: [EKRecurrenceDayOfWeek]?
        if let byDayRange = string.range(of: "BYDAY=") {
            let byDayStart = byDayRange.upperBound
            let byDayRemainder = String(string[byDayStart...])
            let byDayString: String
            if let semi = byDayRemainder.firstIndex(of: ";") {
                byDayString = String(byDayRemainder[..<semi])
            } else {
                byDayString = byDayRemainder
            }
            let symbolToWeekday: [String: EKWeekday] = [
                "SU": .sunday, "MO": .monday, "TU": .tuesday,
                "WE": .wednesday, "TH": .thursday, "FR": .friday, "SA": .saturday
            ]
            daysOfTheWeek = byDayString.split(separator: ",").compactMap { symbol in
                symbolToWeekday[String(symbol)].map { EKRecurrenceDayOfWeek($0) }
            }
        }

        return EKRecurrenceRule(
            recurrenceWith: frequency,
            interval: interval,
            daysOfTheWeek: daysOfTheWeek,
            daysOfTheMonth: nil,
            monthsOfTheYear: nil,
            weeksOfTheYear: nil,
            daysOfTheYear: nil,
            setPositions: nil,
            end: recurrenceEnd
        )
    }
    
    func getOrphanedSchedules(modelContext: ModelContext) -> [Schedule] {
        let orphanedUIDs = orphanedScheduleUIDs
        let descriptor = FetchDescriptor<Schedule>()
        guard let allSchedules = try? modelContext.fetch(descriptor) else { return [] }
        return allSchedules.filter { schedule in
            if let uid = schedule.calendarUID {
                return orphanedUIDs.contains(uid)
            }
            return false
        }
    }
    
    func removeOrphanedFlag(for uid: String) {
        orphanedScheduleUIDs.remove(uid)
    }
    
    func deleteSchedule(_ schedule: Schedule, modelContext: ModelContext) {
        if let eventId = schedule.eventIdentifier {
            _ = deleteEvent(eventIdentifier: eventId)
        }
        if let uid = schedule.calendarUID {
            orphanedScheduleUIDs.remove(uid)
        }
        modelContext.delete(schedule)
        try? modelContext.save()
    }
    
    func keepOrphanedSchedule(_ schedule: Schedule) {
        if let uid = schedule.calendarUID {
            orphanedScheduleUIDs.remove(uid)
        }
    }
}
