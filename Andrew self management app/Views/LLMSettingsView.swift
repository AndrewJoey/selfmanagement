import SwiftUI

struct LLMSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var config: LLMConfiguration
    var onSave: (LLMConfiguration) -> Void
    
    @State private var selectedProvider: LLMProvider = .minimaxi
    @State private var apiKey = ""
    @State private var customEndpoint = ""
    @State private var customModel = ""
    
    var body: some View {
        NavigationStack {
            Form {
                Section("选择 AI 提供商") {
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
                }
                
                Section("API 配置") {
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
                }
                
                if let linkURL = URL(string: "https://\(selectedProvider.websiteName)") {
                    Section {
                        Link(destination: linkURL) {
                            HStack {
                                Text("前往 \(selectedProvider.rawValue) 获取 API Key")
                                Spacer()
                                Image(systemName: "arrow.up.right.square")
                            }
                        }
                    }
                }
                
                Section {
                    Button("保存配置") {
                        saveConfiguration()
                    }
                    .disabled(apiKey.isEmpty || customModel.isEmpty)
                }
            }
            .navigationTitle("AI 设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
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
    }
    
    private func saveConfiguration() {
        config = LLMConfiguration(
            provider: selectedProvider,
            apiKey: apiKey,
            endpoint: selectedProvider == .custom ? customEndpoint : selectedProvider.defaultEndpoint,
            model: customModel
        )
        onSave(config)
        dismiss()
    }
}
