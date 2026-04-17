import SwiftUI
import SwiftData

struct JournalView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \JournalEntry.date, order: .reverse) private var entries: [JournalEntry]
    
    @State private var showingAddJournal = false
    @State private var selectedEntry: JournalEntry?
    @State private var showingDashboard = true
    @State private var showingSettings = false
    @State private var llmConfig = LLMConfiguration()
    @State private var journalToEdit: JournalEntry?
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    if showingDashboard {
                        JournalDashboardView(llmConfig: $llmConfig)
                            .padding(.bottom, 16)
                        
                        Divider()
                            .padding(.horizontal)
                    }
                    
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("📝 日记列表")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                            
                            Spacer()
                            
                            Button {
                                withAnimation {
                                    showingDashboard.toggle()
                                }
                            } label: {
                                Image(systemName: showingDashboard ? "chevron.up" : "chevron.down")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal)
                        
                        if entries.isEmpty {
                            VStack(spacing: 16) {
                                Image(systemName: "book.closed")
                                    .font(.system(size: 60))
                                    .foregroundStyle(.secondary)
                                Text("暂无日记")
                                    .font(.headline)
                                Text("点击 + 写日记")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 60)
                        } else {
                            LazyVStack(spacing: 12) {
                                ForEach(entries) { entry in
                                    JournalRowView(entry: entry)
                                        .onTapGesture {
                                            selectedEntry = entry
                                        }
                                        .contextMenu {
                                            Button {
                                                journalToEdit = entry
                                            } label: {
                                                Label("编辑", systemImage: "pencil")
                                            }
                                            
                                            Button(role: .destructive) {
                                                deleteEntry(entry)
                                            } label: {
                                                Label("删除", systemImage: "trash")
                                            }
                                        }
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                    .padding(.top, 16)
                }
            }
            .navigationTitle("日记")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gear")
                    }
                }
                
                ToolbarItem {
                    Button {
                        showingAddJournal = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddJournal) {
                AddJournalView()
            }
            .sheet(isPresented: $showingSettings) {
                JournalSettingsView(llmConfig: $llmConfig) { newConfig in
                    if let data = try? JSONEncoder().encode(newConfig) {
                        UserDefaults.standard.set(data, forKey: "llmConfiguration")
                    }
                }
            }
            .onAppear {
                if let data = UserDefaults.standard.data(forKey: "llmConfiguration"),
                   let config = try? JSONDecoder().decode(LLMConfiguration.self, from: data) {
                    llmConfig = config
                }
            }
            .sheet(item: $selectedEntry) { entry in
                JournalDetailView(entry: entry, onEdit: { journalToEdit = entry })
            }
            .sheet(item: $journalToEdit) { entry in
                EditJournalView(entry: entry)
            }
        }
    }
    
    private func deleteEntry(_ entry: JournalEntry) {
        modelContext.delete(entry)
        try? modelContext.save()
    }
}

struct JournalRowView: View {
    let entry: JournalEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(formattedDate(entry.date))
                    .font(.headline)
                Spacer()
                Text("心情: \(entry.moodScore)")
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(JournalEntry.moodColor(for: entry.moodScore).opacity(0.2))
                    .foregroundStyle(JournalEntry.moodColor(for: entry.moodScore))
                    .clipShape(Capsule())
            }
            
            HStack(spacing: 12) {
                Label(entry.energyLevel.rawValue, systemImage: "bolt")
                    .font(.caption)
                    .foregroundStyle(.orange)
                
                Label(entry.sleepDurationText, systemImage: "moon.zzz")
                    .font(.caption)
                    .foregroundStyle(.blue)
            }
            
            Text(entry.content)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    func formattedDate(_ date: Date) -> String {
        DateFormatter.slashMonthDay.string(from: date)
    }
}

struct JournalDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let entry: JournalEntry
    var onEdit: (() -> Void)?
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 8) {
                        Image(systemName: "book.fill")
                            .font(.system(size: 50))
                            .foregroundStyle(.blue)
                        
                        Text(formattedDate(entry.date))
                            .font(.title2)
                            .fontWeight(.bold)
                    }
                    .padding(.top, 20)
                    
                    HStack(spacing: 16) {
                        moodCard
                        energyCard
                        sleepCard
                    }
                    .padding(.horizontal)
                    
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "text.alignleft")
                                .foregroundStyle(.purple)
                            Text("具体记录内容")
                                .font(.headline)
                        }
                        
                        Text(entry.content.isEmpty ? "无" : entry.content)
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .background(Color(.systemGray6))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .padding(.horizontal)
                    
                    if !entry.tags.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Image(systemName: "tag")
                                    .foregroundStyle(.blue)
                                Text("今日✨tag")
                                    .font(.headline)
                            }
                            
                            FlowLayout(spacing: 8) {
                                ForEach(entry.tags, id: \.self) { tag in
                                    Text("#\(tag)")
                                        .font(.caption)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color.blue.opacity(0.1))
                                        .foregroundStyle(.blue)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                    
                    Spacer()
                }
            }
            .navigationTitle("日记详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let onEdit = onEdit {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button("编辑") {
                            dismiss()
                            onEdit()
                        }
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    var moodCard: some View {
        VStack(spacing: 8) {
            Text("\(entry.moodScore)")
                .font(.title)
                .fontWeight(.bold)
                .foregroundStyle(JournalEntry.moodColor(for: entry.moodScore))
            Text("心情")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 80)
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    var energyCard: some View {
        VStack(spacing: 4) {
            Text(entry.energyLevel.emoji)
                .font(.title2)
            Text(entry.energyLevel.rawValue)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("\(entry.energyValue)")
                .font(.caption2)
                .foregroundStyle(.orange)
        }
        .frame(maxWidth: .infinity, minHeight: 80)
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    var sleepCard: some View {
        VStack(spacing: 8) {
            Image(systemName: "moon.zzz")
                .font(.title)
                .foregroundStyle(.blue)
            Text(entry.sleepDurationText)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 80)
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    func formattedDate(_ date: Date) -> String {
        DateFormatter.yearMonthDayWeekday.string(from: date)
    }
}

#Preview {
    JournalView()
        .modelContainer(for: JournalEntry.self, inMemory: true)
}
