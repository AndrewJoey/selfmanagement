import SwiftUI
import SwiftData
import Charts

struct AddJournalView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @State private var date = Date()
    @State private var moodScore: Int = 5
    @State private var energyValue: Int = 5
    @State private var sleepHours: Int = 7
    @State private var sleepMinutes: Int = 0
    @State private var content = ""
    @State private var tagInput = ""
    @State private var tags: [String] = []
    
    @State private var sleepManager = SleepDataManager()
    @State private var useManualSleep = false
    
    var body: some View {
        NavigationStack {
            Form {
                dateSection
                moodSection
                energySection
                sleepSection
                contentSection
                tagSection
            }
            .navigationTitle("写日记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        saveJournal()
                    }
                    .disabled(content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .task {
                await sleepManager.requestAuthorization()
                await sleepManager.fetchSleepData(for: date)
            }
            .onChange(of: date) { _, newDate in
                Task {
                    await sleepManager.fetchSleepData(for: newDate)
                }
            }
        }
    }
    
    private var dateSection: some View {
        Section("日期") {
            DatePicker("选择日期", selection: $date, displayedComponents: [.date])
        }
    }
    
    private var moodSection: some View {
        Section("心情状态（0-10）") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("分数：")
                    Text("\(moodScore)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(JournalEntry.moodColor(for: moodScore))
                    Text("/10")
                        .foregroundStyle(.secondary)
                }
                
                Slider(value: Binding(
                    get: { Double(moodScore) },
                    set: { moodScore = Int($0) }
                ), in: 0...10, step: 1)
                .tint(JournalEntry.moodColor(for: moodScore))
                
                HStack {
                    Text("😢")
                    Spacer()
                    Text("😊")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
    
    private var energySection: some View {
        Section("能量水平") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("水平：")
                    Text("\(energyValue) (\(energyLevelText))")
                        .font(.headline)
                        .foregroundStyle(energyColor)
                }
                
                Slider(value: Binding(
                    get: { Double(energyValue) },
                    set: { energyValue = Int($0) }
                ), in: 0...10, step: 1)
                .tint(energyColor)
                
                HStack {
                    Text("🔴极低")
                    Spacer()
                    Text("💚爆表")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
    
    private var energyLevelText: String {
        EnergyLevel.fromValue(energyValue).rawValue
    }
    
    private var energyColor: Color {
        if energyValue <= 3 {
            return .red
        } else if energyValue <= 6 {
            return .orange
        } else {
            return .green
        }
    }
    
    private var sleepSection: some View {
        Section("前日睡眠时长") {
            if sleepManager.isLoading {
                HStack {
                    Spacer()
                    ProgressView()
                        .padding()
                    Spacer()
                }
            } else if sleepManager.sleepData != nil {
                SleepVisualizationView(
                    sleepData: sleepManager.sleepData!,
                    selectedDate: date
                )
            } else {
                VStack(spacing: 12) {
                    if let error = sleepManager.errorMessage {
                        HStack {
                            Image(systemName: "info.circle")
                            Text(error)
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    
                    manualSleepPicker
                }
            }
        }
    }
    
    private var manualSleepPicker: some View {
        HStack {
            Picker("小时", selection: $sleepHours) {
                ForEach(0..<24, id: \.self) { hour in
                    Text("\(hour)小时").tag(hour)
                }
            }
            .pickerStyle(.wheel)
            .frame(width: 120)
            .clipped()
            
            Picker("分钟", selection: $sleepMinutes) {
                Text("0分钟").tag(0)
                Text("15分钟").tag(15)
                Text("30分钟").tag(30)
                Text("45分钟").tag(45)
            }
            .pickerStyle(.wheel)
            .frame(width: 120)
            .clipped()
        }
        .frame(height: 120)
    }
    
    private var contentSection: some View {
        Section("具体记录内容") {
            TextEditor(text: $content)
                .frame(minHeight: 150)
        }
    }
    
    private var tagSection: some View {
        Section("今日✨tag") {
            HStack {
                TextField("添加标签", text: $tagInput)
                
                Button(action: addTag) {
                    Image(systemName: "plus.circle.fill")
                }
                .disabled(tagInput.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            
            if !tags.isEmpty {
                FlowLayout(spacing: 8) {
                    ForEach(tags, id: \.self) { tag in
                        HStack(spacing: 4) {
                            Text("#\(tag)")
                                .font(.caption)
                            Button(action: { removeTag(tag) }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.caption)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.blue.opacity(0.1))
                        .foregroundStyle(.blue)
                        .clipShape(Capsule())
                    }
                }
            }
        }
    }
    

    
    private func addTag() {
        let trimmed = tagInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && !tags.contains(trimmed) {
            tags.append(trimmed)
            tagInput = ""
        }
    }
    
    private func removeTag(_ tag: String) {
        tags.removeAll { $0 == tag }
    }
    
    private func saveJournal() {
        var finalSleepHours = sleepHours
        var finalSleepMinutes = sleepMinutes
        
        if let sleepData = sleepManager.sleepData {
            finalSleepHours = Int(sleepData.totalSleep) / 3600
            finalSleepMinutes = (Int(sleepData.totalSleep) % 3600) / 60
        }
        
        let newEntry = JournalEntry(
            date: date,
            moodScore: moodScore,
            energyValue: energyValue,
            sleepHours: finalSleepHours,
            sleepMinutes: finalSleepMinutes,
            content: content,
            tags: tags
        )
        
        modelContext.insert(newEntry)
        
        do {
            try modelContext.save()
        } catch {
            print("保存日记失败: \(error)")
        }
        
        dismiss()
    }
}

struct SleepVisualizationView: View {
    let sleepData: SleepStageData
    let selectedDate: Date
    
    private let recommendedSleep: TimeInterval = 8 * 3600
    
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(Color.gray.opacity(0.2), lineWidth: 10)
                    
                    Circle()
                        .trim(from: 0, to: sleepProgress)
                        .stroke(
                            LinearGradient(
                                colors: [Color.indigo, Color.blue],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            style: StrokeStyle(lineWidth: 10, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                    
                    VStack(spacing: 2) {
                        Text(sleepData.sleepDurationText)
                            .font(.subheadline)
                            .fontWeight(.bold)
                        Text("\(Int(sleepData.sleepEfficiency))%")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 80, height: 80)
                
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("睡眠")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    Text(sleepData.sleepDurationText)
                        .font(.title3)
                        .fontWeight(.semibold)
                    
                    HStack {
                        Text("效率")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    Text("\(Int(sleepData.sleepEfficiency))%")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(sleepData.sleepEfficiency >= 85 ? .green : .orange)
                }
                
                Spacer()
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text("睡眠阶段")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                SleepStageChart(data: sleepData)
                    .frame(height: 60)
            }
            
            HStack(spacing: 4) {
                Image(systemName: "apple.logo")
                    .font(.caption2)
                Text("Apple Health")
                    .font(.caption2)
                if sleepData.totalSleep > 0 {
                    Text("•")
                    Text("Apple Watch")
                        .font(.caption2)
                }
            }
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
    }
    
    var sleepProgress: Double {
        min(sleepData.totalSleep / recommendedSleep, 1.0)
    }
}

struct SleepStageChart: View {
    let data: SleepStageData
    
    var chartData: [(stage: String, duration: Double, color: Color)] {
        let deep = max(data.asleepDeep / 3600, 0.1)
        let rem = max(data.asleepREM / 3600, 0.1)
        let core = max(data.asleepCore / 3600, 0.1)
        let awake = max(data.awake / 3600, 0.1)
        return [
            ("深睡", deep, Color(hex: "1a237e")),
            ("REM", rem, Color(hex: "7b1fa2")),
            ("浅睡", core, Color(hex: "64b5f6")),
            ("清醒", awake, Color(hex: "9e9e9e"))
        ]
    }
    
    var body: some View {
        Chart(chartData, id: \.stage) { item in
            BarMark(
                x: .value("Stage", item.stage),
                y: .value("Duration", item.duration)
            )
            .foregroundStyle(item.color)
            .cornerRadius(4)
        }
        .chartYAxis {
            AxisMarks(position: .leading) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let hours = value.as(Double.self) {
                        Text("\(Int(hours))h")
                            .font(.caption2)
                    }
                }
            }
        }
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

#Preview {
    AddJournalView()
        .modelContainer(for: JournalEntry.self, inMemory: true)
}
