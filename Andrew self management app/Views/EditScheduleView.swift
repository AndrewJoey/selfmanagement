import SwiftUI
import SwiftData
import EventKit

struct EditScheduleView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @Bindable var schedule: Schedule
    
    @State private var title: String
    @State private var location: String
    @State private var notes: String
    @State private var isAllDay: Bool
    @State private var startTime: Date
    @State private var endTime: Date
    @State private var urlString: String
    @State private var availability: EKEventAvailability
    @State private var hasAlarm: Bool
    @State private var alarmOffset: TimeInterval
    @State private var showingDeleteConfirmation = false
    @State private var showingEditScopeAlert = false

    private let alarmPresets: [(label: String, offset: TimeInterval)] = [
        ("准时", 0),
        ("提前5分钟", -300),
        ("提前15分钟", -900),
        ("提前30分钟", -1800),
        ("提前1小时", -3600)
    ]
    
    private var isEditingException: Bool {
        schedule.isException
    }
    
    private var isRecurringMaster: Bool {
        schedule.recurrenceRule != nil && !schedule.isException
    }
    
    init(schedule: Schedule) {
        self.schedule = schedule
        _title = State(initialValue: schedule.title)
        _location = State(initialValue: schedule.location)
        _notes = State(initialValue: schedule.notes)
        _isAllDay = State(initialValue: schedule.isAllDay)
        _startTime = State(initialValue: schedule.startTime)
        _endTime = State(initialValue: schedule.endTime)
        _urlString = State(initialValue: schedule.urlString ?? "")
        _availability = State(initialValue: schedule.availability)
        _hasAlarm = State(initialValue: schedule.hasAlarm)
        _alarmOffset = State(initialValue: schedule.alarmOffset ?? -900)
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("日程信息") {
                    TextField("日程标题", text: $title)
                    
                    TextField("地点（可选）", text: $location)
                    
                    if isEditingException {
                        Text("这是重复日程的修改实例")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    } else if isRecurringMaster {
                        Text("这是重复日程")
                            .font(.caption)
                            .foregroundStyle(.blue)
                    }
                }
                
                Section("时间") {
                    Toggle("全天", isOn: $isAllDay)
                    
                    DatePicker("开始时间", selection: $startTime, displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute])
                    
                    DatePicker("结束时间", selection: $endTime, displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute])
                }
                
                Section("备注") {
                    TextField("备注（可选）", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("编辑日程")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if isRecurringMaster {
                            showingEditScopeAlert = true
                        } else {
                            saveSchedule(editScope: .singleInstance)
                        }
                    }
                    .disabled(title.isEmpty)
                }
                
                ToolbarItem(placement: .bottomBar) {
                    Button(role: .destructive) {
                        if isEditingException {
                            showingDeleteConfirmation = true
                        } else {
                            showingEditScopeAlert = true
                        }
                    } label: {
                        HStack {
                            Image(systemName: "trash")
                            Text(isEditingException ? "删除此实例" : "删除日程")
                        }
                        .foregroundStyle(.red)
                    }
                }
            }
            .alert("编辑范围", isPresented: $showingEditScopeAlert) {
                Button("仅此事件") {
                    saveSchedule(editScope: .singleInstance)
                }
                Button("整个系列") {
                    saveSchedule(editScope: .entireSeries)
                }
                Button("取消", role: .cancel) { }
            } message: {
                Text(isRecurringMaster ? 
                     "此日程是重复日程。您希望只更改这一次，还是更改整个系列？" :
                     "此日程是重复日程的一部分。您希望只删除这一次，还是删除整个系列？")
            }
            .alert("确认删除", isPresented: $showingDeleteConfirmation) {
                Button("取消", role: .cancel) { }
                Button("删除此实例", role: .destructive) {
                    deleteSchedule(editScope: .singleInstance)
                }
            } message: {
                Text("确定要删除「\(schedule.title)」的这一实例吗？此操作无法撤销。")
            }
        }
    }
    
    enum EditScope {
        case singleInstance
        case entireSeries
    }
    
    private func saveSchedule(editScope: EditScope) {
        schedule.title = title
        schedule.location = location
        schedule.notes = notes
        schedule.isAllDay = isAllDay
        schedule.startTime = startTime
        schedule.endTime = endTime
        
        if editScope == .singleInstance && isEditingException {
            if let eventId = schedule.eventIdentifier {
                _ = CalendarSyncService.shared.updateExceptionInstance(eventIdentifier: eventId, with: schedule)
            }
        } else {
            if let eventId = schedule.eventIdentifier {
                _ = CalendarSyncService.shared.updateEvent(eventIdentifier: eventId, with: schedule)
            }
        }
        
        try? modelContext.save()
        dismiss()
    }
    
    private func deleteSchedule(editScope: EditScope) {
        if editScope == .singleInstance || !isRecurringMaster {
            if let eventId = schedule.eventIdentifier {
                _ = CalendarSyncService.shared.deleteEvent(eventIdentifier: eventId)
            }
            modelContext.delete(schedule)
        } else {
            if let eventId = schedule.eventIdentifier {
                _ = CalendarSyncService.shared.deleteEvent(eventIdentifier: eventId)
            }
            modelContext.delete(schedule)
        }
        
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Schedule.self, configurations: config)
    let schedule = Schedule(title: "Test Schedule", startTime: Date(), endTime: Date().addingTimeInterval(3600))
    container.mainContext.insert(schedule)
    
    return EditScheduleView(schedule: schedule)
        .modelContainer(container)
}
