import Foundation
import Security

// Gemini API（Google 官方文档 ai.google.dev，2026-12-18 核实）：
// POST https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent
// 请求头 x-goog-api-key: <Key>，Content-Type: application/json
// 请求体 {"contents":[{"parts":[{"text":"..."}]}]}
// 响应 candidates[0].content.parts[].text
// 默认模型 gemini-3.8-flash（官方模型页列为 Stable），设置里可改。
// Key 只存 Keychain，绝不写死在代码里。

enum KeychainStore {
    private static let service = "com.andytransport.gaokaoquiz.gemini"
    private static let account = "api-key"

    static func save(_ value: String) -> Bool {
        delete()
        guard !value.isEmpty, let data = value.data(using: .utf8) else { return false }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }
    static func load() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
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
    static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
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
        case .noKey: return "还没填 Gemini API Key。请到「我的 → 设置」里填入你自己的 Key 后再用 AI 功能；刷题等离线功能不受影响。"
        case .http(let code, let msg):
            if code == 400 { return "请求被拒绝（400）：\(msg)。可能是模型名不对，请在设置里检查模型名。" }
            if code == 401 || code == 403 { return "API Key 无效或无权限（\(code)），请在设置里检查 Key。" }
            if code == 429 { return "请求太频繁或额度用尽（429），请稍后再试。" }
            return "Google 服务返回错误（\(code)）：\(msg)"
        case .network(let m): return "网络请求失败：\(m)。请检查网络后重试，离线刷题不受影响。"
        case .emptyResponse: return "AI 没有返回内容，请重试。"
        }
    }
}

struct GeminiClient {
    static let defaultModel = "gemini-3.8-flash"
    static var model: String {
        let m = UserDefaults.standard.string(forKey: "geminiModel") ?? ""
        return m.trimmingCharacters(in: .whitespaces).isEmpty ? defaultModel : m.trimmingCharacters(in: .whitespaces)
    }
    static var hasKey: Bool { KeychainStore.load() != nil }

    static func generate(prompt: String) async throws -> String {
        guard let key = KeychainStore.load() else { throw GeminiError.noKey }
        let modelName = model.hasPrefix("models/") ? String(model.dropFirst(7)) : model
        guard let encoded = modelName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(encoded):generateContent")
        else { throw GeminiError.network("模型名不合法") }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        req.timeoutInterval = 60
        let body: [String: Any] = ["contents": [["parts": [["text": prompt]]]]]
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
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let err = obj["error"] as? [String: Any],
               let m = err["message"] as? String { msg = m }
            throw GeminiError.http(http.statusCode, msg.isEmpty ? "无详细信息" : msg)
        }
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

    // MARK: 三个功能
    static func explain(question q: Question) async throws -> String {
        let opts = q.options.enumerated().map { "\(letter($0.offset)). \($0.element)" }.joined(separator: "\n")
        let prompt = """
        你是高考\(q.subjectName)老师。请讲解下面这道题：先点明考查的知识点，再逐步推导，最后给出答案并提醒易错点。用中文，公式用 $...$ 包裹的 TeX 写法，不要用 Markdown 表格。
        科目：\(q.subjectName)；题型：\(q.typeName)；知识点：\(q.knowledge.joined(separator: "、"))
        \(q.material.isEmpty ? "" : "材料：\(q.material)\n")题干：\(q.stem)
        \(opts.isEmpty ? "" : "选项：\n\(opts)\n")参考答案：\(q.answerText)
        """
        return try await generate(prompt: prompt)
    }

    static func grade(question q: Question, studentAnswer: String) async throws -> String {
        let prompt = """
        你是高考\(q.subjectName)阅卷老师。请批改学生对下面主观题的作答：逐点对照参考要点，指出答对的点、缺失或错误的点，给出得分估计（说明满分假设）与改进建议。用中文，公式用 $...$ 包裹。
        题干：\(q.stem)
        参考要点：\(q.answerText)
        学生作答：\(studentAnswer)
        """
        return try await generate(prompt: prompt)
    }

    static func generateMockQuestions(subject: Subject, knowledge: String, count: Int) async throws -> [Question] {
        let prompt = """
        请生成 \(count) 道高考\(subject.name)模拟题，考查知识点「\(knowledge)」，难度贴近高考。只输出一个 JSON 数组，不要任何解释文字，不要 Markdown 代码围栏。数组元素字段：
        {"id":"ai-\(subject.rawValue)-序号","subject":"\(subject.rawValue)","kind":"mock","year":null,"paper":"AI生成模拟题","number":"序号","type":"single 或 multiple 或 fill 或 subjective","material":"","stem":"题干，公式用 $...$ TeX","options":["选项文本",...],"answerIndex":单选为整数下标、多选为下标数组、填空主观为 null,"answerText":"选择题填字母如 B 或 AC，填空主观填答案要点","explanation":"解析","knowledge":["\(knowledge)"],"difficulty":3,"figureNote":"","source":"AI生成"}
        选择题 options 给 4 个且不要带 A. B. 前缀；填空/主观 options 为 []。不要出依赖图片的题。
        """
        let text = try await generate(prompt: prompt)
        let json = extractJSONArray(text)
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([Question].self, from: data),
              !decoded.isEmpty else {
            throw GeminiError.network("AI 返回的题目格式无法解析，请重试生成。")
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
