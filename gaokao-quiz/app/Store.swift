import Foundation
import SwiftUI

@MainActor
final class Store: ObservableObject {
    @Published var questions: [Question] = []
    @Published var knowledgeGroups: [KnowledgeGroup] = []
    @Published var papers: [PaperAudit] = []
    @Published var loadError: String? = nil
    @Published var records: [String: AnswerRecord] = [:]
    @Published var favorites: Set<String> = []
    @Published var wrongIDs: Set<String> = []
    @Published var aiQuestions: [Question] = []

    private var byID: [String: Question] = [:]

    init() { load() }

    private func docURL(_ name: String) -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(name)
    }

    func load() {
        // AI 生成题（本地文件）
        if let data = try? Data(contentsOf: docURL("ai-questions.json")),
           let decoded = try? JSONDecoder().decode([Question].self, from: data) {
            aiQuestions = decoded
        }
        // 进度
        if let data = try? Data(contentsOf: docURL("progress.json")),
           let decoded = try? JSONDecoder().decode(ProgressFile.self, from: data) {
            records = decoded.records
            favorites = Set(decoded.favorites)
            wrongIDs = Set(decoded.wrongIDs)
        }
        // 内置题库
        guard let url = Bundle.main.url(forResource: "questions", withExtension: "json") else {
            loadError = "题库文件缺失（questions.json 未打包），暂时只能查看公式手册与设置。"
            rebuildIndex(base: [])
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let bank = try JSONDecoder().decode(QuestionBank.self, from: data)
            knowledgeGroups = bank.knowledge
            papers = bank.papers
            if bank.questions.isEmpty {
                loadError = "题库为空，暂无题目可刷。可以先看公式手册，或在设置里填 Gemini Key 生成模拟题。"
            }
            rebuildIndex(base: bank.questions)
        } catch {
            loadError = "题库加载失败：\(error.localizedDescription)。题目暂时不可用，公式手册与设置仍可使用。"
            rebuildIndex(base: [])
        }
    }

    private func rebuildIndex(base: [Question]) {
        var seen = Set<String>()
        var merged: [Question] = []
        for q in base + aiQuestions where !seen.contains(q.id) {
            seen.insert(q.id); merged.append(q)
        }
        questions = merged
        byID = Dictionary(uniqueKeysWithValues: merged.map { ($0.id, $0) })
        if !merged.isEmpty { loadError = nil }
    }

    func question(_ id: String) -> Question? { byID[id] }
    func questions(ids: [String]) -> [Question] { ids.compactMap { byID[$0] } }

    // MARK: 进度
    private struct ProgressFile: Codable {
        var records: [String: AnswerRecord]
        var favorites: [String]
        var wrongIDs: [String]
    }
    private func saveProgress() {
        let file = ProgressFile(records: records, favorites: Array(favorites), wrongIDs: Array(wrongIDs))
        if let data = try? JSONEncoder().encode(file) {
            try? data.write(to: docURL("progress.json"), options: .atomic)
        }
    }
    func recordAnswer(id: String, correct: Bool) {
        var r = records[id] ?? AnswerRecord()
        r.attempts += 1
        if correct { r.correct += 1; wrongIDs.remove(id) } else { wrongIDs.insert(id) }
        r.lastCorrect = correct
        records[id] = r
        saveProgress()
    }
    func toggleFavorite(id: String) {
        if favorites.contains(id) { favorites.remove(id) } else { favorites.insert(id) }
        saveProgress()
    }
    func removeWrong(id: String) { wrongIDs.remove(id); saveProgress() }
    func clearProgress() {
        records = [:]; favorites = []; wrongIDs = []
        UserDefaults.standard.removeObject(forKey: "lastQuizIDs")
        UserDefaults.standard.removeObject(forKey: "lastQuizIndex")
        UserDefaults.standard.removeObject(forKey: "lastQuizTitle")
        saveProgress()
    }

    // MARK: 继续上次
    func saveLastQuiz(title: String, ids: [String], index: Int) {
        UserDefaults.standard.set(ids, forKey: "lastQuizIDs")
        UserDefaults.standard.set(index, forKey: "lastQuizIndex")
        UserDefaults.standard.set(title, forKey: "lastQuizTitle")
    }
    var lastQuiz: QuizConfig? {
        guard let ids = UserDefaults.standard.stringArray(forKey: "lastQuizIDs"),
              !ids.isEmpty, ids.contains(where: { byID[$0] != nil }) else { return nil }
        let idx = UserDefaults.standard.integer(forKey: "lastQuizIndex")
        let title = UserDefaults.standard.string(forKey: "lastQuizTitle") ?? "继续上次"
        return QuizConfig(title: title, questionIDs: ids.filter { byID[$0] != nil },
                          startIndex: min(max(idx, 0), ids.count - 1))
    }

    // MARK: AI 题入库
    func addAIQuestions(_ newOnes: [Question]) {
        var existing = Set(aiQuestions.map { $0.id })
        for var q in newOnes {
            q.kind = "mock"
            q.paper = "AI生成模拟题"
            q.year = nil
            if existing.contains(q.id) || byID[q.id] != nil {
                q.id = q.id + "-" + String(UUID().uuidString.prefix(6))
            }
            existing.insert(q.id)
            aiQuestions.append(q)
        }
        if let data = try? JSONEncoder().encode(aiQuestions) {
            try? data.write(to: docURL("ai-questions.json"), options: .atomic)
        }
        let base = questions.filter { q in !aiQuestions.contains(where: { $0.id == q.id }) }
        rebuildIndex(base: base)
    }

    // MARK: 统计
    var totalAttempts: Int { records.values.reduce(0) { $0 + $1.attempts } }
    var totalCorrect: Int { records.values.reduce(0) { $0 + $1.correct } }
    var accuracy: Double { totalAttempts == 0 ? 0 : Double(totalCorrect) / Double(totalAttempts) }
    var answeredCount: Int { records.count }
    var realCount: Int { questions.filter { $0.kind == "real" }.count }
    var mockCount: Int { questions.filter { $0.kind != "real" }.count }

    func subjectStats(_ subject: String) -> (total: Int, attempts: Int, correct: Int) {
        let qs = questions.filter { $0.subject == subject }
        var a = 0, c = 0
        for q in qs { if let r = records[q.id] { a += r.attempts; c += r.correct } }
        return (qs.count, a, c)
    }
    /// 知识点掌握度：做过题的正确率；nil 表示还没做过
    func mastery(point: String) -> (attempts: Int, correct: Int, total: Int) {
        let qs = questions.filter { $0.knowledge.contains(point) }
        var a = 0, c = 0
        for q in qs { if let r = records[q.id] { a += r.attempts; c += r.correct } }
        return (a, c, qs.count)
    }
    func knowledgePoints(subject: String) -> [String] {
        var pts: [String] = []
        for g in knowledgeGroups where g.subject == subject {
            for p in g.points where !pts.contains(p) { pts.append(p) }
        }
        if pts.isEmpty {
            for q in questions where q.subject == subject {
                for p in q.knowledge where !pts.contains(p) { pts.append(p) }
            }
        }
        return pts
    }
    /// 今日 10 题：按日期确定性抽取，同一天不变
    func dailyQuestions(count: Int = 10) -> [Question] {
        guard !questions.isEmpty else { return [] }
        let day = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
        let year = Calendar.current.component(.year, from: Date())
        var seed = UInt64(year * 1000 + day)
        var pool = questions
        // 简单 LCG 洗牌
        for i in stride(from: pool.count - 1, through: 1, by: -1) {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let j = Int((seed >> 33) % UInt64(i + 1))
            pool.swapAt(i, j)
        }
        return Array(pool.prefix(count))
    }
}
