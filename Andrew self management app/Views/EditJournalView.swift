import SwiftUI
import SwiftData

struct EditJournalView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    
    @Bindable var entry: JournalEntry
    
    @State private var date: Date
    @State private var moodScore: Int
    @State private var energyValue: Int
    @State private var sleepHours: Int
    @State private var sleepMinutes: Int
    @State private var content: String
    @State private var tagInput = ""
    @State private var tags: [String]
    
    init(entry: JournalEntry) {
        self.entry = entry
        _date = State(initialValue: entry.date)
        _moodScore = State(initialValue: entry.moodScore)
        _energyValue = State(initialValue: entry.energyValue)
        _sleepHours = State(initialValue: entry.sleepHours)
        _sleepMinutes = State(initialValue: entry.sleepMinutes)
        _content = State(initialValue: entry.content)
        _tags = State(initialValue: entry.tags)
    }
    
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
            .navigationTitle("编辑日记")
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
        entry.date = date
        entry.moodScore = moodScore
        entry.energyValue = energyValue
        entry.sleepHours = sleepHours
        entry.sleepMinutes = sleepMinutes
        entry.content = content
        entry.tags = tags
        try? modelContext.save()
        dismiss()
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: JournalEntry.self, configurations: config)
    let entry = JournalEntry(date: Date(), moodScore: 7, energyValue: 8, content: "Test content", tags: ["tag1", "tag2"])
    container.mainContext.insert(entry)
    
    return EditJournalView(entry: entry)
        .modelContainer(container)
}
