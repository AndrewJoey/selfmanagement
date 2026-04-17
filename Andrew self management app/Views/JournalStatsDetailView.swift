import SwiftUI
import SwiftData
import Charts

struct JournalStatsDetailView: View {
    @Environment(\.dismiss) private var dismiss
    
    let entries: [JournalEntry]
    
    @State private var timeRangeMode: TimeRangeMode = .week
    @State private var selectedWeekStart: Date
    @State private var selectedMonth: Date
    @State private var showingWeekPicker = false
    @State private var showingMonthPicker = false
    
    private let calendar = Calendar.current
    
    init(entries: [JournalEntry]) {
        self.entries = entries
        let now = Date()
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: now)
        let daysToSubtract = (weekday == 1) ? 6 : weekday - 2
        let monday = cal.date(byAdding: .day, value: -daysToSubtract, to: cal.startOfDay(for: now)) ?? now
        _selectedWeekStart = State(initialValue: monday)
        _selectedMonth = State(initialValue: cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now)
    }
    
    private var maxAllowedWeekStart: Date {
        calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())) ?? Date()
    }
    
    private var maxAllowedMonthStart: Date {
        calendar.date(from: calendar.dateComponents([.year, .month], from: Date())) ?? Date()
    }
    
    private var fullDateRange: ClosedRange<Date> {
        switch timeRangeMode {
        case .week:
            let weekEnd = calendar.date(byAdding: .day, value: 6, to: selectedWeekStart) ?? selectedWeekStart
            return selectedWeekStart...weekEnd
        case .month:
            let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: selectedMonth)) ?? selectedMonth
            let dayCount = calendar.range(of: .day, in: .month, for: selectedMonth)?.count ?? 30
            let endOfMonth = calendar.date(byAdding: .day, value: dayCount - 1, to: startOfMonth) ?? startOfMonth
            return startOfMonth...endOfMonth
        }
    }
    
    private var filteredEntries: [JournalEntry] {
        switch timeRangeMode {
        case .week:
            let weekEnd = calendar.date(byAdding: .day, value: 6, to: selectedWeekStart) ?? selectedWeekStart
            return entries.filter { $0.date >= selectedWeekStart && $0.date <= weekEnd }
        case .month:
            let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: selectedMonth)) ?? selectedMonth
            let dayCount = calendar.range(of: .day, in: .month, for: selectedMonth)?.count ?? 30
            let endOfMonth = calendar.date(byAdding: .day, value: dayCount - 1, to: startOfMonth) ?? startOfMonth
            return entries.filter { $0.date >= startOfMonth && $0.date <= endOfMonth }
        }
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    TimeRangePicker(
                        timeRangeMode: $timeRangeMode,
                        selectedWeekStart: $selectedWeekStart,
                        selectedMonth: $selectedMonth,
                        showingWeekPicker: $showingWeekPicker,
                        showingMonthPicker: $showingMonthPicker,
                        maxAllowedWeekStart: maxAllowedWeekStart,
                        maxAllowedMonthStart: maxAllowedMonthStart
                    )
                    energySection
                    moodSection
                    sleepSection
                }
                .padding()
            }
            .navigationTitle("统计详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private var energySection: some View {
        EnergyChartSection(entries: filteredEntries, timeRangeMode: timeRangeMode, dateRange: fullDateRange)
    }
    
    private var moodSection: some View {
        MoodChartSection(entries: filteredEntries, timeRangeMode: timeRangeMode, dateRange: fullDateRange)
    }
    
    private var sleepSection: some View {
        SleepChartSection(entries: filteredEntries, timeRangeMode: timeRangeMode, dateRange: fullDateRange)
    }
}

#Preview {
    let entries = [
        JournalEntry(date: Date().addingTimeInterval(-86400 * 6), moodScore: 7, energyValue: 7, sleepHours: 7, sleepMinutes: 30),
        JournalEntry(date: Date().addingTimeInterval(-86400 * 5), moodScore: 8, energyValue: 8, sleepHours: 8, sleepMinutes: 0),
        JournalEntry(date: Date().addingTimeInterval(-86400 * 4), moodScore: 6, energyValue: 5, sleepHours: 6, sleepMinutes: 30),
        JournalEntry(date: Date().addingTimeInterval(-86400 * 3), moodScore: 7, energyValue: 6, sleepHours: 7, sleepMinutes: 15),
        JournalEntry(date: Date().addingTimeInterval(-86400 * 2), moodScore: 8, energyValue: 9, sleepHours: 9, sleepMinutes: 0),
        JournalEntry(date: Date().addingTimeInterval(-86400), moodScore: 7, energyValue: 7, sleepHours: 7, sleepMinutes: 0),
        JournalEntry(date: Date(), moodScore: 8, energyValue: 8, sleepHours: 7, sleepMinutes: 30)
    ]
    return JournalStatsDetailView(entries: entries)
}
