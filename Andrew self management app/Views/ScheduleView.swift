import SwiftUI
import SwiftData
import UIKit

struct ScheduleView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Schedule.startTime) private var schedules: [Schedule]
    @Query(sort: \TodoItem.dueDate) private var allTasks: [TodoItem]
    
    @State private var showingAddSchedule = false
    @State private var selectedDate = Date()
    @State private var selectedSchedule: Schedule?
    @State private var selectedTask: TodoItem?
    @State private var scheduleToEdit: Schedule?
    @State private var taskToEdit: TodoItem?
    @State private var showingCalendarSettings = false
    @State private var showingOrphanedAlert = false
    @State private var orphanedSchedules: [Schedule] = []
    @State private var showingAllDaySection = false
    
    var todaySchedules: [Schedule] {
        let calendar = Calendar.current
        
        var result: [Schedule] = []
        var seenMasterUIDs: Set<String> = []
        
        print("[todaySchedules] schedules count: \(schedules.count), selectedDate: \(selectedDate)")
        
        for schedule in schedules {
            print("[todaySchedules] checking: \(schedule.title), isException: \(schedule.isException), recurrenceRule: \(schedule.recurrenceRule ?? "nil"), startTime: \(schedule.startTime)")
            
            if schedule.isException {
                if let exceptionDate = schedule.exceptionDate,
                   calendar.isDate(exceptionDate, inSameDayAs: selectedDate) {
                    result.append(schedule)
                    if let masterUID = schedule.masterEventUID {
                        seenMasterUIDs.insert(masterUID)
                    }
                }
            } else {
                if let masterUID = schedule.calendarUID, seenMasterUIDs.contains(masterUID) {
                    continue
                }
                
                if let rule = schedule.recurrenceRule {
                    let matches = matchesRecurrenceRule(date: selectedDate, rule: rule, startDate: schedule.startTime)
                    print("[todaySchedules]   rule=\(rule), matches=\(matches)")
                    if matches {
                        result.append(schedule)
                    }
                } else {
                    let sameDay = calendar.isDate(schedule.startTime, inSameDayAs: selectedDate)
                    print("[todaySchedules]   no rule, sameDay=\(sameDay)")
                    if sameDay {
                        result.append(schedule)
                    }
                }
            }
        }
        
        print("[todaySchedules] returning \(result.count) schedules")
        return result.sorted { $0.startTime < $1.startTime }
    }
    
    func matchesRecurrenceRule(date: Date, rule: String, startDate: Date) -> Bool {
        let calendar = Calendar.current
        
        guard let freqRange = rule.range(of: "FREQ=") else { return false }
        let freqStartIndex = freqRange.upperBound
        let remainderAfterFreq = String(rule[freqStartIndex...])
        let semicolonPos = remainderAfterFreq.firstIndex(of: ";") ?? remainderAfterFreq.firstIndex(of: "=")
        let freqString: String
        if let pos = semicolonPos {
            let distance = remainderAfterFreq.distance(from: remainderAfterFreq.startIndex, to: pos)
            freqString = String(remainderAfterFreq.prefix(distance))
        } else {
            freqString = remainderAfterFreq
        }
        
        // 解析 INTERVAL
        var interval = 1
        if let intervalRange = rule.range(of: "INTERVAL=") {
            let intervalStartIndex = intervalRange.upperBound
            let remainderAfterInterval = String(rule[intervalStartIndex...])
            if let semicolon = remainderAfterInterval.firstIndex(of: ";") {
                let distance = remainderAfterInterval.distance(from: remainderAfterInterval.startIndex, to: semicolon)
                interval = Int(remainderAfterInterval.prefix(distance)) ?? 1
            } else {
                interval = Int(remainderAfterInterval) ?? 1
            }
        }
        
        switch freqString {
        case "DAILY":
            // 每 N 天
            let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: startDate), to: calendar.startOfDay(for: date)).day ?? 0
            return days >= 0 && days % interval == 0
            
        case "WEEKLY":
            // 每 N 周，检查星期几
            let startWeek = calendar.dateInterval(of: .weekOfYear, for: startDate)
            let currentWeek = calendar.dateInterval(of: .weekOfYear, for: date)
            guard let sw = startWeek, let cw = currentWeek else { return false }
            let weeks = calendar.dateComponents([.weekOfYear], from: sw.start, to: cw.start).weekOfYear ?? 0
            guard weeks >= 0 && weeks % interval == 0 else { return false }
            
            // 检查 BYDAY
            if let byDayRange = rule.range(of: "BYDAY=") {
                let byDayStartIndex = byDayRange.upperBound
                let remainderAfterByDay = String(rule[byDayStartIndex...])
                let byDayEnd = remainderAfterByDay.firstIndex(of: ";") ?? remainderAfterByDay.endIndex
                let byDayString = String(remainderAfterByDay[..<byDayEnd])
                
                let daySymbols: [String: Int] = [
                    "SU": 1, "MO": 2, "TU": 3, "WE": 4, "TH": 5, "FR": 6, "SA": 7
                ]
                let requiredDays = byDayString.split(separator: ",").compactMap { daySymbols[String($0)] }
                let selectedWeekday = calendar.component(.weekday, from: date)
                return requiredDays.contains(selectedWeekday)
            }
            // 无 BYDAY：检查是否是同一天
            return calendar.isDate(date, inSameDayAs: startDate)
            
        case "MONTHLY":
            // 每 N 月，检查日期
            let startComponents = calendar.dateComponents([.year, .month, .day], from: startDate)
            let currentComponents = calendar.dateComponents([.year, .month, .day], from: date)
            guard let sy = startComponents.year, let sm = startComponents.month, let sd = startComponents.day,
                  let cy = currentComponents.year, let cm = currentComponents.month, let cd = currentComponents.day else {
                return false
            }
            // 日期必须匹配
            guard cd == sd else { return false }
            // 月份差必须是 interval 的倍数
            let monthDiff = (cy - sy) * 12 + (cm - sm)
            return monthDiff >= 0 && monthDiff % interval == 0
            
        case "YEARLY":
            // 每 N 年，检查月日
            let startComponents = calendar.dateComponents([.month, .day], from: startDate)
            let currentComponents = calendar.dateComponents([.month, .day], from: date)
            guard let sm = startComponents.month, let sd = startComponents.day,
                  let cm = currentComponents.month, let cd = currentComponents.day else {
                return false
            }
            // 月日必须匹配
            guard sm == cm && sd == cd else { return false }
            // 年份差必须是 interval 的倍数
            let yearDiff = (calendar.component(.year, from: date) - calendar.component(.year, from: startDate))
            return yearDiff >= 0 && yearDiff % interval == 0
            
        default:
            return false
        }
    }
    
    var todayAllDaySchedules: [Schedule] {
        todaySchedules.filter { $0.isAllDay }
    }
    
    var todayTimedSchedules: [Schedule] {
        todaySchedules.filter { !$0.isAllDay }
    }
    
    var allDaySummaryText: String {
        let count = todayAllDaySchedules.count
        if count == 0 {
            return ""
        }
        
        let allTitles = todayAllDaySchedules.map { $0.title }
        let result = allTitles.joined(separator: "; ")
        
        return result
    }
    
    var todayTasks: [TodoItem] {
        let calendar = Calendar.current
        return allTasks.filter { task in
            guard let dueDate = task.dueDate else { return false }
            return !task.isCompleted && calendar.isDate(dueDate, inSameDayAs: selectedDate)
        }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    WeekViewPicker(selectedDate: $selectedDate)
                    
                    Divider()
                    
                    if todayTasks.isEmpty && todaySchedules.isEmpty {
                        VStack(spacing: 16) {
                            Image(systemName: "calendar.badge.clock")
                                .font(.system(size: 60))
                                .foregroundStyle(.secondary)
                            Text("当日无安排")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                            Text("点击右上角 + 添加日程或任务")
                                .font(.subheadline)
                                .foregroundStyle(.tertiary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.top, 100)
                    } else {
                        LazyVStack(spacing: 16) {
                            if !todayTasks.isEmpty {
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack {
                                        Image(systemName: "checkmark.circle")
                                            .foregroundStyle(.orange)
                                        Text("截止今日的任务")
                                            .font(.headline)
                                            .foregroundStyle(.orange)
                                    }
                                    .padding(.horizontal)
                                    .padding(.top, 16)
                                    
                                    ForEach(todayTasks) { task in
                                        TaskRowCardView(task: task)
                                            .onTapGesture {
                                                selectedTask = task
                                            }
                                    }
                                }
                            }
                            
                            if !todaySchedules.isEmpty {
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack {
                                        Image(systemName: "calendar")
                                            .foregroundStyle(.blue)
                                        Text("今日日程")
                                            .font(.headline)
                                            .foregroundStyle(.blue)
                                    }
                                    .padding(.horizontal)
                                    .padding(.top, 16)
                                    
                                    if !todayAllDaySchedules.isEmpty {
                                        allDaySection
                                    }
                                    
                                    ForEach(todayTimedSchedules) { schedule in
                                        ScheduleRowCardView(schedule: schedule, onEdit: { scheduleToEdit = schedule })
                                            .onTapGesture {
                                                selectedSchedule = schedule
                                            }
                                    }
                                }
                            }
                        }
                        .padding(.bottom, 20)
                    }
                }
            }
            .navigationTitle("日程")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showingCalendarSettings = true
                    } label: {
                        Image(systemName: "gear")
                    }
                }
                
                ToolbarItem {
                    Button {
                        showingAddSchedule = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddSchedule) {
                AddScheduleView(selectedDate: selectedDate)
            }
            .sheet(item: $selectedSchedule) { schedule in
                ScheduleDetailView(schedule: schedule, onEdit: { scheduleToEdit = schedule }, onDelete: { selectedSchedule = nil })
            }
            .sheet(item: $selectedTask) { task in
                TaskDetailView(task: task, onEdit: { taskToEdit = task })
            }
            .sheet(item: $scheduleToEdit) { schedule in
                EditScheduleView(schedule: schedule)
            }
            .sheet(isPresented: $showingCalendarSettings) {
                CalendarSelectionView()
            }
            .onAppear {
                performSyncIfNeeded()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                performSyncIfNeeded()
            }
            .onChange(of: CalendarSyncService.shared.orphanedScheduleUIDs) { _, _ in
                checkOrphanedSchedules()
            }
            .alert("发现孤立日程", isPresented: $showingOrphanedAlert) {
                Button("查看") {
                    showOrphanedSchedules()
                }
                Button("忽略", role: .cancel) {
                    showingOrphanedAlert = false
                }
            } message: {
                Text("有 \(orphanedSchedules.count) 个日程在 Apple 日历中未找到，您希望保留还是删除？")
            }
        }
    }
    
    private func performSyncIfNeeded() {
        guard CalendarSyncService.shared.shouldForceSync() else { return }
        
        let calendar = Calendar.current
        let now = Date()
        let startDate = calendar.date(byAdding: .month, value: -6, to: now) ?? now
        let endDate = calendar.date(byAdding: .month, value: 6, to: now) ?? now
        
        Task {
            await CalendarSyncService.shared.syncToLocalCache(
                modelContext: modelContext,
                from: startDate,
                to: endDate
            )
            
            await MainActor.run {
                checkOrphanedSchedules()
            }
        }
    }
    
    private func checkOrphanedSchedules() {
        let orphaned = CalendarSyncService.shared.getOrphanedSchedules(modelContext: modelContext)
        if !orphaned.isEmpty {
            orphanedSchedules = orphaned
            showingOrphanedAlert = true
        }
    }
    
    private func showOrphanedSchedules() {
        showingOrphanedAlert = false
    }
    
    private var allDaySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showingAllDaySection.toggle()
                }
            } label: {
                HStack {
                    Image(systemName: "sun.max")
                        .foregroundStyle(.orange)
                    Text("全天日程：\(allDaySummaryText)")
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer()
                    if todayAllDaySchedules.count > 1 {
                        Text("共\(todayAllDaySchedules.count)项")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Image(systemName: showingAllDaySection ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                .background(Color.orange.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .padding(.horizontal)
            
            if showingAllDaySection {
                ForEach(todayAllDaySchedules) { schedule in
                    AllDayScheduleRowView(schedule: schedule)
                        .onTapGesture {
                            selectedSchedule = schedule
                        }
                }
                .padding(.horizontal)
            }
        }
    }
}

struct TaskRowCardView: View {
    @Bindable var task: TodoItem
    
    var body: some View {
        HStack(spacing: 12) {
            Button {
                task.isCompleted.toggle()
            } label: {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(task.isCompleted ? .green : .secondary)
            }
            .buttonStyle(.plain)
            
            VStack(alignment: .leading, spacing: 6) {
                Text(task.title)
                    .font(.headline)
                    .strikethrough(task.isCompleted)
                    .foregroundStyle(task.isCompleted ? .secondary : .primary)
                
                HStack(spacing: 8) {
                    priorityBadge
                    
                    if !task.itemDescription.isEmpty {
                        Text(task.itemDescription)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
    }
    
    var priorityBadge: some View {
        Text(task.priority.rawValue)
            .font(.caption)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(priorityColor.opacity(0.2))
            .foregroundStyle(priorityColor)
            .clipShape(Capsule())
    }
    
    var priorityColor: Color {
        switch task.priority {
        case .high: return .red
        case .medium: return .orange
        case .low: return .green
        }
    }
}

struct ScheduleRowCardView: View {
    let schedule: Schedule
    var onEdit: (() -> Void)?
    
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .center, spacing: 2) {
                Text(timeString(from: schedule.startTime))
                    .font(.headline)
                Text(timeString(from: schedule.endTime))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 60)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(schedule.title)
                    .font(.headline)
                
                if !schedule.location.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "location")
                            .font(.caption)
                        Text(schedule.location)
                            .font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }
                
                if !schedule.notes.isEmpty {
                    Text(schedule.notes)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
        .contextMenu {
            if let onEdit = onEdit {
                Button {
                    onEdit()
                } label: {
                    Label("编辑", systemImage: "pencil")
                }
            }
        }
    }
    
    func timeString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

struct AllDayScheduleRowView: View {
    let schedule: Schedule
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "sun.max")
                .foregroundStyle(.orange)
                .frame(width: 24)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(schedule.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                if !schedule.location.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "location")
                            .font(.caption2)
                        Text(schedule.location)
                            .font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct ScheduleDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let schedule: Schedule
    var onEdit: (() -> Void)?
    var onDelete: (() -> Void)?
    @State private var showingDeleteConfirmation = false
    @State private var showingDeleteScopeAlert = false
    
    private var isEditingException: Bool {
        schedule.isException
    }
    
    private var isRecurringMaster: Bool {
        schedule.recurrenceRule != nil && !schedule.isException
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 8) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.system(size: 50))
                            .foregroundStyle(.blue)
                        
                        Text(schedule.title)
                            .font(.title)
                            .fontWeight(.bold)
                            .multilineTextAlignment(.center)
                        
                        if isEditingException {
                            Text("重复日程的修改实例")
                                .font(.caption)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .background(Color.orange.opacity(0.2))
                                .foregroundStyle(.orange)
                                .clipShape(Capsule())
                        } else if isRecurringMaster {
                            Text("重复日程")
                                .font(.caption)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .background(Color.blue.opacity(0.2))
                                .foregroundStyle(.blue)
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.top, 20)
                    
                    VStack(spacing: 16) {
                        detailCard(icon: "clock", title: "时间", content: timeRangeText)
                        
                        detailCard(icon: "calendar", title: "日期", content: dateText)
                        
                        if !schedule.location.isEmpty {
                            detailCard(icon: "location", title: "地点", content: schedule.location)
                        }
                        
                        if !schedule.notes.isEmpty {
                            detailCard(icon: "note.text", title: "备注", content: schedule.notes)
                        }
                    }
                    .padding(.horizontal)
                    
                    Spacer()
                }
            }
            .navigationTitle("日程详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let onEdit = onEdit {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("编辑") {
                            dismiss()
                            onEdit()
                        }
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .bottomBar) {
                    Button(role: .destructive) {
                        if isEditingException {
                            showingDeleteConfirmation = true
                        } else if isRecurringMaster {
                            showingDeleteScopeAlert = true
                        } else {
                            showingDeleteConfirmation = true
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
            .alert("删除范围", isPresented: $showingDeleteScopeAlert) {
                Button("仅此事件") {
                    deleteSchedule(editScope: .singleInstance)
                }
                Button("整个系列") {
                    deleteSchedule(editScope: .entireSeries)
                }
                Button("取消", role: .cancel) { }
            } message: {
                Text("此日程是重复日程。您希望只删除这一次，还是删除整个系列？")
            }
            .alert("确认删除", isPresented: $showingDeleteConfirmation) {
                Button("取消", role: .cancel) { }
                Button("删除", role: .destructive) {
                    deleteSchedule(editScope: isRecurringMaster ? .entireSeries : .singleInstance)
                }
            } message: {
                Text(isEditingException ? 
                     "确定要删除「\(schedule.title)」的这一实例吗？此操作无法撤销。" :
                     "确定要删除「\(schedule.title)」吗？此操作无法撤销。")
            }
        }
    }
    
    enum EditScope {
        case singleInstance
        case entireSeries
    }
    
    private func deleteSchedule(editScope: EditScope) {
        if let eventId = schedule.eventIdentifier {
            _ = CalendarSyncService.shared.deleteEvent(eventIdentifier: eventId)
        }
        
        modelContext.delete(schedule)
        try? modelContext.save()
        
        onDelete?()
        dismiss()
    }
    
    var timeRangeText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return "\(formatter.string(from: schedule.startTime)) - \(formatter.string(from: schedule.endTime))"
    }
    
    var dateText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy年MM月dd日 EEEE"
        return formatter.string(from: schedule.startTime)
    }
    
    @ViewBuilder
    func detailCard(icon: String, title: String, content: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.body)
                    .foregroundStyle(.blue)
                    .frame(width: 24)
                
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            
            Text(content)
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct TaskDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var task: TodoItem
    var onEdit: (() -> Void)?
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 8) {
                        Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 50))
                            .foregroundStyle(task.isCompleted ? .green : .orange)
                        
                        Text(task.title)
                            .font(.title)
                            .fontWeight(.bold)
                            .multilineTextAlignment(.center)
                            .strikethrough(task.isCompleted)
                        
                        if task.isCompleted {
                            Text("已完成")
                                .font(.caption)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .background(Color.green.opacity(0.2))
                                .foregroundStyle(.green)
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.top, 20)
                    
                    VStack(spacing: 16) {
                        detailCard(icon: "flag", title: "优先级", content: task.priority.rawValue, color: priorityColor)
                        
                        if let dueDate = task.dueDate {
                            detailCard(icon: "calendar", title: "截止日期", content: dateText(dueDate), color: .blue)
                        }
                        
                        if !task.itemDescription.isEmpty {
                            detailCard(icon: "text.alignleft", title: "描述", content: task.itemDescription, color: .purple)
                        }
                        
                        detailCard(icon: "clock", title: "创建时间", content: dateText(task.createdAt), color: .gray)
                        
                        Button {
                            task.isCompleted.toggle()
                        } label: {
                            HStack {
                                Image(systemName: task.isCompleted ? "circle" : "checkmark.circle.fill")
                                Text(task.isCompleted ? "标记未完成" : "标记完成")
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(task.isCompleted ? Color.orange.opacity(0.2) : Color.green.opacity(0.2))
                            .foregroundStyle(task.isCompleted ? .orange : .green)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    .padding(.horizontal)
                    
                    Spacer()
                }
            }
            .navigationTitle("任务详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let onEdit = onEdit {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("编辑") {
                            dismiss()
                            onEdit()
                        }
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    var priorityColor: Color {
        switch task.priority {
        case .high: return .red
        case .medium: return .orange
        case .low: return .green
        }
    }
    
    func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy年MM月dd日 HH:mm"
        return formatter.string(from: date)
    }
    
    @ViewBuilder
    func detailCard(icon: String, title: String, content: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.body)
                    .foregroundStyle(color)
                    .frame(width: 24)
                
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            
            Text(content)
                .font(.body)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    ScheduleView()
        .modelContainer(for: [Schedule.self, TodoItem.self], inMemory: true)
}
