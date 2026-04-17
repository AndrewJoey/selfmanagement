import SwiftUI
import Charts

struct SleepChartSection: View {
    let entries: [JournalEntry]
    let timeRangeMode: TimeRangeMode
    let dateRange: ClosedRange<Date>
    
    private let calendar = Calendar.current
    
    private struct ChartDataPoint: Identifiable {
        let id = UUID()
        let date: Date
        let dayString: String
        let hasData: Bool
        let hours: Double?
        let label: String
    }
    
    private var chartDataPoints: [ChartDataPoint] {
        var points: [ChartDataPoint] = []
        let startDate = calendar.startOfDay(for: dateRange.lowerBound)
        var currentDate = startDate
        
        while currentDate <= calendar.startOfDay(for: dateRange.upperBound) {
            let entry = entries.first { calendar.isDate($0.date, inSameDayAs: currentDate) }
            
            let totalHours = entry?.sleepTotalHours
            let label: String
            if let e = entry {
                label = "\(e.sleepHours)h\(e.sleepMinutes > 0 ? "\(e.sleepMinutes)m" : "")"
            } else {
                label = "-"
            }
            
            let dayNumber = calendar.component(.day, from: currentDate)
            let dayString = dayNumber.description
            
            points.append(ChartDataPoint(
                date: currentDate,
                dayString: dayString,
                hasData: entry != nil,
                hours: totalHours,
                label: label
            ))
            
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }
        
        return points
    }
    
    private var maxSleepHours: Double {
        entries.map { $0.sleepTotalHours }.max() ?? 8
    }
    
    private var yAxisMax: Double {
        max(maxSleepHours + 2, 10)
    }
    
    private var distributionData: [(group: SleepChartGroup, count: Int)] {
        var counts: [SleepChartGroup: Int] = [:]
        for group in SleepChartGroup.allCases {
            counts[group] = 0
        }
        for entry in entries {
            let totalMinutes = entry.sleepHours * 60 + entry.sleepMinutes
            for g in SleepChartGroup.allCases {
                if g.range.contains(totalMinutes) {
                    counts[g, default: 0] += 1
                    break
                }
            }
        }
        return SleepChartGroup.allCases.map { (group: $0, count: counts[$0] ?? 0) }
    }
    
    private var xAxisStrideCount: Int {
        timeRangeMode == .week ? 1 : 3
    }
    
    private var xAxisDayStrings: [String] {
        var strings: [String] = []
        var current = dateRange.lowerBound
        while current <= dateRange.upperBound {
            let dayNumber = calendar.component(.day, from: current)
            strings.append(dayNumber.description)
            current = calendar.date(byAdding: .day, value: xAxisStrideCount, to: current)!
        }
        return strings
    }
    
    private var averageSleep: Double {
        guard !entries.isEmpty else { return 0 }
        return entries.map { $0.sleepTotalHours }.reduce(0, +) / Double(entries.count)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            headerView
            
            chartView
            
            averageView
            
            distributionListView
        }
        .padding()
        .background(Color(.systemBackground))
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    
    private var headerView: some View {
        HStack {
            Image(systemName: "moon.zzz.fill")
                .foregroundStyle(.indigo)
            Text("睡眠")
                .font(.headline)
        }
    }
    
    private var chartView: some View {
        return Chart {
            ForEach(chartDataPoints) { point in
                if point.hasData, let hours = point.hours {
                    BarMark(
                        x: .value("日期", point.dayString),
                        y: .value("睡眠", hours)
                    )
                    .foregroundStyle(.indigo.gradient)
                    .annotation(position: .top) {
                        Text(point.label)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    BarMark(
                        x: .value("日期", point.dayString),
                        y: .value("睡眠", 0)
                    )
                    .foregroundStyle(.indigo.opacity(0.1))
                    .annotation(position: .top) {
                        Text("-")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartYScale(domain: 0...yAxisMax)
        .chartXAxis {
            AxisMarks(values: xAxisDayStrings) { _ in
                AxisGridLine()
                AxisValueLabel()
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let hours = value.as(Double.self) {
                        Text("\(Int(hours))h")
                            .font(.caption2)
                    }
                }
            }
        }
        .frame(height: 150)
    }
    
    private var averageView: some View {
        Text("平均😴 \(averageSleep, specifier: "%.1f")h")
            .font(.caption)
            .foregroundStyle(.indigo)
    }
    
    private var distributionListView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("睡眠分布")
                .font(.caption)
                .foregroundStyle(.secondary)
            
            ForEach(distributionData, id: \.group) { item in
                HStack {
                    Text(item.group.rawValue)
                        .font(.caption)
                    Spacer()
                    Text("\(item.count)天")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

#Preview {
    let entries = [
        JournalEntry(date: Date().addingTimeInterval(-86400 * 6), moodScore: 7, energyValue: 7, sleepHours: 5, sleepMinutes: 30),
        JournalEntry(date: Date().addingTimeInterval(-86400 * 5), moodScore: 8, energyValue: 8, sleepHours: 8, sleepMinutes: 0),
        JournalEntry(date: Date().addingTimeInterval(-86400 * 4), moodScore: 6, energyValue: 5, sleepHours: 6, sleepMinutes: 30),
        JournalEntry(date: Date().addingTimeInterval(-86400 * 3), moodScore: 7, energyValue: 6, sleepHours: 7, sleepMinutes: 15),
        JournalEntry(date: Date().addingTimeInterval(-86400 * 2), moodScore: 8, energyValue: 9, sleepHours: 9, sleepMinutes: 0),
        JournalEntry(date: Date().addingTimeInterval(-86400), moodScore: 7, energyValue: 7, sleepHours: 7, sleepMinutes: 0),
        JournalEntry(date: Date(), moodScore: 8, energyValue: 8, sleepHours: 7, sleepMinutes: 30)
    ]
    let calendar = Calendar.current
    let now = Date()
    let startOfWeek = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now))!
    let endOfWeek = calendar.date(byAdding: .day, value: 6, to: startOfWeek)!
    return SleepChartSection(entries: entries, timeRangeMode: .week, dateRange: startOfWeek...endOfWeek)
        .padding()
}