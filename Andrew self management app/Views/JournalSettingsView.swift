import SwiftUI
import SwiftData

struct JournalSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var llmConfig: LLMConfiguration
    var onSave: (LLMConfiguration) -> Void
    
    @State private var showingExport = false
    @State private var showingImport = false
    
    var body: some View {
        NavigationStack {
            List {
                aiSettingsSection
                dataManagementSection
            }
            .navigationTitle("日记设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingExport) {
                JournalExportView()
            }
            .sheet(isPresented: $showingImport) {
                JournalImportView()
            }
        }
    }
    
    private var aiSettingsSection: some View {
        Section {
            LLMSettingsContentView(config: $llmConfig, onSave: onSave)
        } header: {
            Text("AI 设置")
        }
    }
    
    private var dataManagementSection: some View {
        Section {
            Button {
                showingImport = true
            } label: {
                HStack {
                    Image(systemName: "square.and.arrow.down")
                        .foregroundStyle(.blue)
                    Text("批量导入日记")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(.primary)
            
            Button {
                showingExport = true
            } label: {
                HStack {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundStyle(.green)
                    Text("批量导出日记")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(.primary)
        } header: {
            Text("数据管理")
        }
    }
}

struct LLMSettingsContentView: View {
    @Binding var config: LLMConfiguration
    var onSave: (LLMConfiguration) -> Void
    
    @State private var selectedProvider: LLMProvider = .minimaxi
    @State private var apiKey = ""
    @State private var customEndpoint = ""
    @State private var customModel = ""
    
    var body: some View {
        Group {
            Picker("提供商", selection: $selectedProvider) {
                ForEach(LLMProvider.allCases) { provider in
                    Text(provider.rawValue).tag(provider)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: selectedProvider) { _, newValue in
                if newValue != .custom {
                    customModel = newValue.defaultModel
                }
            }
            
            SecureField("API Key", text: $apiKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            
            if selectedProvider == .custom {
                TextField("API 端点 (URL)", text: $customEndpoint)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                
                TextField("模型名称", text: $customModel)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } else {
                LabeledContent("API 端点") {
                    Text(selectedProvider.defaultEndpoint)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                TextField("模型名称", text: $customModel)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            
            Link(destination: URL(string: "https://\(selectedProvider.websiteName)")!) {
                HStack {
                    Text("前往 \(selectedProvider.rawValue) 获取 API Key")
                    Spacer()
                    Image(systemName: "arrow.up.right.square")
                }
            }
            
            Button("保存配置") {
                saveConfiguration()
            }
            .disabled(apiKey.isEmpty || customModel.isEmpty)
        }
        .onAppear {
            selectedProvider = config.selectedProvider
            apiKey = config.apiKey
            customModel = config.model
            if config.selectedProvider == .custom {
                customEndpoint = config.endpoint
            }
        }
    }
    
    private func saveConfiguration() {
        config = LLMConfiguration(
            provider: selectedProvider,
            apiKey: apiKey,
            endpoint: selectedProvider == .custom ? customEndpoint : selectedProvider.defaultEndpoint,
            model: customModel
        )
        onSave(config)
    }
}

#Preview {
    JournalSettingsView(llmConfig: .constant(LLMConfiguration())) { _ in }
        .modelContainer(for: JournalEntry.self, inMemory: true)
}
