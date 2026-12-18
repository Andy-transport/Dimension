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
        case .noKey: return "还没填 Gemini API Key。请到「我的 → 设置」里填入你自己的 Key 后再用人工智能功能；刷题等离线功能不受影响。"
        case .http(let code, let msg):
            if code == 400 { return "请求被拒绝（400）：\(msg)。可能是模型名不对，请在设置里检查模型名。" }
            if code == 401 || code == 403 { return "API Key 无效或无权限（\(code)），请在设置里检查 Key。" }
            if code == 429 { return "请求太频繁或额度用尽（429），请稍后再试。" }
            return "Google 服务返回错误（\(code)）：\(msg)"
        case .network(let m): return "网络请求失败：\(m)。请检查网络后重试，离线刷题不受影响。"
        case .emptyResponse: return "人工智能没有返回内容，请重试。"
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

    static func generate(prompt: String, imageJPEGData: Data? = nil) async throws -> String {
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
        var parts: [[String: Any]] = [["text": prompt]]
        if let imageJPEGData {
            parts.append(["inline_data": ["mime_type": "image/jpeg",
                                           "data": imageJPEGData.base64EncodedString()]])
        }
        let body: [String: Any] = ["contents": [["parts": parts]]]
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

    /// 逐点批改：客观题对错+错因；填空/主观按要点给得分、扣分点、订正写法、知识点。
    static func grade(question q: Question, studentAnswer: String, fullScore: Int) async throws -> String {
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
        return try await generate(prompt: prompt)
    }

    /// 手写识别：图片经 Gemini 多模态转写，公式转可读 TeX 文本，供用户核对修改后再批改。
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
                                   question: Question?, fullScore: Int) async throws -> String {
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
        return try await generate(prompt: prompt)
    }

    /// 整卷批改报告
    static func wholePaperReport(title: String, items: [(question: Question, studentAnswer: String, correct: Bool?)]) async throws -> String {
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
        return try await generate(prompt: prompt)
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
