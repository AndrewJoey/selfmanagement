import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import UIKit

struct JournalExportView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \JournalEntry.date, order: .reverse) private var allEntries: [JournalEntry]
    
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var isExporting = false
    @State private var exportedFileURL: URL?
    @State private var showingShareSheet = false
    
    init() {
        let now = Date()
        let calendar = Calendar.current
        let oneMonthAgo = calendar.date(byAdding: .month, value: -1, to: now) ?? now
        _startDate = State(initialValue: calendar.startOfDay(for: oneMonthAgo))
        _endDate = State(initialValue: calendar.startOfDay(for: now))
    }
    
    private var filteredEntries: [JournalEntry] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: startDate)
        guard let endNext = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: endDate)) else {
            return []
        }
        return allEntries.filter { entry in
            entry.date >= start && entry.date < endNext
        }
    }
    
    private var displayDateRange: String {
        "\(formatDate(startDate)) ~ \(formatDate(endDate))"
    }
    
    var body: some View {
        NavigationStack {
            List {
                timeRangeSection
                previewSection
                exportButtonSection
            }
            .navigationTitle("批量导出日记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingShareSheet) {
                if let url = exportedFileURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }
    
    private var timeRangeSection: some View {
        Section {
            DatePicker("起始日期", selection: $startDate, in: ...Date(), displayedComponents: .date)
                .datePickerStyle(.compact)
            
            DatePicker("结束日期", selection: $endDate, in: ...Date(), displayedComponents: .date)
                .datePickerStyle(.compact)
        } header: {
            Text("选择导出范围")
        }
    }
    
    private var previewSection: some View {
        Section {
            HStack {
                Text("日期范围")
                Spacer()
                Text(displayDateRange)
                    .foregroundStyle(.secondary)
            }
            
            HStack {
                Text("日记数量")
                Spacer()
                Text("\(filteredEntries.count) 篇")
                    .foregroundStyle(.secondary)
            }
            
            if filteredEntries.isEmpty {
                Text("该范围内暂无日记")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(filteredEntries.prefix(3), id: \.id) { entry in
                    HStack {
                        Text(formatDate(entry.date))
                            .font(.subheadline)
                        Spacer()
                        Text("\(entry.moodScore)分 | \(entry.energyValue)能量")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if filteredEntries.count > 3 {
                    Text("... 还有 \(filteredEntries.count - 3) 篇")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("预览")
        }
    }
    
    private var exportButtonSection: some View {
        Section {
            Button {
                exportJournal()
            } label: {
                HStack {
                    Spacer()
                    if isExporting {
                        ProgressView()
                            .padding(.trailing, 8)
                    }
                    Text(isExporting ? "导出中..." : "导出 CSV 文件")
                        .fontWeight(.medium)
                    Spacer()
                }
            }
            .disabled(filteredEntries.isEmpty || isExporting)
        }
    }
    
    private func exportJournal() {
        isExporting = true
        
        let csvContent = generateCSV()
        
        let fileName = "journal_export_\(formatDateForFileName(Date())).csv"
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent(fileName)
        
        do {
            try csvContent.write(to: fileURL, atomically: true, encoding: .utf8)
            exportedFileURL = fileURL
            isExporting = false
            showingShareSheet = true
        } catch {
            isExporting = false
        }
    }
    
    private func generateCSV() -> String {
        var csv = "date,content,moodScore,energyValue,sleepHours,sleepMinutes,tags\n"
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        
        for entry in filteredEntries {
            let date = dateFormatter.string(from: entry.date)
            let content = escapeCSV(entry.content)
            let mood = entry.moodScore
            let energy = entry.energyValue
            let sleepH = entry.sleepHours
            let sleepM = entry.sleepMinutes
            let tags = escapeCSV(entry.tags.joined(separator: ","))
            
            csv += "\(date),\(content),\(mood),\(energy),\(sleepH),\(sleepM),\(tags)\n"
        }
        
        return csv
    }
    
    private func escapeCSV(_ string: String) -> String {
        if string.contains(",") || string.contains("\"") || string.contains("\n") {
            let escaped = string.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return string
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
    
    private func formatDateForFileName(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd_HHmmss"
        return formatter.string(from: date)
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

#Preview {
    JournalExportView()
        .modelContainer(for: JournalEntry.self, inMemory: true)
}
