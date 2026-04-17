import SwiftUI
import Charts

struct EnergyChartSection: View {
    let entries: [JournalEntry]
    let timeRangeMode: TimeRangeMode
    let dateRange: ClosedRange<Date>
    
    private let calendar = Calendar.current
    
    private var sortedEntries: [JournalEntry] {
        entries.sorted { $0.date < $1.date }
    }
    
    private struct ChartDataPoint: Identifiable, Hashable {
        let id = UUID()
        let date: Date
        let dayString: String
        let hasData: Bool
        let energyValue: Int?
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
                energyValue: entry?.energyValue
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
    
    private var distributionData: [(group: EnergyLevel, count: Int)] {
        var counts: [EnergyLevel: Int] = [:]
        for group in EnergyLevel.allCases {
            counts[group] = 0
        }
        for entry in entries {
            for g in EnergyLevel.allCases {
                if g.range.contains(entry.energyValue) {
                    counts[g, default: 0] += 1
                    break
                }
            }
        }
        return EnergyLevel.allCases.map { (group: $0, count: counts[$0] ?? 0) }
    }
    
    private var xAxisStrideCount: Int {
        timeRangeMode == .week ? 1 : 3
    }
    
    private var averageEnergy: Double {
        guard !entries.isEmpty else { return 0 }
        return Double(entries.map { $0.energyValue }.reduce(0, +)) / Double(entries.count)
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
            Image(systemName: "bolt.fill")
                .foregroundStyle(.orange)
            Text("能量")
                .font(.headline)
        }
    }
    
    private var chartView: some View {
        Chart {
            ForEach(0..<continuousSegments.count, id: \.self) { segmentIdx in
                let segment = continuousSegments[segmentIdx]
                segmentLineAndPoints(segment: segment, segmentIdx: segmentIdx)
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
    
    @ChartContentBuilder
    private func segmentLineAndPoints(segment: [ChartDataPoint], segmentIdx: Int) -> some ChartContent {
        ForEach(0..<segment.count, id: \.self) { pointIdx in
            let point = segment[pointIdx]
            
            if pointIdx > 0 {
                let prevPoint = segment[pointIdx - 1]
                LineMark(
                    x: .value("日期", prevPoint.dayString),
                    y: .value("能量", Double(prevPoint.energyValue!))
                )
                .foregroundStyle(.orange)
                .interpolationMethod(.catmullRom)
            }
            
            PointMark(
                x: .value("日期", point.dayString),
                y: .value("能量", Double(point.energyValue!))
            )
            .foregroundStyle(.orange)
        }
    }
    
    private var averageView: some View {
        Text("平均⚡ \(averageEnergy, specifier: "%.1f")")
            .font(.caption)
            .foregroundStyle(.orange)
    }
    
    private var distributionListView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("能量分布")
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
    return EnergyChartSection(entries: entries, timeRangeMode: .week, dateRange: startOfWeek...endOfWeek)
        .padding()
}
