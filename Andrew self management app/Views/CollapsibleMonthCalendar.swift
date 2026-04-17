import SwiftUI

struct CollapsibleMonthCalendar: View {
    @Binding var selectedDate: Date
    @State private var isExpanded = false
    
    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible()), count: 7)
    
    var body: some View {
        VStack(spacing: 0) {
            headerView
            Divider()
            if isExpanded {
                expandedCalendarView
            } else {
                collapsedCalendarView
            }
        }
        .padding()
    }
    
    private var headerView: some View {
        HStack {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Text(monthYearText)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            
            Spacer()
            
            HStack(spacing: 16) {
                Button {
                    changeMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.body)
                        .foregroundStyle(.blue)
                }
                .buttonStyle(.plain)
                
                Button {
                    changeMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.body)
                        .foregroundStyle(.blue)
                }
                .buttonStyle(.plain)
            }
        }
    }
    
    private var collapsedCalendarView: some View {
        VStack(spacing: 4) {
            weekdayHeader
            weekRows(weeksToShow: 2)
        }
    }
    
    private var expandedCalendarView: some View {
        VStack(spacing: 4) {
            weekdayHeader
            monthGrid
        }
    }
    
    private var weekdayHeader: some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(weekdaySymbols, id: \.self) { symbol in
                Text(symbol)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }
    
    private var monthGrid: some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(daysInMonth(), id: \.self) { day in
                if let date = day {
                    DayCellView(
                        date: date,
                        isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                        isToday: calendar.isDateInToday(date),
                        isCurrentMonth: calendar.isDate(date, equalTo: selectedDate, toGranularity: .month)
                    ) {
                        selectedDate = date
                    }
                } else {
                    Color.clear
                        .frame(height: 36)
                }
            }
        }
    }
    
    private func weekRows(weeksToShow: Int) -> some View {
        let weeks = weeksToShow
        let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: selectedDate))!
        let range = calendar.range(of: .day, in: .month, for: startOfMonth)!
        let firstWeekday = calendar.component(.weekday, from: startOfMonth)
        let leadingEmptyDays = firstWeekday - 1
        
        var allDays: [Date?] = []
        for i in 0..<(leadingEmptyDays + range.count) {
            if i < leadingEmptyDays {
                allDays.append(nil)
            } else {
                let day = i - leadingEmptyDays + 1
                if let date = calendar.date(byAdding: .day, value: day - 1, to: startOfMonth) {
                    allDays.append(date)
                } else {
                    allDays.append(nil)
                }
            }
        }
        
        let weekCount = (allDays.count + 6) / 7
        let displayWeeks = min(weekCount, weeks)
        
        return VStack(spacing: 4) {
            ForEach(0..<displayWeeks, id: \.self) { weekIndex in
                HStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { dayIndex in
                        let index = weekIndex * 7 + dayIndex
                        if index < allDays.count, let date = allDays[index] {
                            DayCellView(
                                date: date,
                                isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                                isToday: calendar.isDateInToday(date),
                                isCurrentMonth: calendar.isDate(date, equalTo: selectedDate, toGranularity: .month)
                            ) {
                                selectedDate = date
                            }
                        } else {
                            Color.clear
                                .frame(width: 36, height: 36)
                        }
                    }
                }
            }
        }
    }
    
    private var monthYearText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "M月 yyyy"
        return formatter.string(from: selectedDate)
    }
    
    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let firstWeekday = calendar.firstWeekday
        let reordered = Array(symbols[(firstWeekday - 1)...]) + Array(symbols[..<(firstWeekday - 1)])
        return reordered
    }
    
    private func daysInMonth() -> [Date?] {
        let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: selectedDate))!
        let range = calendar.range(of: .day, in: .month, for: startOfMonth)!
        let firstWeekday = calendar.component(.weekday, from: startOfMonth)
        let leadingEmptyDays = firstWeekday - 1
        
        var days: [Date?] = Array(repeating: nil, count: leadingEmptyDays)
        for day in range {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: startOfMonth) {
                days.append(date)
            }
        }
        
        let trailingEmptyDays = (7 - (days.count % 7)) % 7
        days.append(contentsOf: Array(repeating: nil, count: trailingEmptyDays))
        
        return days
    }
    
    private func changeMonth(by value: Int) {
        if let newDate = calendar.date(byAdding: .month, value: value, to: selectedDate) {
            selectedDate = newDate
        }
    }
}

struct DayCellView: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let isCurrentMonth: Bool
    let onTap: () -> Void
    
    private let calendar = Calendar.current
    
    var body: some View {
        Button {
            onTap()
        } label: {
            Text("\(calendar.component(.day, from: date))")
                .font(.subheadline)
                .frame(width: 36, height: 36)
                .foregroundStyle(foregroundColor)
                .background(backgroundColor)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }
    
    private var foregroundColor: Color {
        if isSelected {
            return .white
        } else if !isCurrentMonth {
            return .secondary.opacity(0.5)
        } else if isToday {
            return .blue
        } else {
            return .primary
        }
    }
    
    private var backgroundColor: Color {
        if isSelected {
            return .blue
        } else if isToday {
            return .blue.opacity(0.15)
        } else {
            return .clear
        }
    }
}

#Preview {
    CollapsibleMonthCalendar(selectedDate: .constant(Date()))
}
