import SwiftUI
import SwiftData
import EventKit

struct AddScheduleView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    let selectedDate: Date
    
    @State private var title = ""
    @State private var location = ""
    @State private var notes = ""
    @State private var isAllDay = false
    @State private var startTime = Date()
    @State private var endTime = Date()
    @State private var showingPermissionAlert = false
    @State private var showingErrorAlert = false
    @State private var errorMessage = ""
    @State private var isSaving = false
    @State private var selectedCalendarId: String?
    @State private var availableCalendars: [CalendarInfo] = []

    // Apple 日历对齐属性
    @State private var urlString = ""
    @State private var availability: EKEventAvailability = .busy
    @State private var hasAlarm = false
    @State private var alarmOffset: TimeInterval = -900 // 默认提前15分钟
    @State private var recurrenceRuleString: String? = nil
    @State private var recurrenceEndDate: Date? = nil

    private let alarmPresets: [(label: String, offset: TimeInterval)] = [
        ("准时", 0),
        ("提前5分钟", -300),
        ("提前15分钟", -900),
        ("提前30分钟", -1800),
        ("提前1小时", -3600)
    ]

    private let recurrenceOptions: [(label: String, rule: String?)] = [
        ("仅一次", nil),
        ("每天", "FREQ=DAILY"),
        ("每周", "FREQ=WEEKLY"),
        ("每月", "FREQ=MONTHLY"),
        ("每年", "FREQ=YEARLY")
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("日程信息") {
                    TextField("日程标题", text: $title)
                    TextField("地点（可选）", text: $location)
                    TextField("URL（可选）", text: $urlString)
                }

                Section("时间") {
                    Toggle("全天", isOn: $isAllDay)

                    DatePicker("开始时间", selection: $startTime, displayedComponents: isAllDay ? [.date] : [.hourAndMinute])

                    DatePicker("结束时间", selection: $endTime, displayedComponents: isAllDay ? [.date] : [.hourAndMinute])

                    Picker("重复", selection: $recurrenceRuleString) {
                        ForEach(recurrenceOptions, id: \.rule) { option in
                            Text(option.label).tag(option.rule)
                        }
                    }
                }

                Section("提醒") {
                    Toggle("开启提醒", isOn: $hasAlarm)
                    if hasAlarm {
                        Picker("提醒时间", selection: $alarmOffset) {
                            ForEach(alarmPresets, id: \.offset) { preset in
                                Text(preset.label).tag(preset.offset)
                            }
                        }
                    }
                }

                Section("状态") {
                    Picker("显示为", selection: $availability) {
                        Text("忙碌").tag(EKEventAvailability.busy)
                        Text("空闲").tag(EKEventAvailability.free)
                        Text("暂定").tag(EKEventAvailability.tentative)
                        Text("外出").tag(EKEventAvailability.unavailable)
                    }
                }

                Section("备注") {
                    TextField("备注（可选）", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section("日历") {
                    if availableCalendars.isEmpty {
                        Text("无可用日历")
                            .foregroundStyle(.secondary)
                    } else {
                        Picker("选择日历", selection: $selectedCalendarId) {
                            ForEach(availableCalendars) { calendar in
                                HStack {
                                    Circle()
                                        .fill(Color(hex: calendar.color))
                                        .frame(width: 10, height: 10)
                                    Text(calendar.title)
                                }
                                .tag(Optional(calendar.id))
                            }
                        }
                    }
                }
            }
            .navigationTitle("新日程")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        saveSchedule()
                    }
                    .disabled(title.isEmpty)
                }
            }
            .onAppear {
                let calendar = Calendar.current
                let startOfDay = calendar.startOfDay(for: selectedDate)
                startTime = startOfDay
                endTime = calendar.date(byAdding: .hour, value: 1, to: startOfDay) ?? startOfDay
                
                CalendarSyncService.shared.fetchAllCalendars()
                availableCalendars = CalendarSyncService.shared.getWritableCalendars()
                
                if let lastUsedId = CalendarSyncService.shared.lastUsedCalendarId {
                    if availableCalendars.contains(where: { $0.id == lastUsedId }) {
                        selectedCalendarId = lastUsedId
                    }
                }
                if selectedCalendarId == nil {
                    selectedCalendarId = availableCalendars.first?.id
                }
            }
            .alert("需要日历权限", isPresented: $showingPermissionAlert) {
                Button("确定", role: .cancel) { }
            } message: {
                Text("请在设置中开启日历权限以同步日程到 Apple 日历")
            }
            .alert("创建失败", isPresented: $showingErrorAlert) {
                Button("确定", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
        }
    }
    
    private func saveSchedule() {
        isSaving = true
        
        Task {
            if !CalendarSyncService.shared.isAuthorized {
                let granted = await CalendarSyncService.shared.requestAccess()
                if !granted {
                    await MainActor.run {
                        showingPermissionAlert = true
                        isSaving = false
                    }
                    return
                }
            }
            
            let finalRecurrenceRule: String? = {
                guard let base = recurrenceRuleString else { return nil }
                if base == "FREQ=WEEKLY" {
                    let weekday = Calendar.current.component(.weekday, from: startTime)
                    let daySymbols: [Int: String] = [
                        1: "SU", 2: "MO", 3: "TU", 4: "WE", 5: "TH", 6: "FR", 7: "SA"
                    ]
                    if let symbol = daySymbols[weekday] {
                        return "FREQ=WEEKLY;BYDAY=\(symbol)"
                    }
                }
                return base
            }()

            let scheduleToSave = Schedule(
                title: title,
                startTime: isAllDay ? selectedDate : startTime,
                endTime: isAllDay ? selectedDate : endTime,
                isAllDay: isAllDay,
                location: location,
                notes: notes,
                recurrenceRule: finalRecurrenceRule,
                urlString: urlString.isEmpty ? nil : urlString,
                availabilityRaw: availability.rawValue,
                hasAlarm: hasAlarm,
                alarmOffset: hasAlarm ? alarmOffset : nil
            )
            
            let result = CalendarSyncService.shared.createEvent(from: scheduleToSave, calendarIdentifier: selectedCalendarId)
            
            await MainActor.run {
                if let result = result {
                    scheduleToSave.calendarUID = result.uid
                    scheduleToSave.eventIdentifier = result.eventIdentifier
                } else {
                    errorMessage = "无法创建日程到 Apple 日历，请检查日历权限设置"
                    showingErrorAlert = true
                    isSaving = false
                    return
                }
                
                modelContext.insert(scheduleToSave)
                
                do {
                    try modelContext.save()
                } catch {
                    print("保存日程失败: \(error)")
                }
                
                isSaving = false
                dismiss()
            }
        }
    }
}

#Preview {
    AddScheduleView(selectedDate: Date())
        .modelContainer(for: Schedule.self, inMemory: true)
}
