import AVFoundation
import Foundation
import Speech

// MARK: - 录音（24kHz 单声道 16bit WAV，和模型输出采样率一致）

@MainActor
final class Recorder: NSObject, ObservableObject {
  @Published var isRecording = false
  @Published var elapsed: Double = 0
  @Published var lastFile: URL?
  @Published var lastDuration: Double = 0

  private var recorder: AVAudioRecorder?
  private var timer: Timer?
  private var startDate: Date?

  func requestPermission() async -> Bool {
    await withCheckedContinuation { cont in
      AVAudioSession.sharedInstance().requestRecordPermission { granted in
        cont.resume(returning: granted)
      }
    }
  }

  func start() throws {
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
    try session.setActive(true)

    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("record-\(UUID().uuidString).wav")
    let settings: [String: Any] = [
      AVFormatIDKey: Int(kAudioFormatLinearPCM),
      AVSampleRateKey: 24000,
      AVNumberOfChannelsKey: 1,
      AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsBigEndianKey: false,
    ]
    let rec = try AVAudioRecorder(url: url, settings: settings)
    rec.prepareToRecord()
    guard rec.record() else {
      throw NSError(
        domain: "VoiceClone", code: 1,
        userInfo: [NSLocalizedDescriptionKey: "录音启动失败，请检查麦克风权限。"])
    }
    recorder = rec
    lastFile = url
    startDate = Date()
    elapsed = 0
    isRecording = true
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
      Task { @MainActor in
        guard let self, let start = self.startDate else { return }
        self.elapsed = Date().timeIntervalSince(start)
        if self.elapsed >= 20 { self.stop() }
      }
    }
  }

  func stop() {
    timer?.invalidate()
    timer = nil
    recorder?.stop()
    recorder = nil
    if let start = startDate {
      lastDuration = Date().timeIntervalSince(start)
    }
    startDate = nil
    isRecording = false
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }
}

// MARK: - 播放

@MainActor
final class Player: NSObject, ObservableObject, AVAudioPlayerDelegate {
  @Published var playingURL: URL?
  private var player: AVAudioPlayer?

  func toggle(url: URL) {
    if playingURL == url {
      stop()
      return
    }
    stop()
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .default)
      try session.setActive(true)
      let p = try AVAudioPlayer(contentsOf: url)
      p.delegate = self
      p.prepareToPlay()
      p.play()
      player = p
      playingURL = url
    } catch {
      playingURL = nil
    }
  }

  func stop() {
    player?.stop()
    player = nil
    playingURL = nil
  }

  nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    Task { @MainActor in
      self.playingURL = nil
      self.player = nil
    }
  }
}

// MARK: - 导入音频转 WAV（任意常见格式 -> 24kHz 单声道 16bit WAV）

enum AudioConvert {
  static func convertToWav24k(source: URL) throws -> (url: URL, duration: Double) {
    let needsScope = source.startAccessingSecurityScopedResource()
    defer { if needsScope { source.stopAccessingSecurityScopedResource() } }

    let input = try AVAudioFile(forReading: source)
    let inFormat = input.processingFormat
    guard
      let outFormat = AVAudioFormat(
        commonFormat: .pcmFormatInt16, sampleRate: 24000, channels: 1, interleaved: true)
    else {
      throw NSError(
        domain: "VoiceClone", code: 2,
        userInfo: [NSLocalizedDescriptionKey: "无法创建目标音频格式。"])
    }
    guard let converter = AVAudioConverter(from: inFormat, to: outFormat) else {
      throw NSError(
        domain: "VoiceClone", code: 3,
        userInfo: [NSLocalizedDescriptionKey: "这个音频格式暂时无法转换，换一个 WAV/MP3/M4A 试试。"])
    }

    let outURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("import-\(UUID().uuidString).wav")
    let output = try AVAudioFile(
      forWriting: outURL, settings: outFormat.settings,
      commonFormat: .pcmFormatInt16, interleaved: true)

    let capacity: AVAudioFrameCount = 16384
    var finished = false
    var convertError: NSError?
    while !finished {
      guard
        let outBuffer = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: capacity)
      else { break }
      let status = converter.convert(to: outBuffer, error: &convertError) { _, outStatus in
        guard
          let inBuffer = AVAudioPCMBuffer(pcmFormat: inFormat, frameCapacity: capacity)
        else {
          outStatus.pointee = .endOfStream
          return nil
        }
        do {
          try input.read(into: inBuffer)
        } catch {
          outStatus.pointee = .endOfStream
          return nil
        }
        if inBuffer.frameLength == 0 {
          outStatus.pointee = .endOfStream
          return nil
        }
        outStatus.pointee = .haveData
        return inBuffer
      }
      if outBuffer.frameLength > 0 {
        try output.write(from: outBuffer)
      }
      switch status {
      case .endOfStream, .error:
        finished = true
      default:
        break
      }
    }
    if let convertError { throw convertError }

    let duration = Double(output.length) / 24000.0
    return (outURL, duration)
  }

  static func wavDuration(url: URL) -> Double {
    guard let file = try? AVAudioFile(forReading: url) else { return 0 }
    return Double(file.length) / file.processingFormat.sampleRate
  }
}

// MARK: - Apple Speech 本机转写（zh-CN，优先端侧识别）

enum Transcriber {
  static func requestAuthorization() async -> Bool {
    await withCheckedContinuation { cont in
      SFSpeechRecognizer.requestAuthorization { status in
        cont.resume(returning: status == .authorized)
      }
    }
  }

  static func transcribe(url: URL) async throws -> String {
    guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN")),
      recognizer.isAvailable
    else {
      throw NSError(
        domain: "VoiceClone", code: 4,
        userInfo: [NSLocalizedDescriptionKey: "这台设备暂时不能用中文语音识别，请手填参考文本。"])
    }
    let request = SFSpeechURLRecognitionRequest(url: url)
    request.shouldReportPartialResults = false
    if recognizer.supportsOnDeviceRecognition {
      request.requiresOnDeviceRecognition = true
    }
    return try await withCheckedThrowingContinuation { cont in
      var resumed = false
      // 必须保活 task，否则识别可能被提前取消
      var task: SFSpeechRecognitionTask?
      task = recognizer.recognitionTask(with: request) { result, error in
        _ = task
        if let error {
          if !resumed {
            resumed = true
            cont.resume(throwing: error)
          }
          return
        }
        guard let result, result.isFinal else { return }
        if !resumed {
          resumed = true
          cont.resume(returning: result.bestTranscription.formattedString)
        }
      }
    }
  }
}
