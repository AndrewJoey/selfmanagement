import SwiftUI
import SwiftData

struct JournalDashboardView: View {
    @Query(sort: \JournalEntry.date, order: .reverse) private var allEntries: [JournalEntry]
    
    @Binding var llmConfig: LLMConfiguration
    
    @State private var timeRangeMode: TimeRangeMode = .week
    @State private var selectedWeekStart: Date
    @State private var selectedMonth: Date
    @State private var showingWeekPicker = false
    @State private var showingMonthPicker = false
    @State private var showingStatsDetail = false
    @State private var isAIExpanded = false
    @State private var isAnalyzing = false
    @State private var aiResult: AIAnalysisResult?
    @State private var errorMessage: String?
    @State private var apiService = LLMAPIService()
    
    init(llmConfig: Binding<LLMConfiguration>) {
        self._llmConfig = llmConfig
        let now = Date()
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: now)
        let daysToSubtract = (weekday == 1) ? 6 : weekday - 2
        let monday = calendar.date(byAdding: .day, value: -daysToSubtract, to: calendar.startOfDay(for: now)) ?? now
        self._selectedWeekStart = State(initialValue: monday)
        self._selectedMonth = State(initialValue: calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? now)
    }
    
    var filteredEntries: [JournalEntry] {
        let calendar = Calendar.current
        
        return allEntries.filter { entry in
            switch timeRangeMode {
            case .week:
                let weekEnd = calendar.date(byAdding: .day, value: 7, to: selectedWeekStart) ?? selectedWeekStart
                return entry.date >= selectedWeekStart && entry.date < weekEnd
            case .month:
                let monthComponents = calendar.dateComponents([.year, .month], from: selectedMonth)
                guard let monthStart = calendar.date(from: monthComponents),
                      let nextMonth = calendar.date(byAdding: .month, value: 1, to: monthStart) else {
                    return false
                }
                return entry.date >= monthStart && entry.date < nextMonth
            }
        }
    }
    
    private var maxAllowedWeekStart: Date {
        let now = Date()
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: now)
        let daysToSubtract = (weekday == 1) ? 6 : weekday - 2
        return calendar.date(byAdding: .day, value: -daysToSubtract, to: calendar.startOfDay(for: now)) ?? now
    }
    
    private var maxAllowedMonthStart: Date {
        let now = Date()
        let calendar = Calendar.current
        return calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? now
    }
    
    var body: some View {
        VStack(spacing: 20) {
            TimeRangePicker(
                timeRangeMode: $timeRangeMode,
                selectedWeekStart: $selectedWeekStart,
                selectedMonth: $selectedMonth,
                showingWeekPicker: $showingWeekPicker,
                showingMonthPicker: $showingMonthPicker,
                maxAllowedWeekStart: maxAllowedWeekStart,
                maxAllowedMonthStart: maxAllowedMonthStart,
                onTimeRangeChanged: { aiResult = nil }
            )
            
            statisticsSection
            
            aiEntryCard
            
            if isAIExpanded {
                aiResultSection
            }
        }
        .padding(.horizontal)
        .sheet(isPresented: $showingStatsDetail) {
            JournalStatsDetailView(entries: allEntries)
        }
        .onAppear {
            apiService.updateConfiguration(llmConfig)
        }
        .onChange(of: llmConfig) { _, newConfig in
            apiService.updateConfiguration(newConfig)
        }
    }
    
    private var statisticsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("📊 统计概览")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            HStack(spacing: 12) {
                StatCard(
                    title: "总体能量",
                    value: filteredEntries.isEmpty ? "-" : averageEnergy,
                    icon: "bolt.fill",
                    color: .orange,
                    onTap: { showingStatsDetail = true }
                )
                
                StatCard(
                    title: "平均心情",
                    value: filteredEntries.isEmpty ? "-" : String(format: "%.1f", averageMood),
                    icon: "face.smiling",
                    color: JournalEntry.moodColor(for: Int(averageMood)),
                    onTap: { showingStatsDetail = true }
                )
                
                StatCard(
                    title: "平均睡眠",
                    value: filteredEntries.isEmpty ? "-" : averageSleep,
                    icon: "moon.zzz",
                    color: .indigo,
                    onTap: { showingStatsDetail = true }
                )
            }
        }
    }
    
    private var aiEntryCard: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "brain.head.profile")
                    .font(.title2)
                    .foregroundStyle(.purple)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("AI 智能分析")
                        .font(.headline)
                    Text("让 AI 帮你总结这\(timeRangeMode.rawValue)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                Button {
                    withAnimation {
                        isAIExpanded.toggle()
                    }
                } label: {
                    Image(systemName: isAIExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            
            if !isAIExpanded {
                Button {
                    withAnimation {
                        isAIExpanded = true
                    }
                } label: {
                    HStack {
                        Text("点击开启 AI 智能洞察")
                            .font(.subheadline)
                        Image(systemName: "arrow.right")
                            .font(.caption)
                    }
                    .foregroundStyle(.purple)
                }
                .padding(.bottom, 8)
            }
        }
    }
    
    private var aiResultSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("💭 AI 洞察")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            if filteredEntries.isEmpty {
                emptyStateView
            } else if isAnalyzing {
                loadingView
            } else if let error = errorMessage {
                errorView(error)
            } else if let result = aiResult {
                resultView(result)
            } else {
                startAnalysisButton
            }
        }
    }
    
    private var emptyStateView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "doc.text")
                .font(.title)
                .foregroundStyle(.secondary)
            
            Text("暂无日记数据")
                .font(.headline)
            
            Text("请先记录几篇日记，再让 AI 分析～")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private var loadingView: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ProgressView()
                    .progressViewStyle(.circular)
                Text("AI 正在分析中...")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            
            Text("正在阅读你的日记，结合心情、睡眠、能量数据，为你生成个性化的总结与建议...")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func errorView(_ error: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "exclamationmark.triangle")
                    .font(.title)
                    .foregroundStyle(.orange)
                
                Text("分析失败")
                    .font(.headline)
            }
            
            Text(error)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            Button {
                Task {
                    await analyzeJournal()
                }
            } label: {
                Text("重新分析")
                    .font(.subheadline)
                    .foregroundStyle(.purple)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func resultView(_ result: AIAnalysisResult) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "sparkles")
                    .font(.title)
                    .foregroundStyle(.purple)
                
                Text("分析完成")
                    .font(.headline)
                    .foregroundStyle(.purple)
                
                Spacer()
                
                Button {
                    Task {
                        await analyzeJournal()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("【总结】")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundStyle(.secondary)
                
                Text(result.summary)
                    .font(.body)
            }
            
            if !result.suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("【建议】")
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundStyle(.secondary)
                    
                    ForEach(result.suggestions, id: \.self) { suggestion in
                        HStack(alignment: .top, spacing: 8) {
                            Text("•")
                                .foregroundStyle(.purple)
                            Text(suggestion)
                                .font(.subheadline)
                        }
                    }
                }
            }
            
            Text("分析于 \(formattedDate(result.analyzedAt))")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private var startAnalysisButton: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "brain.head.profile")
                .font(.title)
                .foregroundStyle(.purple)
            
            Text("准备就绪")
                .font(.headline)
            
            Text("共 \(filteredEntries.count) 篇日记，等待 AI 分析...")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            Button {
                Task {
                    await analyzeJournal()
                }
            } label: {
                HStack {
                    Image(systemName: "play.fill")
                    Text("开始 AI 分析")
                }
                .font(.subheadline)
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Color.purple)
                .clipShape(Capsule())
            }
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func analyzeJournal() async {
        guard !filteredEntries.isEmpty else { return }
        
        isAnalyzing = true
        errorMessage = nil
        
        let entries = filteredEntries.map { entry in
            (
                date: entry.date,
                content: entry.content,
                moodScore: entry.moodScore,
                energyLevel: entry.energyLevel.rawValue,
                sleepDuration: entry.sleepDurationText
            )
        }
        
        if let result = await apiService.analyzeJournal(
            journalEntries: entries,
            timeRange: displayText
        ) {
            aiResult = result
        } else {
            errorMessage = apiService.errorMessage ?? "未知错误"
        }
        
        isAnalyzing = false
    }
    
    private var averageMood: Double {
        guard !filteredEntries.isEmpty else { return 0 }
        let total = filteredEntries.reduce(0) { $0 + $1.moodScore }
        return Double(total) / Double(filteredEntries.count)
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
    
    private var averageEnergy: String {
        guard !filteredEntries.isEmpty else { return "-" }
        let total = filteredEntries.reduce(0) { $0 + $1.energyValue }
        let avg = Double(total) / Double(filteredEntries.count)
        let roundedAvg = (avg * 10).rounded() / 10
        let level = EnergyLevel.fromValue(Int(avg.rounded()))
        return String(format: "%.1f (%@)", roundedAvg, level.rawValue)
    }
    
    private var averageSleep: String {
        guard !filteredEntries.isEmpty else { return "-" }
        let totalMinutes = filteredEntries.reduce(0) { $0 + ($1.sleepHours * 60 + $1.sleepMinutes) }
        let avgMinutes = totalMinutes / filteredEntries.count
        let hours = avgMinutes / 60
        let minutes = avgMinutes % 60
        return "\(hours)h\(minutes)m"
    }
    
    private func formattedDate(_ date: Date) -> String {
        DateFormatter.yearMonthDayTime.string(from: date)
    }
}


#Preview {
    JournalDashboardView(llmConfig: .constant(LLMConfiguration()))
        .modelContainer(for: JournalEntry.self, inMemory: true)
}
