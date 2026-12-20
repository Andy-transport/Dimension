import Foundation

// MARK: - 数据模型（全部只存本机 Documents，不上传）

struct VoiceProfile: Codable, Identifiable, Equatable {
  var id: UUID
  var name: String
  var referenceText: String
  var createdAt: Date
  var duration: Double

  var audioFileName: String { "\(id.uuidString).wav" }
}

struct HistoryItem: Codable, Identifiable, Equatable {
  var id: UUID
  var text: String
  var voiceName: String
  var createdAt: Date
  var duration: Double

  var audioFileName: String { "\(id.uuidString).wav" }
}

enum AppPaths {
  static var documents: URL {
    FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
  }
  static var voicesDir: URL { documents.appendingPathComponent("Voices", isDirectory: true) }
  static var historyDir: URL { documents.appendingPathComponent("History", isDirectory: true) }
  static var voicesIndex: URL { documents.appendingPathComponent("voices.json") }
  static var historyIndex: URL { documents.appendingPathComponent("history.json") }

  static func ensureDirs() {
    try? FileManager.default.createDirectory(at: voicesDir, withIntermediateDirectories: true)
    try? FileManager.default.createDirectory(at: historyDir, withIntermediateDirectories: true)
  }
}

@MainActor
final class AppStore: ObservableObject {
  @Published var voices: [VoiceProfile] = []
  @Published var history: [HistoryItem] = []
  @Published var consented: Bool {
    didSet { UserDefaults.standard.set(consented, forKey: "voiceclone.consented.v1") }
  }

  init() {
    consented = UserDefaults.standard.bool(forKey: "voiceclone.consented.v1")
    AppPaths.ensureDirs()
    voices = Self.load([VoiceProfile].self, from: AppPaths.voicesIndex) ?? []
    history = Self.load([HistoryItem].self, from: AppPaths.historyIndex) ?? []
  }

  private static func load<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try? decoder.decode(T.self, from: data)
  }

  private func save<T: Encodable>(_ value: T, to url: URL) {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    if let data = try? encoder.encode(value) {
      try? data.write(to: url, options: .atomic)
    }
  }

  func voiceAudioURL(_ voice: VoiceProfile) -> URL {
    AppPaths.voicesDir.appendingPathComponent(voice.audioFileName)
  }

  func historyAudioURL(_ item: HistoryItem) -> URL {
    AppPaths.historyDir.appendingPathComponent(item.audioFileName)
  }

  /// 把临时录音/导入文件落到音色库。source 必须是已转好的 WAV。
  func addVoice(name: String, referenceText: String, sourceWav: URL, duration: Double) throws
    -> VoiceProfile
  {
    let voice = VoiceProfile(
      id: UUID(), name: name, referenceText: referenceText, createdAt: Date(),
      duration: duration)
    let dest = voiceAudioURL(voice)
    if FileManager.default.fileExists(atPath: dest.path) {
      try FileManager.default.removeItem(at: dest)
    }
    try FileManager.default.copyItem(at: sourceWav, to: dest)
    voices.insert(voice, at: 0)
    save(voices, to: AppPaths.voicesIndex)
    return voice
  }

  func deleteVoice(_ voice: VoiceProfile) {
    try? FileManager.default.removeItem(at: voiceAudioURL(voice))
    voices.removeAll { $0.id == voice.id }
    save(voices, to: AppPaths.voicesIndex)
  }

  func addHistory(text: String, voiceName: String, sourceWav: URL, duration: Double) throws
    -> HistoryItem
  {
    let item = HistoryItem(
      id: UUID(), text: text, voiceName: voiceName, createdAt: Date(), duration: duration)
    let dest = historyAudioURL(item)
    if FileManager.default.fileExists(atPath: dest.path) {
      try FileManager.default.removeItem(at: dest)
    }
    try FileManager.default.copyItem(at: sourceWav, to: dest)
    history.insert(item, at: 0)
    save(history, to: AppPaths.historyIndex)
    return item
  }

  func deleteHistory(_ item: HistoryItem) {
    try? FileManager.default.removeItem(at: historyAudioURL(item))
    history.removeAll { $0.id == item.id }
    save(history, to: AppPaths.historyIndex)
  }
}
