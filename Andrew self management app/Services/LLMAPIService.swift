import Foundation

struct ChatMessage: Codable {
    let role: String
    let content: String
}

struct ChatRequest: Codable {
    let model: String
    let messages: [ChatMessage]
}

struct AnthropicRequest: Codable {
    let model: String
    let max_tokens: Int
    let system: String
    let messages: [AnthropicMessage]
}

struct AnthropicMessage: Codable {
    let role: String
    let content: String
}

struct ChatResponse: Codable {
    let choices: [Choice]?
    let error: ResponseError?
    
    struct Choice: Codable {
        let message: Message
        
        struct Message: Codable {
            let content: String?
        }
    }
    
    struct ResponseError: Codable {
        let message: String?
        let code: String?
    }
}

struct AnthropicResponse: Codable {
    let content: [AnthropicContent]?
    let error: AnthropicError?
    
    struct AnthropicContent: Codable {
        let type: String
        let text: String?
        let thinking: String?
    }
    
    struct AnthropicError: Codable {
        let type: String?
        let message: String?
    }
}

struct ModelsResponse: Codable {
    let data: [ModelInfo]?
    
    struct ModelInfo: Codable {
        let id: String
    }
}

@Observable
final class LLMAPIService {
    var isLoading = false
    var errorMessage: String?
    
    private var configuration: LLMConfiguration
    
    init(configuration: LLMConfiguration = LLMConfiguration()) {
        self.configuration = configuration
    }
    
    func updateConfiguration(_ config: LLMConfiguration) {
        self.configuration = config
    }
    
    func fetchAvailableModels(provider: LLMProvider, apiKey: String) async -> [String]? {
        guard let endpoint = provider.modelsEndpoint else {
            return nil
        }
        
        guard let url = URL(string: endpoint) else {
            return nil
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "GET"
        urlRequest.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        
        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                return nil
            }
            
            let modelsResponse = try JSONDecoder().decode(ModelsResponse.self, from: data)
            return modelsResponse.data?.map { $0.id }
        } catch {
            return nil
        }
    }
    
    func analyzeJournal(
        journalEntries: [(date: Date, content: String, moodScore: Int, energyLevel: String, sleepDuration: String)],
        timeRange: String
    ) async -> AIAnalysisResult? {
        
        isLoading = true
        errorMessage = nil
        
        defer { isLoading = false }
        
        guard !configuration.apiKey.isEmpty else {
            errorMessage = "请先在设置中配置 API Key"
            return nil
        }
        
        let prompt = buildPrompt(journalEntries: journalEntries, timeRange: timeRange)
        
        guard let url = URL(string: configuration.endpoint) else {
            errorMessage = "无效的 API 地址"
            return nil
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let isAnthropic = configuration.selectedProvider == .minimaxi
        
        if isAnthropic {
            urlRequest.setValue(configuration.apiKey, forHTTPHeaderField: "x-api-key")
            urlRequest.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        } else {
            urlRequest.setValue("\(configuration.selectedProvider.authHeaderKey) \(configuration.apiKey)", forHTTPHeaderField: "Authorization")
        }
        
        do {
            if isAnthropic {
                let anthropicRequest = AnthropicRequest(
                    model: configuration.model,
                    max_tokens: 4096,
                    system: systemPrompt,
                    messages: [AnthropicMessage(role: "user", content: prompt)]
                )
                urlRequest.httpBody = try JSONEncoder().encode(anthropicRequest)
            } else {
                let chatRequest = ChatRequest(
                    model: configuration.model,
                    messages: [
                        ChatMessage(role: "system", content: systemPrompt),
                        ChatMessage(role: "user", content: prompt)
                    ]
                )
                urlRequest.httpBody = try JSONEncoder().encode(chatRequest)
            }
        } catch {
            errorMessage = "请求编码失败"
            return nil
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                errorMessage = "无效的响应"
                return nil
            }
            
            if httpResponse.statusCode != 200 {
                if isAnthropic {
                    if let errorResponse = try? JSONDecoder().decode(AnthropicResponse.self, from: data),
                       let error = errorResponse.error,
                       let message = error.message {
                        errorMessage = "API 错误: \(message)"
                    } else {
                        errorMessage = "请求失败 (状态码: \(httpResponse.statusCode))"
                    }
                } else {
                    if let errorResponse = try? JSONDecoder().decode(ChatResponse.self, from: data),
                       let error = errorResponse.error,
                       let message = error.message {
                        errorMessage = "API 错误: \(message)"
                    } else {
                        errorMessage = "请求失败 (状态码: \(httpResponse.statusCode))"
                    }
                }
                return nil
            }
            
            var content: String?
            
            if isAnthropic {
                let anthropicResponse = try JSONDecoder().decode(AnthropicResponse.self, from: data)
                if let textContent = anthropicResponse.content?.first(where: { $0.type == "text" }) {
                    content = textContent.text
                }
            } else {
                let chatResponse = try JSONDecoder().decode(ChatResponse.self, from: data)
                content = chatResponse.choices?.first?.message.content
            }
            
            guard let responseContent = content else {
                errorMessage = "无法解析 AI 响应"
                return nil
            }
            
            return parseAIResponse(responseContent, timeRange: timeRange)
            
        } catch {
            errorMessage = "网络请求失败: \(error.localizedDescription)"
            return nil
        }
    }
    
    private var systemPrompt: String {
        """
        你是一位温暖的老友，同时也是一位资深的心理咨询师和生涯规划师。
        你的语言风格：
        - 温暖，真诚，像老朋友聊天一样
        - 专业但不刻板，用通俗易懂的方式表达
        - 善于发现用户日记中的积极面和成长点
        - 给出建议时温柔但有建设性
        
        请根据用户提供的日记数据，用这种语气给出总结和建议。
        """
    }
    
    private func buildPrompt(journalEntries: [(date: Date, content: String, moodScore: Int, energyLevel: String, sleepDuration: String)], timeRange: String) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy年MM月dd日"
        
        var journalSummary = ""
        for entry in journalEntries {
            journalSummary += """
            
            【\(dateFormatter.string(from: entry.date))】
            - 心情分数: \(entry.moodScore)/10
            - 能量水平: \(entry.energyLevel)
            - 睡眠时长: \(entry.sleepDuration)
            - 日记内容: \(entry.content.isEmpty ? "(无内容)" : entry.content)
            
            """
        }
        
        return """
        请分析以下\(timeRange)的日记数据，并给出总结和建议：
        
        \(journalSummary)
        
        请按以下格式回复：
        
        【总结】
        (用温暖的老友语气，总结这\(timeRange)的主要生活状态、情绪变化、值得肯定的地方)
        
        【建议】
        (给出2-4条具体的、可执行的小建议，用"•"开头)
        
        注意：
        - 如果日记数量少于3篇，请说明"目前数据较少，建议继续记录一段时间后再做分析"
        - 建议要结合日记中的具体内容，不要泛泛而谈
        - 保持温暖，真诚的语气
        """
    }
    
    private func parseAIResponse(_ content: String, timeRange: String) -> AIAnalysisResult {
        var summary = ""
        var suggestions: [String] = []
        
        let parts = content.components(separatedBy: "【建议】")
        
        if let summaryPart = parts.first {
            summary = summaryPart.replacingOccurrences(of: "【总结】", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        
        if parts.count > 1 {
            let suggestionsText = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
            suggestions = suggestionsText
                .components(separatedBy: "\n")
                .filter { $0.hasPrefix("•") || $0.hasPrefix("-") }
                .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "•- ")) }
                .filter { !$0.isEmpty }
        }
        
        return AIAnalysisResult(
            summary: summary,
            suggestions: suggestions,
            timeRange: timeRange,
            analyzedAt: Date()
        )
    }
}
