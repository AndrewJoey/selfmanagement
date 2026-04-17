import SwiftUI
import Charts

struct MoodChartSection: View {
    let entries: [JournalEntry]
    let timeRangeMode: TimeRangeMode
    let dateRange: ClosedRange<Date>
    
    private let calendar = Calendar.current
    
    private var sortedMoodEntries: [JournalEntry] {
        entries.sorted { $0.date < $1.date }
    }
    
    private struct ChartDataPoint: Identifiable, Hashable {
        let id = UUID()
        let date: Date
        let dayString: String
        let hasData: Bool
        let moodScore: Int?
        var mood: Int { moodScore! }
    }
    
    private var chartDataPoints: [ChartDataPoint] {
        var points: [ChartDataPoint] = []
        let startDate = calendar.startOfDay(for: dateRange.lowerBound)
        var currentDate = startDate
        
        while currentDate <= calendar.startOfDay(for: dateRange.upperBound) {
            let entry = entries.first { calendar.isDate($0.date, inSameDayAs: currentDate) }
            let dayNumber = calendar.component(.day, from: currentDate)
            
            points.append(ChartDataPoint(
                date: currentDate,
                dayString: dayNumber.description,
                hasData: entry != nil,
                moodScore: entry?.moodScore
            ))
            
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }
        
        return points
    }
    
    private var continuousSegments: [[ChartDataPoint]] {
        var segments: [[ChartDataPoint]] = []
        var currentSegment: [ChartDataPoint] = []
        
        for point in chartDataPoints {
            if point.hasData {
                currentSegment.append(point)
            } else {
                if !currentSegment.isEmpty {
                    segments.append(currentSegment)
                    currentSegment = []
                }
            }
        }
        
        if !currentSegment.isEmpty {
            segments.append(currentSegment)
        }
        
        return segments
    }
    
    private var distributionData: [(group: MoodChartGroup, count: Int)] {
        var counts: [MoodChartGroup: Int] = [:]
        for group in MoodChartGroup.allCases {
            counts[group] = 0
        }
        for entry in entries {
            for g in MoodChartGroup.allCases {
                if g.range.contains(entry.moodScore) {
                    counts[g, default: 0] += 1
                    break
                }
            }
        }
        return MoodChartGroup.allCases.map { (group: $0, count: counts[$0] ?? 0) }
    }
    
    private var xAxisStrideCount: Int {
        timeRangeMode == .week ? 1 : 3
    }
    
    private var averageMood: Double {
        guard !entries.isEmpty else { return 0 }
        return Double(entries.map { $0.moodScore }.reduce(0, +)) / Double(entries.count)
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
            Image(systemName: "face.smiling.fill")
                .foregroundStyle(.red)
            Text("心情")
                .font(.headline)
        }
    }
    
    private var chartView: some View {
        Chart {
            ForEach(Array(continuousSegments.enumerated()), id: \.offset) { item in
                let segmentIdx = item.offset
                let segment = item.element
                
                ForEach(segment.indices, id: \.self) { pointIdx in
                    let point = segment[pointIdx]
                    
                    if pointIdx > 0 {
                        let prevPoint = segment[pointIdx - 1]
                        LineMark(
                            x: .value("日期", prevPoint.dayString),
                            y: .value("心情", Double(prevPoint.mood))
                        )
                        .foregroundStyle(.pink)
                        .interpolationMethod(.catmullRom)
                    }
                    
                    PointMark(
                        x: .value("日期", point.dayString),
                        y: .value("心情", Double(point.mood))
                    )
                    .foregroundStyle(.pink)
                }
            }
        }
        .chartYScale(domain: 0...10)
        .chartXAxis {
            AxisMarks(values: chartDataPoints.map { $0.dayString }) { _ in
                AxisGridLine()
                AxisValueLabel()
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: [0, 2, 4, 6, 8, 10]) { _ in
                AxisGridLine()
                AxisValueLabel()
            }
        }
        .frame(height: 150)
    }
    
    private var averageView: some View {
        Text("平均😊 \(averageMood, specifier: "%.1f")")
            .font(.caption)
            .foregroundStyle(.pink)
    }
    
    private var distributionListView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("心情分布")
                .font(.caption)
                .foregroundStyle(.secondary)
            
            ForEach(distributionData, id: \.group) { item in
                HStack {
                    Text(item.group.emoji)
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
        JournalEntry(date: Date().addingTimeInterval(-86400 * 6), moodScore: 7, energyValue: 7, sleepHours: 7),
        JournalEntry(date: Date().addingTimeInterval(-86400 * 5), moodScore: 8, energyValue: 8, sleepHours: 8),
        JournalEntry(date: Date().addingTimeInterval(-86400 * 4), moodScore: 6, energyValue: 5, sleepHours: 6),
        JournalEntry(date: Date().addingTimeInterval(-86400 * 3), moodScore: 7, energyValue: 6, sleepHours: 7),
        JournalEntry(date: Date().addingTimeInterval(-86400 * 2), moodScore: 8, energyValue: 9, sleepHours: 8),
        JournalEntry(date: Date().addingTimeInterval(-86400), moodScore: 7, energyValue: 7, sleepHours: 7),
        JournalEntry(date: Date(), moodScore: 8, energyValue: 8, sleepHours: 7)
    ]
    let calendar = Calendar.current
    let now = Date()
    let startOfWeek = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now))!
    let endOfWeek = calendar.date(byAdding: .day, value: 6, to: startOfWeek)!
    return MoodChartSection(entries: entries, timeRangeMode: .week, dateRange: startOfWeek...endOfWeek)
        .padding()
}