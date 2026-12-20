import Foundation

// MARK: - ZipVoice 引擎（sherpa-onnx C API，全部本机推理）
//
// 模型文件随 IPA 打包在 .app/Model/ 下（见 build.sh）：
//   encoder.int8.onnx / decoder.int8.onnx / tokens.txt / lexicon.txt
//   lexicon-en-us.txt / vocos_24khz.onnx
// 不打包 espeak-ng-data（sherpa-onnx v2.x 已移除 espeak-ng，走 lexicon 路径）。

enum EngineError: LocalizedError {
  case modelMissing([String])
  case referenceUnreadable
  case generationFailed

  var errorDescription: String? {
    switch self {
    case .modelMissing(let files):
      return "模型文件不完整，缺少：\(files.joined(separator: "、"))。请重新安装完整包。"
    case .referenceUnreadable:
      return "参考音频读不出来，请重新录制或导入。"
    case .generationFailed:
      return "生成失败。参考文本要和参考音频说的内容逐字一致，长文案先拆短再试。"
    }
  }
}

struct ModelStatus {
  var directory: URL?
  var missing: [String]
  var totalBytes: Int64

  var isReady: Bool { directory != nil && missing.isEmpty }
  var sizeText: String {
    ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
  }
}

final class TtsEngine {
  static let shared = TtsEngine()

  static let modelFiles = [
    "encoder.int8.onnx",
    "decoder.int8.onnx",
    "tokens.txt",
    "lexicon.txt",
    "lexicon-en-us.txt",
    "vocos_24khz.onnx",
  ]

  private var tts: SherpaOnnxOfflineTtsWrapper?
  private let lock = NSLock()

  private init() {}

  static func modelStatus() -> ModelStatus {
    let candidates: [URL] = [
      Bundle.main.bundleURL.appendingPathComponent("Model", isDirectory: true),
      AppPaths.documents.appendingPathComponent("Model", isDirectory: true),
    ]
    for dir in candidates {
      var missing: [String] = []
      var total: Int64 = 0
      for name in modelFiles {
        let url = dir.appendingPathComponent(name)
        if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
          let size = attrs[.size] as? NSNumber
        {
          total += size.int64Value
        } else {
          missing.append(name)
        }
      }
      if missing.isEmpty {
        return ModelStatus(directory: dir, missing: [], totalBytes: total)
      }
      if total > 0 {
        return ModelStatus(directory: dir, missing: missing, totalBytes: total)
      }
    }
    return ModelStatus(directory: nil, missing: modelFiles, totalBytes: 0)
  }

  /// 首次生成时加载模型（约几秒），之后复用。必须在后台队列调用。
  private func loadIfNeeded() throws -> SherpaOnnxOfflineTtsWrapper {
    if let tts { return tts }
    let status = Self.modelStatus()
    guard status.isReady, let dir = status.directory else {
      throw EngineError.modelMissing(status.missing)
    }
    func p(_ name: String) -> String { dir.appendingPathComponent(name).path }

    let zipvoice = sherpaOnnxOfflineTtsZipvoiceModelConfig(
      tokens: p("tokens.txt"),
      encoder: p("encoder.int8.onnx"),
      decoder: p("decoder.int8.onnx"),
      vocoder: p("vocos_24khz.onnx"),
      lexicon: "\(p("lexicon.txt")),\(p("lexicon-en-us.txt"))"
    )
    let modelConfig = sherpaOnnxOfflineTtsModelConfig(numThreads: 4, zipvoice: zipvoice)
    var config = sherpaOnnxOfflineTtsConfig(model: modelConfig)
    let wrapper = SherpaOnnxOfflineTtsWrapper(config: &config)
    tts = wrapper
    return wrapper
  }

  struct Result {
    var wavURL: URL
    var duration: Double
    var sampleRate: Int
  }

  /// 零样本克隆生成。同步阻塞，调用方放后台队列。
  func generate(
    text: String, referenceWav: URL, referenceText: String, speed: Float
  ) throws -> Result {
    lock.lock()
    defer { lock.unlock() }

    let engine = try loadIfNeeded()
    guard FileManager.default.fileExists(atPath: referenceWav.path) else {
      throw EngineError.referenceUnreadable
    }
    let reference = SherpaOnnxWaveWrapper.readWave(filename: referenceWav.path)
    let samples = reference.samples
    guard !samples.isEmpty, reference.sampleRate > 0 else {
      throw EngineError.referenceUnreadable
    }

    var genConfig = SherpaOnnxGenerationConfigSwift()
    genConfig.speed = speed
    genConfig.referenceAudio = samples
    genConfig.referenceSampleRate = reference.sampleRate
    genConfig.referenceText = referenceText
    genConfig.numSteps = 4
    genConfig.extra = ["min_char_in_sentence": "10"]

    let audio = engine.generateWithConfig(
      text: text, config: genConfig, callback: nil, arg: nil)
    guard audio.n > 0, audio.sampleRate > 0 else {
      throw EngineError.generationFailed
    }

    let outURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("gen-\(UUID().uuidString).wav")
    // 实测输出峰值可能超过满幅（本机样音峰值 1.114），写 WAV 前做峰值归一化防削波
    try Self.writeWav(
      samples: audio.samples, sampleRate: Int(audio.sampleRate), to: outURL)
    return Result(
      wavURL: outURL,
      duration: Double(audio.n) / Double(audio.sampleRate),
      sampleRate: Int(audio.sampleRate))
  }

  /// 写 16-bit PCM 单声道 WAV，峰值超过 0.99 时整体缩放。
  static func writeWav(samples: [Float], sampleRate: Int, to url: URL) throws {
    guard !samples.isEmpty, sampleRate > 0 else {
      throw EngineError.generationFailed
    }
    var peak: Float = 0
    for s in samples { peak = max(peak, abs(s)) }
    let scale: Float = peak > 0.99 ? 0.99 / peak : 1.0

    var data = Data()
    data.reserveCapacity(44 + samples.count * 2)
    func appendString(_ s: String) { data.append(s.data(using: .ascii)!) }
    func appendUInt32(_ v: UInt32) {
      var le = v.littleEndian
      data.append(Data(bytes: &le, count: 4))
    }
    func appendUInt16(_ v: UInt16) {
      var le = v.littleEndian
      data.append(Data(bytes: &le, count: 2))
    }
    let dataBytes = UInt32(samples.count * 2)
    appendString("RIFF")
    appendUInt32(36 + dataBytes)
    appendString("WAVE")
    appendString("fmt ")
    appendUInt32(16)
    appendUInt16(1)  // PCM
    appendUInt16(1)  // 单声道
    appendUInt32(UInt32(sampleRate))
    appendUInt32(UInt32(sampleRate * 2))  // byte rate
    appendUInt16(2)  // block align
    appendUInt16(16)  // bits per sample
    appendString("data")
    appendUInt32(dataBytes)
    for s in samples {
      let clamped = max(-1.0, min(1.0, s * scale))
      appendUInt16(UInt16(bitPattern: Int16(clamped * 32767)))
    }
    try data.write(to: url, options: .atomic)
  }
}
