import Foundation

enum LLMProvider: String, CaseIterable, Identifiable {
    case openai = "OpenAI"
    case minimaxi = "MiniMax"
    case doubao = "豆包 (Doubao)"
    case zhipu = "智谱 AI (GLM)"
    case custom = "自定义"
    
    var id: String { rawValue }
    
    var defaultEndpoint: String {
        switch self {
        case .openai:
            return "https://api.openai.com/v1/chat/completions"
        case .minimaxi:
            return "https://api.minimaxi.com/anthropic/v1/messages"
        case .doubao:
            return "https://ark.cn-beijing.volces.com/api/v3/chat/completions"
        case .zhipu:
            return "https://open.bigmodel.cn/api/paas/v4/chat/completions"
        case .custom:
            return ""
        }
    }
    
    var defaultModel: String {
        switch self {
        case .openai:
            return "gpt-4o-mini"
        case .minimaxi:
            return "MiniMax-M2.7-highspeed"
        case .doubao:
            return "doubao-pro-32k"
        case .zhipu:
            return "glm-4-flash"
        case .custom:
            return ""
        }
    }
    
    var websiteName: String {
        switch self {
        case .openai:
            return "platform.openai.com"
        case .minimaxi:
            return "www.minimaxi.com"
        case .doubao:
            return "console.volcengine.com"
        case .zhipu:
            return "open.bigmodel.cn"
        case .custom:
            return ""
        }
    }
    
    var modelsEndpoint: String? {
        switch self {
        case .openai:
            return "https://api.openai.com/v1/models"
        case .minimaxi:
            return nil
        case .doubao:
            return "https://ark.cn-beijing.volcengineapi.com/v1/models"
        case .zhipu:
            return "https://open.bigmodel.cn/api/paas/v1/models"
        case .custom:
            return nil
        }
    }
    
    var authHeaderKey: String {
        switch self {
        case .openai, .doubao, .zhipu, .custom:
            return "Bearer"
        case .minimaxi:
            return "Bearer"
        }
    }
}

struct LLMConfiguration: Codable, Equatable {
    var provider: String
    var apiKey: String
    var endpoint: String
    var model: String
    
    init(provider: LLMProvider = .minimaxi, apiKey: String = "", endpoint: String = "", model: String = "") {
        self.provider = provider.rawValue
        self.apiKey = apiKey
        self.endpoint = endpoint.isEmpty ? provider.defaultEndpoint : endpoint
        self.model = model.isEmpty ? provider.defaultModel : model
    }
    
    var selectedProvider: LLMProvider {
        LLMProvider(rawValue: provider) ?? .custom
    }
}
