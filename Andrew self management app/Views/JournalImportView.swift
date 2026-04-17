import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import UIKit

struct JournalImportView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \JournalEntry.date, order: .reverse) private var existingEntries: [JournalEntry]
    
    @State private var showingFilePicker = false
    @State private var selectedFileURL: URL?
    @State private var parsedEntries: [ParsedJournalEntry] = []
    @State private var isImporting = false
    @State private var showingResult = false
    @State private var importResultMessage = ""
    @State private var importSuccessCount = 0
    @State private var importSkippedCount = 0
    @State private var showingFormatHelp = false
    @State private var pastedContent = ""
    @State private var showingParseError = false
    @State private var showingParseResult = false
    @State private var parseResultMessage = ""
    
    var body: some View {
        NavigationStack {
            List {
                formatSection
                aiHelpSection
                pastedContentSection
                fileSelectionSection
                if !parsedEntries.isEmpty {
                    previewSection
                }
                if !parsedEntries.isEmpty {
                    importButtonSection
                }
            }
            .navigationTitle("批量导入日记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingFilePicker) {
                DocumentPickerView(selectedURL: $selectedFileURL)
            }
            .onChange(of: selectedFileURL) { _, newURL in
                if let url = newURL {
                    parseFile(at: url)
                }
            }
            .alert("导入结果", isPresented: $showingResult) {
                Button("确定") {
                    if importSuccessCount > 0 || importSkippedCount > 0 {
                        dismiss()
                    }
                }
            } message: {
                Text(importResultMessage)
            }
            .alert("解析失败", isPresented: $showingParseError) {
                Button("确定", role: .cancel) { }
            } message: {
                Text("无法解析，请检查您的格式")
            }
            .alert("解析结果", isPresented: $showingParseResult) {
                Button("确定", role: .cancel) { }
            } message: {
                Text(parseResultMessage)
            }
        }
    }
    
    private var formatSection: some View {
        Section {
            DisclosureGroup("查看格式说明", isExpanded: $showingFormatHelp) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("支持 CSV 或 Markdown 格式")
                        .font(.headline)
                    
                    Group {
                        Text("CSV 格式")
                            .font(.subheadline)
                            .fontWeight(.bold)
                        
                        Text("date,content,moodScore,energyValue,sleepHours,sleepMinutes,tags")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        
                        Text("2024-03-18,\"今天状态不错\",8,7,7,30,\"运动,早起\"")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Divider()
                    
                    Group {
                        Text("Markdown 格式")
                            .font(.subheadline)
                            .fontWeight(.bold)
                        
                        Text("## 2024-03-18")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        
                        Text("- **心情分数**: 8")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        
                        Text("- **能量值**: 7")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        
                        Text("- **睡眠时长**: 7小时30分钟")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        
                        Text("- **内容**: 今天状态不错")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        
                        Text("- **标签**: 运动,早起")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 8)
            }
        } header: {
            Text("文件格式")
        }
    }
    
    private var aiHelpSection: some View {
        Section {
            Button {
                copyPromptToClipboard()
            } label: {
                HStack {
                    Image(systemName: "wand.and.stars")
                        .foregroundStyle(.purple)
                    Text("让AI帮你规范格式")
                    Spacer()
                    Image(systemName: "doc.on.doc")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            Text("点击后将会复制一段提示词，将你原有的日记文件和提示词交给任意AI（如ChatGPT, 豆包, Grok等）即可生成可完美导入的文件")
                .font(.caption)
                .foregroundStyle(.secondary)
        } header: {
            Text("AI 辅助")
        }
    }
    
    private var pastedContentSection: some View {
        Section {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $pastedContent)
                    .frame(height: 150)
                
                if pastedContent.isEmpty {
                    Text("在此粘贴日记内容...")
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 8)
                        .allowsHitTesting(false)
                }
            }
            .frame(height: 150)
            .frame(maxWidth: .infinity)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
            )
            
            if !pastedContent.isEmpty {
                Button {
                    parsePastedContent()
                } label: {
                    HStack {
                        Spacer()
                        Text("解析粘贴的内容")
                            .fontWeight(.medium)
                        Spacer()
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        } header: {
            Text("或直接粘贴内容")
        }
    }
    
    private var fileSelectionSection: some View {
        Section {
            Button {
                showingFilePicker = true
            } label: {
                HStack {
                    Image(systemName: "doc.badge.plus")
                        .foregroundStyle(.blue)
                    Text(selectedFileURL == nil ? "选择文件" : "重新选择文件")
                    Spacer()
                    if selectedFileURL != nil {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    }
                }
            }
            
            if let url = selectedFileURL {
                Text(url.lastPathComponent)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("选择文件")
        }
    }
    
    private var previewSection: some View {
        Section {
            HStack {
                Text("解析结果")
                Spacer()
                Text("\(parsedEntries.count) 篇")
                    .foregroundStyle(.secondary)
            }
            
            ForEach(parsedEntries.prefix(5), id: \.date) { entry in
                VStack(alignment: .leading, spacing: 4) {
                    Text(formatDate(entry.date))
                        .font(.subheadline)
                        .fontWeight(.medium)
                    Text(entry.content.prefix(50) + (entry.content.count > 50 ? "..." : ""))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            if parsedEntries.count > 5 {
                Text("... 还有 \(parsedEntries.count - 5) 篇")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("预览")
        }
    }
    
    private var importButtonSection: some View {
        Section {
            Button {
                importJournal()
            } label: {
                HStack {
                    Spacer()
                    if isImporting {
                        ProgressView()
                            .padding(.trailing, 8)
                    }
                    Text(isImporting ? "导入中..." : "开始导入")
                        .fontWeight(.medium)
                    Spacer()
                }
            }
            .disabled(isImporting)
        }
    }
    
    private func parseFile(at url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        
        do {
            let content = try String(contentsOf: url, encoding: .utf8)
            
            let fileExtension = url.pathExtension.lowercased()
            if fileExtension == "csv" {
                parsedEntries = parseCSV(content)
            } else if fileExtension == "md" || fileExtension == "markdown" {
                parsedEntries = parseMarkdown(content)
            } else {
                parsedEntries = []
            }
        } catch {
            parsedEntries = []
        }
        
        if parsedEntries.isEmpty {
            showingParseError = true
        } else {
            parseResultMessage = "解析成功，共识别到 \(parsedEntries.count) 篇日记，请在下方预览处查看解析结果"
            showingParseResult = true
        }
    }
    
    private func parseCSV(_ content: String) -> [ParsedJournalEntry] {
        var entries: [ParsedJournalEntry] = []
        
        let cleanedContent = content.replacingOccurrences(of: "\u{FEFF}", with: "")
        let lines = cleanedContent.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: CharacterSet.whitespaces).isEmpty }
        
        guard lines.count > 1 else { return entries }
        
        let headerLine = lines[0].lowercased()
        guard headerLine.contains("date") else { return entries }
        
        let headers = parseCSVLine(headerLine)
        
        let dateIndex = headers.firstIndex(of: "date") ?? 0
        let contentIndex = headers.firstIndex(of: "content")
        let moodIndex = headers.firstIndex(of: "moodscore")
        let energyIndex = headers.firstIndex(of: "energyvalue")
        let sleepHIndex = headers.firstIndex(of: "sleephours")
        let sleepMIndex = headers.firstIndex(of: "sleepminutes")
        let tagsIndex = headers.firstIndex(of: "tags")
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        
        for i in 1..<lines.count {
            let line = lines[i].trimmingCharacters(in: CharacterSet.whitespaces)
            if line.isEmpty { continue }
            
            let values = parseCSVLine(line)
            guard !values.isEmpty else { continue }
            
            guard dateIndex < values.count,
                  let date = dateFormatter.date(from: values[dateIndex].trimmingCharacters(in: CharacterSet.whitespaces)) else { continue }
            
            let entryContent: String
            if let ci = contentIndex, ci < values.count {
                entryContent = values[ci]
            } else {
                entryContent = ""
            }
            
            let mood: Int
            if let mi = moodIndex, mi < values.count {
                mood = Int(values[mi].trimmingCharacters(in: CharacterSet.whitespaces)) ?? 5
            } else {
                mood = 5
            }
            
            let energy: Int
            if let ei = energyIndex, ei < values.count {
                energy = Int(values[ei].trimmingCharacters(in: CharacterSet.whitespaces)) ?? 5
            } else {
                energy = 5
            }
            
            let sleepH: Int
            if let shi = sleepHIndex, shi < values.count {
                sleepH = Int(values[shi].trimmingCharacters(in: CharacterSet.whitespaces)) ?? 7
            } else {
                sleepH = 7
            }
            
            let sleepM: Int
            if let smi = sleepMIndex, smi < values.count {
                sleepM = Int(values[smi].trimmingCharacters(in: CharacterSet.whitespaces)) ?? 0
            } else {
                sleepM = 0
            }
            
            let tags: [String]
            if let ti = tagsIndex, ti < values.count {
                let tagStr = values[ti].trimmingCharacters(in: CharacterSet.whitespaces)
                tags = tagStr.isEmpty ? [] : tagStr.components(separatedBy: ",").map { $0.trimmingCharacters(in: CharacterSet.whitespaces) }
            } else {
                tags = []
            }
            
            entries.append(ParsedJournalEntry(
                date: date,
                content: entryContent,
                moodScore: mood,
                energyValue: energy,
                sleepHours: sleepH,
                sleepMinutes: sleepM,
                tags: tags
            ))
        }
        
        return entries
    }
    
    private func parseCSVLine(_ line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inQuotes = false
        
        for char in line {
            if char == "\"" {
                inQuotes.toggle()
            } else if char == "," && !inQuotes {
                result.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            } else {
                current.append(char)
            }
        }
        result.append(current.trimmingCharacters(in: .whitespaces))
        
        return result
    }
    
    private func parseMarkdown(_ content: String) -> [ParsedJournalEntry] {
        var entries: [ParsedJournalEntry] = []
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        
        let sections = content.components(separatedBy: "## ")
        for section in sections {
            let lines = section.components(separatedBy: .newlines)
            guard let firstLine = lines.first, !firstLine.isEmpty else { continue }
            
            guard let date = dateFormatter.date(from: firstLine.trimmingCharacters(in: .whitespaces)) else { continue }
            
            var content = ""
            var mood = 5
            var energy = 5
            var sleepH = 7
            var sleepM = 0
            var tags: [String] = []
            
            for line in lines.dropFirst() {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                
                if trimmed.hasPrefix("**心情分数**") || trimmed.hasPrefix("- **心情分数**") {
                    let value = extractValue(from: trimmed)
                    mood = Int(value) ?? 5
                } else if trimmed.hasPrefix("**能量值**") || trimmed.hasPrefix("- **能量值**") {
                    let value = extractValue(from: trimmed)
                    energy = Int(value) ?? 5
                } else if trimmed.hasPrefix("**睡眠时长**") || trimmed.hasPrefix("- **睡眠时长**") {
                    let value = extractValue(from: trimmed)
                    let sleepParts = parseSleepDuration(value)
                    sleepH = sleepParts.hours
                    sleepM = sleepParts.minutes
                } else if trimmed.hasPrefix("**内容**") || trimmed.hasPrefix("- **内容**") {
                    content = extractValue(from: trimmed)
                } else if trimmed.hasPrefix("**标签**") || trimmed.hasPrefix("- **标签**") {
                    let value = extractValue(from: trimmed)
                    tags = value.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                }
            }
            
            entries.append(ParsedJournalEntry(
                date: date,
                content: content,
                moodScore: mood,
                energyValue: energy,
                sleepHours: sleepH,
                sleepMinutes: sleepM,
                tags: tags
            ))
        }
        
        return entries
    }
    
    private func extractValue(from line: String) -> String {
        if let colonIndex = line.lastIndex(of: ":") {
            return String(line[line.index(after: colonIndex)...]).trimmingCharacters(in: .whitespaces)
        }
        return line.replacingOccurrences(of: "- **", with: "").replacingOccurrences(of: "**", with: "").trimmingCharacters(in: .whitespaces)
    }
    
    private func parseSleepDuration(_ value: String) -> (hours: Int, minutes: Int) {
        var hours = 7
        var minutes = 0
        
        let hourPattern = /(\d+)小时/
        let minutePattern = /(\d+)分钟/
        
        if let hourMatch = value.firstMatch(of: hourPattern) {
            hours = Int(hourMatch.1) ?? 7
        }
        if let minuteMatch = value.firstMatch(of: minutePattern) {
            minutes = Int(minuteMatch.1) ?? 0
        }
        
        return (hours, minutes)
    }
    
    private func importJournal() {
        isImporting = true
        var successCount = 0
        var skippedCount = 0
        
        let existingDates = Set(existingEntries.map { calendarStartOfDay($0.date) })
        
        for entry in parsedEntries {
            let entryDate = calendarStartOfDay(entry.date)
            
            if existingDates.contains(entryDate) {
                skippedCount += 1
                continue
            }
            
            let newEntry = JournalEntry(
                date: entry.date,
                moodScore: entry.moodScore,
                energyValue: entry.energyValue,
                sleepHours: entry.sleepHours,
                sleepMinutes: entry.sleepMinutes,
                content: entry.content,
                tags: entry.tags
            )
            modelContext.insert(newEntry)
            successCount += 1
        }
        
        try? modelContext.save()
        
        importSuccessCount = successCount
        importSkippedCount = skippedCount
        
        if successCount > 0 {
            importResultMessage = "成功导入 \(successCount) 篇日记"
            if skippedCount > 0 {
                importResultMessage += "\n跳过 \(skippedCount) 篇（日期已存在）"
            }
        } else if skippedCount > 0 {
            importResultMessage = "已跳过 \(skippedCount) 篇日记（日期均已存在）"
        } else {
            importResultMessage = "没有可导入的日记"
        }
        
        isImporting = false
        showingResult = true
    }
    
    private func calendarStartOfDay(_ date: Date) -> Date {
        Calendar.current.startOfDay(for: date)
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
    
    private func copyPromptToClipboard() {
        let prompt = """
        你是一个日记格式转换助手。请帮我将以下日记内容转换为标准的导入格式。

        支持的输出格式：
        CSV 格式：
        date,content,moodScore,energyValue,sleepHours,sleepMinutes,tags
        2024-03-18,"今天状态不错",8,7,7,30,"运动,早起"
        """
        UIPasteboard.general.string = prompt
    }
    
    private func parsePastedContent() {
        guard !pastedContent.isEmpty else { return }
        
        let trimmedContent = pastedContent.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if trimmedContent.contains("## ") && trimmedContent.contains("**心情分数**") {
            parsedEntries = parseMarkdown(trimmedContent)
        } else if trimmedContent.contains(",") && trimmedContent.lowercased().contains("date") {
            parsedEntries = parseCSV(trimmedContent)
        } else {
            parsedEntries = []
        }
        
        if parsedEntries.isEmpty {
            showingParseError = true
        } else {
            parseResultMessage = "解析成功，共识别到 \(parsedEntries.count) 篇日记，请在下方预览处查看解析结果"
            showingParseResult = true
            pastedContent = ""
        }
    }
}

struct ParsedJournalEntry {
    var date: Date
    var content: String
    var moodScore: Int
    var energyValue: Int
    var sleepHours: Int
    var sleepMinutes: Int
    var tags: [String]
}

struct DocumentPickerView: UIViewControllerRepresentable {
    @Binding var selectedURL: URL?
    
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.text, UTType.plainText, UTType.commaSeparatedText])
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: DocumentPickerView
        
        init(_ parent: DocumentPickerView) {
            self.parent = parent
        }
        
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            parent.selectedURL = urls.first
        }
    }
}

#Preview {
    JournalImportView()
        .modelContainer(for: JournalEntry.self, inMemory: true)
}
