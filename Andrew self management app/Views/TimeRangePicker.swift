import SwiftUI

enum TimeRangeMode: String, CaseIterable {
    case week = "周"
    case month = "月"
}

struct TimeRangePicker: View {
    @Binding var timeRangeMode: TimeRangeMode
    @Binding var selectedWeekStart: Date
    @Binding var selectedMonth: Date
    @Binding var showingWeekPicker: Bool
    @Binding var showingMonthPicker: Bool
    
    let maxAllowedWeekStart: Date
    let maxAllowedMonthStart: Date
    var onTimeRangeChanged: (() -> Void)? = nil
    
    var body: some View {
        VStack(spacing: 12) {
            Picker("模式", selection: $timeRangeMode) {
                ForEach(TimeRangeMode.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: timeRangeMode) { _, _ in
                onTimeRangeChanged?()
            }
            
            HStack {
                Button {
                    navigatePrevious()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                Button {
                    showPicker()
                } label: {
                    HStack(spacing: 4) {
                        Text(displayText)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Image(systemName: "calendar")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                
                Spacer()
                
                Button {
                    navigateNext()
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.title3)
                        .foregroundColor(canNavigateNext ? .secondary : .secondary.opacity(0.3))
                }
                .disabled(!canNavigateNext)
            }
            .padding(.horizontal, 8)
        }
        .popover(isPresented: $showingWeekPicker) {
            WeekPickerView(selectedWeekStart: $selectedWeekStart, isPresented: $showingWeekPicker, maxAllowedWeekStart: maxAllowedWeekStart)
        }
        .popover(isPresented: $showingMonthPicker) {
            MonthPickerView(selectedMonth: $selectedMonth, isPresented: $showingMonthPicker, maxAllowedMonthStart: maxAllowedMonthStart)
        }
    }
    
    private var displayText: String {
        let calendar = Calendar.current
        switch timeRangeMode {
        case .week:
            let weekOfYear = calendar.component(.weekOfYear, from: selectedWeekStart)
            let year = calendar.component(.year, from: selectedWeekStart)
            let monthEnd = calendar.date(byAdding: .day, value: 6, to: selectedWeekStart) ?? selectedWeekStart
            return "\(year)年 第\(weekOfYear)周\n\(DateFormatter.monthDay.string(from: selectedWeekStart))~\(DateFormatter.monthDay.string(from: monthEnd))"
        case .month:
            let components = calendar.dateComponents([.year, .month], from: selectedMonth)
            return "\(components.year ?? 0)年\(components.month ?? 0)月"
        }
    }
    
    private var canNavigateNext: Bool {
        switch timeRangeMode {
        case .week:
            return selectedWeekStart < maxAllowedWeekStart
        case .month:
            return selectedMonth < maxAllowedMonthStart
        }
    }
    
    private func navigatePrevious() {
        let calendar = Calendar.current
        switch timeRangeMode {
        case .week:
            selectedWeekStart = calendar.date(byAdding: .weekOfYear, value: -1, to: selectedWeekStart) ?? selectedWeekStart
        case .month:
            selectedMonth = calendar.date(byAdding: .month, value: -1, to: selectedMonth) ?? selectedMonth
        }
    }
    
    private func navigateNext() {
        let calendar = Calendar.current
        switch timeRangeMode {
        case .week:
            selectedWeekStart = calendar.date(byAdding: .weekOfYear, value: 1, to: selectedWeekStart) ?? selectedWeekStart
        case .month:
            selectedMonth = calendar.date(byAdding: .month, value: 1, to: selectedMonth) ?? selectedMonth
        }
    }
    
    private func showPicker() {
        switch timeRangeMode {
        case .week:
            showingWeekPicker = true
        case .month:
            showingMonthPicker = true
        }
    }
}

struct WeekPickerView: View {
    @Binding var selectedWeekStart: Date
    @Binding var isPresented: Bool
    let maxAllowedWeekStart: Date
    
    @State private var selectedYear: Int
    @State private var selectedWeek: Int
    
    private let calendar = Calendar.current
    
    private var maxYear: Int {
        calendar.component(.year, from: maxAllowedWeekStart)
    }
    
    private var maxWeek: Int {
        let currentYear = calendar.component(.year, from: maxAllowedWeekStart)
        if selectedYear < currentYear {
            return 53
        }
        return calendar.component(.weekOfYear, from: maxAllowedWeekStart)
    }
    
    init(selectedWeekStart: Binding<Date>, isPresented: Binding<Bool>, maxAllowedWeekStart: Date) {
        self._selectedWeekStart = selectedWeekStart
        self._isPresented = isPresented
        self.maxAllowedWeekStart = maxAllowedWeekStart
        let year = calendar.component(.year, from: selectedWeekStart.wrappedValue)
        let week = calendar.component(.weekOfYear, from: selectedWeekStart.wrappedValue)
        self._selectedYear = State(initialValue: year)
        self._selectedWeek = State(initialValue: week)
    }
    
    var body: some View {
        VStack(spacing: 16) {
            Text("选择周")
                .font(.headline)
                .padding(.top)
            
            HStack {
                Picker("年份", selection: $selectedYear) {
                    ForEach((2020...maxYear), id: \.self) { year in
                        Text("\(year)年").tag(year)
                    }
                }
                .pickerStyle(.wheel)
                .frame(width: 120)
                .onChange(of: selectedYear) { _, newYear in
                    if selectedWeek > maxWeekForYear(newYear) {
                        selectedWeek = maxWeekForYear(newYear)
                    }
                }
                
                Picker("周", selection: $selectedWeek) {
                    ForEach(1...maxWeekForSelectedYear, id: \.self) { week in
                        Text("第\(week)周").tag(week)
                    }
                }
                .pickerStyle(.wheel)
                .frame(width: 120)
                .onChange(of: selectedWeek) { _, newWeek in
                    if newWeek > maxWeekForSelectedYear {
                        selectedWeek = maxWeekForSelectedYear
                    }
                }
            }
            .frame(height: 150)
            
            Button("确认") {
                confirmSelection()
            }
            .buttonStyle(.borderedProminent)
            .disabled(!isValidSelection)
            .padding(.bottom)
        }
        .padding()
    }
    
    private var maxWeekForSelectedYear: Int {
        maxWeekForYear(selectedYear)
    }
    
    private func maxWeekForYear(_ year: Int) -> Int {
        if year < maxYear {
            return 53
        }
        return calendar.component(.weekOfYear, from: maxAllowedWeekStart)
    }
    
    private var isValidSelection: Bool {
        var components = DateComponents()
        components.yearForWeekOfYear = selectedYear
        components.weekOfYear = selectedWeek
        components.weekday = 2
        guard let date = calendar.date(from: components) else { return false }
        return date <= maxAllowedWeekStart
    }
    
    private func confirmSelection() {
        var components = DateComponents()
        components.yearForWeekOfYear = selectedYear
        components.weekOfYear = selectedWeek
        components.weekday = 2
        if let date = calendar.date(from: components), date <= maxAllowedWeekStart {
            selectedWeekStart = date
        }
        isPresented = false
    }
}

struct MonthPickerView: View {
    @Binding var selectedMonth: Date
    @Binding var isPresented: Bool
    let maxAllowedMonthStart: Date
    
    @State private var selectedYear: Int
    @State private var selectedMonthValue: Int
    
    private let calendar = Calendar.current
    
    private var maxYear: Int {
        calendar.component(.year, from: maxAllowedMonthStart)
    }
    
    private var maxMonth: Int {
        let currentYear = calendar.component(.year, from: maxAllowedMonthStart)
        if selectedYear < currentYear {
            return 12
        }
        return calendar.component(.month, from: maxAllowedMonthStart)
    }
    
    init(selectedMonth: Binding<Date>, isPresented: Binding<Bool>, maxAllowedMonthStart: Date) {
        self._selectedMonth = selectedMonth
        self._isPresented = isPresented
        self.maxAllowedMonthStart = maxAllowedMonthStart
        let components = calendar.dateComponents([.year, .month], from: selectedMonth.wrappedValue)
        self._selectedYear = State(initialValue: components.year ?? 2024)
        self._selectedMonthValue = State(initialValue: components.month ?? 1)
    }
    
    var body: some View {
        VStack(spacing: 16) {
            Text("选择月份")
                .font(.headline)
                .padding(.top)
            
            HStack {
                Picker("年份", selection: $selectedYear) {
                    ForEach((2020...maxYear), id: \.self) { year in
                        Text("\(year)年").tag(year)
                    }
                }
                .pickerStyle(.wheel)
                .frame(width: 120)
                .onChange(of: selectedYear) { _, newYear in
                    if selectedMonthValue > maxMonthForYear(newYear) {
                        selectedMonthValue = maxMonthForYear(newYear)
                    }
                }
                
                Picker("月份", selection: $selectedMonthValue) {
                    ForEach(1...maxMonthForSelectedYear, id: \.self) { month in
                        Text("\(month)月").tag(month)
                    }
                }
                .pickerStyle(.wheel)
                .frame(width: 100)
                .onChange(of: selectedMonthValue) { _, newMonth in
                    if newMonth > maxMonthForSelectedYear {
                        selectedMonthValue = maxMonthForSelectedYear
                    }
                }
            }
            .frame(height: 150)
            
            Button("确认") {
                confirmSelection()
            }
            .buttonStyle(.borderedProminent)
            .disabled(!isValidSelection)
            .padding(.bottom)
        }
        .padding()
    }
    
    private var maxMonthForSelectedYear: Int {
        maxMonthForYear(selectedYear)
    }
    
    private func maxMonthForYear(_ year: Int) -> Int {
        if year < maxYear {
            return 12
        }
        return calendar.component(.month, from: maxAllowedMonthStart)
    }
    
    private var isValidSelection: Bool {
        var components = DateComponents()
        components.year = selectedYear
        components.month = selectedMonthValue
        components.day = 1
        guard let date = calendar.date(from: components) else { return false }
        return date <= maxAllowedMonthStart
    }
    
    private func confirmSelection() {
        var components = DateComponents()
        components.year = selectedYear
        components.month = selectedMonthValue
        components.day = 1
        if let date = calendar.date(from: components), date <= maxAllowedMonthStart {
            selectedMonth = date
        }
        isPresented = false
    }
}
