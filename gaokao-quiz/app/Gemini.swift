import Foundation
import Security
import SwiftUI

// Gemini API（Google 官方文档 ai.google.dev，2026-12-18 核实）：
// POST https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent
// 请求头 x-goog-api-key: <Key>，Content-Type: application/json
// 请求体 {"contents":[{"parts":[{"text":"..."}]}]}
// 响应 candidates[0].content.parts[].text
// 默认模型 gemini-3.8-flash（官方模型页列为 Stable），设置里可改。
// Key 只存 Keychain，绝不写死在代码里。


// 人工智能服务商（2026-12-18 官方文档核实）：
// Gemini: generativelanguage.googleapis.com v1beta generateContent, x-goog-api-key, gemini-3.8-flash, 支持图片
// DeepSeek: api.deepseek.com/chat/completions, Bearer, deepseek-flash(支持图片; deepseek-v4-pro不支持), OpenAI兼容
// Kimi: api.moonshot.cn/v1/chat/completions, Bearer, kimi-k3.1-pro, 支持图片(base64 data URL)
// 豆包: ark.cn-beijing.volces.com/api/v3/chat/completions, Bearer, doubao-seed-2-1-pro-260915或ep-接入点, 支持图片
// 元宝(腾讯混元TokenHub): api.hunyuan.cloud.tencent.com/v1/chat/completions, Bearer TokenHub API Key(非CAM SecretId/SecretKey), hy4-flash, 支持图片
// 千问(阿里云百炼): dashscope.aliyuncs.com/compatible-mode/v1/chat/completions, Bearer, qwen3.7-plus, 支持图片
// ChatGPT(OpenAI): api.openai.com/v1/chat/completions, Bearer, gpt-6.3-astra, 支持图片
// Claude(Anthropic): api.anthropic.com/v1/messages, x-api-key+anthropic-version, claude-opus-5-5, 支持图片(base64 source)
enum AIProvider: String, CaseIterable, Identifiable {
    case gemini, deepseek, kimi, doubao, yuanbao, qwen, chatgpt, claude
    var id: String { rawValue }
    var displayName: String {
        switch self {
        case .gemini: return "Gemini"
        case .deepseek: return "DeepSeek"
        case .kimi: return "Kimi"
        case .doubao: return "豆包"
        case .yuanbao: return "元宝"
        case .qwen: return "千问"
        case .chatgpt: return "ChatGPT"
        case .claude: return "Claude"
        }
    }
    var company: String {
        switch self {
        case .gemini: return "Google"
        case .deepseek: return "DeepSeek"
        case .kimi: return "Moonshot（月之暗面）"
        case .doubao: return "字节跳动火山方舟"
        case .yuanbao: return "腾讯混元"
        case .qwen: return "阿里云百炼"
        case .chatgpt: return "OpenAI"
        case .claude: return "Anthropic"
        }
    }
    var defaultModel: String {
        switch self {
        case .gemini: return "gemini-3.8-flash"
        case .deepseek: return "deepseek-flash"
        case .kimi: return "kimi-k3.1-pro"
        case .doubao: return "doubao-seed-2-1-pro-260915"
        case .yuanbao: return "hy4-flash"
        case .qwen: return "qwen3.7-plus"
        case .chatgpt: return "gpt-6.3-astra"
        case .claude: return "claude-opus-5-5"
        }
    }
    var modelDefaultsKey: String { rawValue + "Model" }
    var model: String {
        // Gemini 旧版键名 geminiModel 与此一致，老用户模型设置不丢
        let m = (UserDefaults.standard.string(forKey: modelDefaultsKey) ?? "")
            .trimmingCharacters(in: .whitespaces)
        return m.isEmpty ? defaultModel : m
    }
    var setupHint: String {
        switch self {
        case .gemini: return "Key 在 Google 人工智能工作室申请后填入。默认模型支持图片，手写识别可用。"
        case .deepseek: return "Key 在 DeepSeek 开放平台申请。默认模型 deepseek-flash 支持图片；若改成 deepseek-v4-pro，该模型不支持图片，手写识别将不可用。"
        case .kimi: return "Key 在 Kimi 开放平台（Moonshot）申请。默认模型支持图片，手写识别可用。"
        case .doubao: return "Key 在火山方舟控制台的 API Key 管理里创建。模型名可填模型 ID，也可填你在方舟「在线推理」里创建的推理接入点 ID（ep- 开头，在接入点详情页复制）。默认模型支持图片。"
        case .yuanbao: return "元宝对应腾讯混元：Key 要在腾讯云 TokenHub 控制台开通后创建 API Key（sk- 开头），不要填腾讯云 CAM 的 SecretId/SecretKey，那套鉴权不通用。默认模型支持图片。"
        case .qwen: return "Key 在阿里云百炼控制台的密钥管理里创建（需先开通百炼）。默认模型支持图片，手写识别可用。"
        case .chatgpt: return "Key 在 OpenAI 平台申请。默认模型支持图片，手写识别可用；注意网络可达性。"
        case .claude: return "Key 在 Anthropic Console 申请。默认模型支持图片，手写识别可用；注意网络可达性。"
        }
    }

    // 获取 Key 官方入口（2026-12-18 核实官方控制台地址；外链仅限这八个）
    var keyURL: String {
        switch self {
        case .gemini: return "https://aistudio.google.com/apikey"
        case .deepseek: return "https://platform.deepseek.com/api_keys"
        case .kimi: return "https://platform.moonshot.cn/console/api-keys"
        case .doubao: return "https://console.volcengine.com/ark/region:ark+cn-beijing/apiKey"
        case .yuanbao: return "https://cloud.tencent.com/product/tokenhub"
        case .qwen: return "https://bailian.console.aliyun.com/"
        case .chatgpt: return "https://platform.openai.com/api-keys"
        case .claude: return "https://console.anthropic.com/settings/keys"
        }
    }
    var keySteps: String {
        switch self {
        case .gemini: return "获取步骤：用 Google 账号登录人工智能工作室，点「创建 API Key」，复制后回来粘贴。有免费额度档；国内网络可能打不开，需自备网络条件。未成年账号可能受限，可请家长账号申请。"
        case .deepseek: return "获取步骤：注册并实名认证后，在开放平台「API Keys」页创建，复制后回来粘贴。按量付费，需先充值小额；新用户可能有赠送额度，以平台为准。"
        case .kimi: return "获取步骤：注册并实名认证后，在开放平台控制台「API Key 管理」创建，复制后回来粘贴。按量付费，需充值；有免费试用额度档位以平台为准。"
        case .doubao: return "获取步骤：注册火山引擎并实名认证，开通方舟大模型服务，在「API Key 管理」创建 Key；模型可直接用默认模型 ID，也可在「在线推理」建接入点后复制 ep- 开头的接入点 ID 填到模型名栏。按量付费，开通时留意免费体验额度与计费确认。"
        case .yuanbao: return "获取步骤：注册腾讯云并实名认证，进入 TokenHub 开通服务，在「API Key 管理」创建 sk- 开头的 Key（创建后立即复制），回来粘贴。不要填 CAM 的 SecretId/SecretKey。新用户有免费试用包可领，超额按量付费，可在创建 Key 时设额度上限。"
        case .qwen: return "获取步骤：注册阿里云并实名认证，开通百炼（地域选华北2北京），先到「免费额度」页开启「免费额度用完即停」（批量开启所有模型），再到密钥管理创建 sk- 开头的通用 Key，复制后回来粘贴。新用户有免费额度，90天有效；不开用完即停，额度耗尽会转按量扣费。"
        case .chatgpt: return "获取步骤：注册 OpenAI 平台账号，在 API Keys 页创建，复制后回来粘贴。需绑定付费方式并预充值；国内网络可能打不开，需自备网络条件。"
        case .claude: return "获取步骤：注册 Anthropic Console，在 API Keys 页创建，复制后回来粘贴。需绑定付费方式并购买额度；国内网络可能打不开，需自备网络条件。"
        }
    }
    static var current: AIProvider {
        AIProvider(rawValue: UserDefaults.standard.string(forKey: "aiProvider") ?? "") ?? .gemini
    }
}

/// DeepSeek 思考模式（官方文档 2026-12-18 用户提供）：默认开、强度默认 high。
/// 请求体 thinking:{type:enabled/disabled} + reasoning_effort(low/high/max)；
/// 思考模式下不传 temperature/presence_penalty/frequency_penalty（本 App 本就不传）。
enum DeepSeekThinking {
    static var enabled: Bool {
        get { UserDefaults.standard.object(forKey: "deepseekThinkingEnabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "deepseekThinkingEnabled") }
    }
    static var effort: String {
        get { UserDefaults.standard.string(forKey: "deepseekReasoningEffort") ?? "high" }
        set { UserDefaults.standard.set(newValue, forKey: "deepseekReasoningEffort") }
    }
}

/// 人工智能返回：最终答案 content 与思维链 reasoning 分开，结构化解析只吃 content。
struct AIResult {
    var content: String
    var reasoning: String = ""
}

/// 思维链折叠区（默认收起），无思维链时不显示。
struct ReasoningDisclosureView: View {
    let reasoning: String
    @State private var expanded = false
    var body: some View {
        if !reasoning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            DisclosureGroup(isExpanded: $expanded) {
                RichText(text: reasoning, size: 14)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                Label("思考过程", systemImage: "brain").font(.subheadline)
            }
        }
    }
}

enum KeychainStore {
    // Gemini 沿用旧 service，老用户已存 Key 不丢；其余服务商各自独立，切换不丢
    private static func service(for provider: AIProvider) -> String {
        "com.andytransport.gaokaoquiz." + provider.rawValue
    }
    private static let account = "api-key"

    static func save(_ value: String, provider: AIProvider = .current) -> Bool {
        delete(provider: provider)
        guard !value.isEmpty, let data = value.data(using: .utf8) else { return false }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service(for: provider),
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }
    static func load(provider: AIProvider = .current) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service(for: provider),
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let s = String(data: data, encoding: .utf8), !s.isEmpty else { return nil }
        return s
    }
    static func delete(provider: AIProvider = .current) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service(for: provider),
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

enum GeminiError: LocalizedError {
    case noKey
    case http(Int, String)
    case network(String)
    case emptyResponse
    var errorDescription: String? {
        switch self {
        case .noKey: return "还没填 \(AIProvider.current.displayName) 的 API Key。请到「我的 → 设置」里填入你自己的 Key 后再用人工智能功能；刷题等离线功能不受影响。"
        case .http(let code, let rawMsg):
            // 脱敏: 服务端 message 里若回显 Key 片段一律打码, 只保留可读原因。
            var msg = rawMsg
            if let key = KeychainStore.load(), key.count >= 8 {
                msg = msg.replacingOccurrences(of: key, with: "***")
            }
            msg = msg.replacingOccurrences(of: #"sk-[A-Za-z0-9_\-]{8,}"#, with: "sk-***", options: .regularExpression)
            msg = msg.replacingOccurrences(of: #"AIza[A-Za-z0-9_\-]{8,}"#, with: "AIza***", options: .regularExpression)
            let lower = msg.lowercased()
            let regionHints = ["location", "region", "country", "not supported in your", "unsupported region",
                               "not available in your", "geo", "地区", "区域", "不支持当前"]
            if regionHints.contains(where: { lower.contains($0) }) {
                return "当前地区不支持该服务商（\(code)）：\(msg)。请换千问/DeepSeek 等国内服务商，或检查网络出口地区后重试。"
            }
            if code == 400 { return "请求被拒绝（400）：\(msg)。可能是模型名不对，请在设置里检查模型名。" }
            if code == 401 || code == 403 { return "API Key 无效或无权限（\(code)）：\(msg)。请在设置里检查 Key 是否填对、模型是否有权限。" }
            if code == 402 { return "账户余额不足（402）：\(msg)。请到 \(AIProvider.current.displayName) 平台充值后再试。" }
            if code == 429 { return "请求太频繁或额度用尽（429）：\(msg)。请稍后再试。" }
            return "\(AIProvider.current.displayName) 服务返回错误（\(code)）：\(msg)"
        case .network(let m): return "网络请求失败：\(m)。请检查网络后重试，离线刷题不受影响。"
        case .emptyResponse: return "人工智能没有返回内容，请重试。"
        }
    }
}

struct GeminiClient {
    static var provider: AIProvider { .current }
    static var defaultModel: String { provider.defaultModel }
    static var model: String { provider.model }
    static var hasKey: Bool { KeychainStore.load() != nil }

    /// 只取最终答案（生成模拟题等结构化解析走这里，思维链不混入）。
    static func generate(prompt: String, imageJPEGData: Data? = nil) async throws -> String {
        try await generateResult(prompt: prompt, imageJPEGData: imageJPEGData).content
    }

    static func generateResult(prompt: String, imageJPEGData: Data? = nil) async throws -> AIResult {
        guard let key = KeychainStore.load() else { throw GeminiError.noKey }
        switch provider {
        case .gemini:
            return AIResult(content: try await generateGemini(prompt: prompt, imageJPEGData: imageJPEGData, key: key))
        case .claude:
            return AIResult(content: try await generateClaude(prompt: prompt, imageJPEGData: imageJPEGData, key: key))
        default:
            return try await generateOpenAICompatible(prompt: prompt, imageJPEGData: imageJPEGData, key: key)
        }
    }

    private static func postJSON(url: URL, headers: [String: String], body: [String: Any]) async throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        req.timeoutInterval = 90
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw GeminiError.network(error.localizedDescription)
        }
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            var msg = ""
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                if let err = obj["error"] as? [String: Any] {
                    msg = (err["message"] as? String) ?? (err["code"] as? String) ?? ""
                } else if let m = obj["message"] as? String { msg = m }
            }
            throw GeminiError.http(http.statusCode, msg.isEmpty ? "无详细信息" : msg)
        }
        return data
    }

    private static func generateGemini(prompt: String, imageJPEGData: Data?, key: String) async throws -> String {
        let modelName = model.hasPrefix("models/") ? String(model.dropFirst(7)) : model
        guard let encoded = modelName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(encoded):generateContent")
        else { throw GeminiError.network("模型名不合法") }
        var parts: [[String: Any]] = [["text": prompt]]
        if let imageJPEGData {
            parts.append(["inline_data": ["mime_type": "image/jpeg",
                                           "data": imageJPEGData.base64EncodedString()]])
        }
        let data = try await postJSON(url: url, headers: ["x-goog-api-key": key],
                                      body: ["contents": [["parts": parts]]])
        struct Resp: Decodable {
            struct Candidate: Decodable {
                struct Content: Decodable {
                    struct Part: Decodable { var text: String? }
                    var parts: [Part]?
                }
                var content: Content?
            }
            var candidates: [Candidate]?
        }
        guard let resp = try? JSONDecoder().decode(Resp.self, from: data),
              let text = resp.candidates?.first?.content?.parts?
                .compactMap({ $0.text }).joined(), !text.isEmpty else {
            throw GeminiError.emptyResponse
        }
        return text
    }

    /// DeepSeek / Kimi / 豆包 / 元宝(混元) / 千问(百炼) / ChatGPT 均为 OpenAI 兼容 Chat Completions。
    private static func generateOpenAICompatible(prompt: String, imageJPEGData: Data?, key: String) async throws -> AIResult {
        let endpoint: String
        switch provider {
        case .deepseek: endpoint = "https://api.deepseek.com/chat/completions"
        case .kimi: endpoint = "https://api.moonshot.cn/v1/chat/completions"
        case .doubao: endpoint = "https://ark.cn-beijing.volces.com/api/v3/chat/completions"
        case .yuanbao: endpoint = "https://api.hunyuan.cloud.tencent.com/v1/chat/completions"
        case .qwen: endpoint = "https://dashscope.aliyuncs.com/compatible-mode/v1/chat/completions"
        case .chatgpt: endpoint = "https://api.openai.com/v1/chat/completions"
        default: endpoint = ""
        }
        guard let url = URL(string: endpoint) else { throw GeminiError.network("接口地址不合法") }
        var content: [[String: Any]] = [["type": "text", "text": prompt]]
        if let imageJPEGData {
            content.append(["type": "image_url",
                            "image_url": ["url": "data:image/jpeg;base64," + imageJPEGData.base64EncodedString()]])
        }
        var body: [String: Any] = [
            "model": model,
            "messages": [["role": "user", "content": content]],
            "stream": false,
        ]
        if provider == .deepseek {
            // DeepSeek 思考模式：开关+强度；不传 temperature/presence_penalty/frequency_penalty。
            // 无 tools 请求，多轮不回传 reasoning_content（本 App 单轮请求，天然不带）。
            body["thinking"] = ["type": DeepSeekThinking.enabled ? "enabled" : "disabled"]
            if DeepSeekThinking.enabled {
                body["reasoning_effort"] = DeepSeekThinking.effort
            }
        }
        let data = try await postJSON(url: url, headers: ["Authorization": "Bearer \(key)"], body: body)
        struct Resp: Decodable {
            struct Choice: Decodable {
                struct Message: Decodable {
                    var content: String?
                    var reasoning_content: String?
                }
                var message: Message?
            }
            var choices: [Choice]?
        }
        guard let resp = try? JSONDecoder().decode(Resp.self, from: data),
              let msg = resp.choices?.first?.message,
              let text = msg.content, !text.isEmpty else {
            throw GeminiError.emptyResponse
        }
        return AIResult(content: text, reasoning: msg.reasoning_content ?? "")
    }

    /// Claude Messages API：x-api-key + anthropic-version，图片为 base64 source 块。
    private static func generateClaude(prompt: String, imageJPEGData: Data?, key: String) async throws -> String {
        guard let url = URL(string: "https://api.anthropic.com/v1/messages") else {
            throw GeminiError.network("接口地址不合法")
        }
        var content: [[String: Any]] = []
        if let imageJPEGData {
            content.append(["type": "image",
                            "source": ["type": "base64", "media_type": "image/jpeg",
                                       "data": imageJPEGData.base64EncodedString()]])
        }
        content.append(["type": "text", "text": prompt])
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 8192,
            "messages": [["role": "user", "content": content]],
        ]
        let data = try await postJSON(url: url,
                                      headers: ["x-api-key": key, "anthropic-version": "2023-06-01"],
                                      body: body)
        struct Resp: Decodable {
            struct Block: Decodable { var type: String?; var text: String? }
            var content: [Block]?
        }
        guard let resp = try? JSONDecoder().decode(Resp.self, from: data),
              let text = resp.content?.filter({ $0.type == "text" })
                .compactMap({ $0.text }).joined(), !text.isEmpty else {
            throw GeminiError.emptyResponse
        }
        return text
    }

    // MARK: 三个功能
    static func explain(question q: Question) async throws -> AIResult {
        let opts = q.options.enumerated().map { "\(letter($0.offset)). \($0.element)" }.joined(separator: "\n")
        let prompt = """
        你是高考\(q.subjectName)老师。请讲解下面这道题：先点明考查的知识点，再逐步推导，最后给出答案并提醒易错点。用中文，公式用 $...$ 包裹的 TeX 写法，不要用 Markdown 表格。
        科目：\(q.subjectName)；题型：\(q.typeName)；知识点：\(q.knowledge.joined(separator: "、"))
        \(q.material.isEmpty ? "" : "材料：\(q.material)\n")题干：\(q.stem)
        \(opts.isEmpty ? "" : "选项：\n\(opts)\n")参考答案：\(q.answerText)
        """
        return try await generateResult(prompt: prompt)
    }

    /// 逐点批改：客观题对错+错因；填空/主观按要点给得分、扣分点、订正写法、知识点。
    static func grade(question q: Question, studentAnswer: String, fullScore: Int) async throws -> AIResult {
        let opts = q.options.enumerated().map { "\(letter($0.offset)). \($0.element)" }.joined(separator: "\n")
        let prompt = """
        你是高考\(q.subjectName)阅卷老师，批改下面这道\(q.typeName)（满分 \(fullScore) 分）。要求：
        1. 先给得分/满分；
        2. 客观题：判对错并定位错因（概念/计算/审题/方法）；
        3. 填空/主观题：逐点对照参考要点，列答对的点、扣分点；
        4. 给订正写法（规范的完整解法或表述）；
        5. 列涉及知识点与一句复习建议。
        用中文，公式用 $...$ 包裹，不要 Markdown 表格。结尾注明：人工智能批改仅供参考。
        科目：\(q.subjectName)；知识点：\(q.knowledge.joined(separator: "、"))
        \(q.material.isEmpty ? "" : "材料：\(q.material)\n")题干：\(q.stem)
        \(opts.isEmpty ? "" : "选项：\n\(opts)\n")参考答案：\(q.answerText)
        学生作答：\(studentAnswer.isEmpty ? "（未作答）" : studentAnswer)
        """
        return try await generateResult(prompt: prompt)
    }

    /// 手写识别：图片经所选服务商多模态转写，公式转可读 TeX 文本，供用户核对修改后再批改。
    static func recognizeHandwriting(imageJPEGData: Data, subjectName: String,
                                     question: Question?) async throws -> String {
        var prompt = """
        请识别图片中的手写内容（高考\(subjectName)解答），逐行转写成文字；公式用 $...$ 包裹的 TeX 写法转写（如 $\\frac{1}{2}$、$x^2$、$H_2SO_4$）。
        只输出转写结果，不要批改、不要点评、不要补写图片里没有的步骤。看不清的字用 □ 标注。
        """
        if let q = question {
            prompt += "\n关联题目（仅供识别时参考语境，不要抄题目）：\(q.stem)"
        }
        return try await generate(prompt: prompt, imageJPEGData: imageJPEGData)
    }

    /// 按转写文本批改（可无关联题目）。
    static func gradeTranscription(subjectName: String, transcription: String,
                                   question: Question?, fullScore: Int) async throws -> AIResult {
        var prompt = """
        你是高考\(subjectName)阅卷老师。批改下面这份手写解答的转写文本（满分按 \(fullScore) 分估算）：
        1. 得分/满分；2. 逐步指出每一步对错与扣分点；3. 订正写法；4. 涉及知识点与复习建议。
        用中文，公式用 $...$ 包裹，不要 Markdown 表格。结尾注明：人工智能批改仅供参考。
        """
        if let q = question {
            prompt += "\n题目：\(q.stem)\n参考答案：\(q.answerText)\n知识点：\(q.knowledge.joined(separator: "、"))"
        } else {
            prompt += "\n注意：没有关联原题，只能按解答本身的逻辑与计算批改，请在开头说明这一局限，不要臆测原题条件。"
        }
        prompt += "\n学生解答（手写转写）：\n\(transcription)"
        return try await generateResult(prompt: prompt)
    }

    /// 整卷批改报告
    static func wholePaperReport(title: String, items: [(question: Question, studentAnswer: String, correct: Bool?)]) async throws -> AIResult {
        var lines: [String] = []
        for (i, item) in items.enumerated() {
            let q = item.question
            lines.append("第\(i + 1)题（\(q.subjectName)·\(q.typeName)·知识点：\(q.knowledge.joined(separator: "、"))）题干：\(q.stem) 参考答案：\(q.answerText) 学生作答：\(item.studentAnswer.isEmpty ? "未作答" : item.studentAnswer) 客观判分：\(item.correct.map { $0 ? "对" : "错" } ?? "主观题待评")")
        }
        let prompt = """
        你是高考阅卷组老师，为试卷「\(title)」写整卷批改报告：
        1. 总分估算（说明各题型满分假设）；2. 分题得分与主要扣分点；3. 薄弱知识点（按严重程度排序）；4. 订正建议与下一步复习重点。
        用中文，公式用 $...$ 包裹，不要 Markdown 表格。结尾注明：人工智能批改仅供参考。
        \(lines.joined(separator: "\n"))
        """
        return try await generateResult(prompt: prompt)
    }

    static func generateMockQuestions(subject: Subject, knowledge: String, count: Int) async throws -> [Question] {
        let prompt = """
        请生成 \(count) 道高考\(subject.name)模拟题，考查知识点「\(knowledge)」，难度贴近高考。只输出一个 JSON 数组，不要任何解释文字，不要 Markdown 代码围栏。数组元素字段：
        {"id":"ai-\(subject.rawValue)-序号","subject":"\(subject.rawValue)","kind":"mock","year":null,"paper":"人工智能生成模拟题","number":"序号","type":"single 或 multiple 或 fill 或 subjective","material":"","stem":"题干，公式用 $...$ TeX","options":["选项文本",...],"answerIndex":单选为整数下标、多选为下标数组、填空主观为 null,"answerText":"选择题填字母如 B 或 AC，填空主观填答案要点","explanation":"解析","knowledge":["\(knowledge)"],"difficulty":3,"figureNote":"","source":"人工智能生成"}
        选择题 options 给 4 个且不要带 A. B. 前缀；填空/主观 options 为 []。不要出依赖图片的题。
        """
        let text = try await generate(prompt: prompt)
        let json = extractJSONArray(text)
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([Question].self, from: data),
              !decoded.isEmpty else {
            throw GeminiError.network("人工智能返回的题目格式无法解析，请重试生成。")
        }
        return decoded.map { q in
            var q = q
            q.subject = subject.rawValue
            if q.knowledge.isEmpty { q.knowledge = [knowledge] }
            return q
        }
    }

    private static func extractJSONArray(_ text: String) -> String {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.hasPrefix("```") {
            t = t.replacingOccurrences(of: "```json", with: "")
                 .replacingOccurrences(of: "```", with: "")
                 .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let start = t.firstIndex(of: "["), let end = t.lastIndex(of: "]"), start < end {
            return String(t[start...end])
        }
        return t
    }
    static func letter(_ i: Int) -> String {
        let letters = ["A", "B", "C", "D", "E", "F", "G", "H"]
        return i < letters.count ? letters[i] : "\(i + 1)"
    }
}
