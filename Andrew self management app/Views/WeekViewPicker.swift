import SwiftUI

struct WeekViewPicker: View {
    @Binding var selectedDate: Date
    @State private var showingDatePicker = false
    
    private let calendar = Calendar.current
    
    var body: some View {
        VStack(spacing: 8) {
            headerView
            weekDaysView
        }
        .padding()
        .sheet(isPresented: $showingDatePicker) {
            NavigationStack {
                DatePicker(
                    "选择日期",
                    selection: $selectedDate,
                    displayedComponents: [.date]
                )
                .datePickerStyle(.graphical)
                .navigationTitle("选择日期")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") {
                            showingDatePicker = false
                        }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
    
    private var headerView: some View {
        HStack {
            Button {
                changeWeek(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body)
                    .foregroundStyle(.blue)
            }
            
            Button {
                showingDatePicker = true
            } label: {
                HStack(spacing: 4) {
                    Text(weekRangeText)
                        .font(.subheadline)
                        .fontWeight(.medium)
                    Image(systemName: "chevron.down")
                        .font(.caption2)
                }
                .foregroundStyle(.blue)
            }
            
            Button {
                changeWeek(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.body)
                    .foregroundStyle(.blue)
            }
        }
        .padding(.horizontal, 4)
    }
    
    private var weekDaysView: some View {
        HStack(spacing: 0) {
            ForEach(weekDays, id: \.self) { date in
                dayCell(for: date)
            }
        }
    }
    
    private func dayCell(for date: Date) -> some View {
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        let isToday = calendar.isDateInToday(date)
        let weekday = calendar.component(.weekday, from: date)
        let weekdaySymbol = weekdaySymbols[weekday - 1]
        
        return Button {
            selectedDate = date
        } label: {
            VStack(spacing: 4) {
                Text(weekdaySymbol)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                
                ZStack {
                    if isSelected {
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 36, height: 36)
                    } else if isToday {
                        Circle()
                            .stroke(Color.blue, lineWidth: 1)
                            .frame(width: 36, height: 36)
                    }
                    
                    Text("\(calendar.component(.day, from: date))")
                        .font(.subheadline)
                        .fontWeight(isToday ? .bold : .regular)
                        .foregroundStyle(isSelected ? .white : (isToday ? .blue : .primary))
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
    
    private var weekRangeText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "M月d日"
        
        let startOfWeek = getStartOfWeek(for: selectedDate)
        let endOfWeek = calendar.date(byAdding: .day, value: 6, to: startOfWeek)!
        
        let startText = formatter.string(from: startOfWeek)
        let endText = formatter.string(from: endOfWeek)
        
        return "\(startText) - \(endText)"
    }
    
    private var weekDays: [Date] {
        let startOfWeek = getStartOfWeek(for: selectedDate)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: startOfWeek) }
    }
    
    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let firstWeekday = calendar.firstWeekday
        let reordered = Array(symbols[(firstWeekday - 1)...]) + Array(symbols[..<(firstWeekday - 1)])
        return reordered
    }
    
    private func getStartOfWeek(for date: Date) -> Date {
        var components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        components.weekday = calendar.firstWeekday
        return calendar.date(from: components) ?? date
    }
    
    private func changeWeek(by value: Int) {
        if let newDate = calendar.date(byAdding: .weekOfYear, value: value, to: selectedDate) {
            selectedDate = newDate
        }
    }
}

#Preview {
    WeekViewPicker(selectedDate: .constant(Date()))
}
