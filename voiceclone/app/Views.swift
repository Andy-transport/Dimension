import SwiftUI
import UniformTypeIdentifiers

// 界面约定：卡片实色（secondarySystemBackground），只小控件用系统原生样式，
// 底栏系统原生 TabView。不手搭玻璃背板/描边/阴影。

private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
  content()
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(.secondarySystemBackground))
    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
}

private func aiBadge() -> some View {
  Text("AI 生成")
    .font(.caption2.weight(.semibold))
    .padding(.horizontal, 6)
    .padding(.vertical, 2)
    .background(Color.orange.opacity(0.18))
    .foregroundColor(.orange)
    .clipShape(Capsule())
}

// MARK: - 首次授权确认

struct ConsentView: View {
  @EnvironmentObject var store: AppStore
  @State private var checked = false

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          card {
            VStack(alignment: .leading, spacing: 10) {
              Label("只克隆你自己或已授权的声音", systemImage: "person.wave.2")
                .font(.headline)
              Text("录音和导入的音频只保存在这台设备上，生成也在本机完成，不上传任何服务器。")
              Text("请不要克隆未经本人同意的声音，也不要用生成的语音冒充他人。")
              Text("所有生成音频都会标注「AI 生成」，导出分享时请保留这一说明。")
            }
            .font(.subheadline)
          }

          Toggle("我确认只录制/导入我本人或已获明确授权的声音", isOn: $checked)
            .font(.subheadline)

          Button {
            store.consented = true
          } label: {
            Text("同意并开始使用")
              .frame(maxWidth: .infinity)
          }
          .buttonStyle(.borderedProminent)
          .disabled(!checked)
        }
        .padding()
      }
      .navigationTitle("音色克隆器")
    }
  }
}

// MARK: - 生成页

struct GenerateView: View {
  @EnvironmentObject var store: AppStore
  @EnvironmentObject var player: Player

  @State private var selectedVoiceID: UUID?
  @State private var text = ""
  @State private var speed: Double = 1.0
  @State private var generating = false
  @State private var statusText: String?
  @State private var errorText: String?
  @State private var lastResult: HistoryItem?

  private var selectedVoice: VoiceProfile? {
    store.voices.first { $0.id == selectedVoiceID } ?? store.voices.first
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          if store.voices.isEmpty {
            card {
              VStack(alignment: .leading, spacing: 8) {
                Label("还没有音色", systemImage: "waveform")
                  .font(.headline)
                Text("先到「音色库」录一段 5–15 秒你自己的声音，或导入一段清晰人声。")
                  .font(.subheadline)
                  .foregroundColor(.secondary)
              }
            }
          } else {
            card {
              VStack(alignment: .leading, spacing: 10) {
                Text("选择音色").font(.headline)
                Picker("音色", selection: $selectedVoiceID) {
                  ForEach(store.voices) { voice in
                    Text(voice.name).tag(Optional(voice.id))
                  }
                }
                .pickerStyle(.menu)
                if let voice = selectedVoice {
                  Text("参考文本：\(voice.referenceText)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
              }
            }
          }

          card {
            VStack(alignment: .leading, spacing: 10) {
              HStack {
                Text("要说的话").font(.headline)
                Spacer()
                Text("\(text.count) 字")
                  .font(.caption)
                  .foregroundColor(.secondary)
              }
              TextEditor(text: $text)
                .frame(minHeight: 110)
                .font(.body)
              Text("建议一次不超过 200 字，长文案拆开生成更稳。")
                .font(.caption)
                .foregroundColor(.secondary)
              HStack {
                Text("语速").font(.subheadline)
                Slider(value: $speed, in: 0.8...1.2, step: 0.05)
                Text(String(format: "%.2f×", speed))
                  .font(.caption.monospacedDigit())
                  .frame(width: 44, alignment: .trailing)
              }
            }
          }

          Button {
            generate()
          } label: {
            HStack {
              if generating { ProgressView() }
              Text(generating ? "生成中…" : "生成语音")
            }
            .frame(maxWidth: .infinity)
          }
          .buttonStyle(.borderedProminent)
          .disabled(
            generating || selectedVoice == nil
              || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

          if let statusText {
            Text(statusText)
              .font(.caption)
              .foregroundColor(.secondary)
          }

          if let item = lastResult {
            card {
              VStack(alignment: .leading, spacing: 10) {
                HStack {
                  Text("刚生成").font(.headline)
                  aiBadge()
                  Spacer()
                  Text(String(format: "%.1f 秒", item.duration))
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                Text(item.text)
                  .font(.subheadline)
                  .lineLimit(3)
                HStack(spacing: 12) {
                  Button {
                    player.toggle(url: store.historyAudioURL(item))
                  } label: {
                    Label(
                      player.playingURL == store.historyAudioURL(item) ? "停止" : "播放",
                      systemImage: player.playingURL == store.historyAudioURL(item)
                        ? "stop.fill" : "play.fill")
                  }
                  .buttonStyle(.bordered)

                  ShareLink(item: store.historyAudioURL(item)) {
                    Label("导出 WAV", systemImage: "square.and.arrow.up")
                  }
                  .buttonStyle(.bordered)
                }
              }
            }
          }
        }
        .padding()
      }
      .navigationTitle("生成")
      .onAppear {
        if selectedVoiceID == nil { selectedVoiceID = store.voices.first?.id }
      }
      .alert("生成失败", isPresented: .constant(errorText != nil)) {
        Button("好") { errorText = nil }
      } message: {
        Text(errorText ?? "")
      }
    }
  }

  private func generate() {
    guard let voice = selectedVoice else { return }
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    generating = true
    statusText = "本机生成中，首次生成要先加载模型，可能要等十几秒…"
    let referenceURL = store.voiceAudioURL(voice)
    let referenceText = voice.referenceText
    let voiceName = voice.name
    let speedValue = Float(speed)

    Task.detached(priority: .userInitiated) {
      do {
        let result = try TtsEngine.shared.generate(
          text: trimmed, referenceWav: referenceURL,
          referenceText: referenceText, speed: speedValue)
        await MainActor.run {
          do {
            let item = try store.addHistory(
              text: trimmed, voiceName: voiceName,
              sourceWav: result.wavURL, duration: result.duration)
            lastResult = item
            statusText = "已生成并存到「历史」。这是 AI 生成的语音。"
          } catch {
            errorText = error.localizedDescription
          }
          generating = false
        }
      } catch {
        await MainActor.run {
          errorText = error.localizedDescription
          statusText = nil
          generating = false
        }
      }
    }
  }
}

// MARK: - 音色库

struct VoicesView: View {
  @EnvironmentObject var store: AppStore
  @EnvironmentObject var player: Player
  @State private var showingAdd = false

  var body: some View {
    NavigationStack {
      Group {
        if store.voices.isEmpty {
          VStack(spacing: 12) {
            Image(systemName: "waveform")
              .font(.largeTitle)
              .foregroundColor(.secondary)
            Text("还没有音色")
              .font(.headline)
            Text("录一段 5–15 秒你自己的声音，\n就能用这个音色朗读任意文案。")
              .font(.subheadline)
              .foregroundColor(.secondary)
              .multilineTextAlignment(.center)
            Button("添加音色") { showingAdd = true }
              .buttonStyle(.borderedProminent)
          }
          .padding()
        } else {
          List {
            ForEach(store.voices) { voice in
              HStack(spacing: 12) {
                Button {
                  player.toggle(url: store.voiceAudioURL(voice))
                } label: {
                  Image(
                    systemName: player.playingURL == store.voiceAudioURL(voice)
                      ? "stop.circle.fill" : "play.circle.fill"
                  )
                  .font(.title2)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 3) {
                  Text(voice.name).font(.body.weight(.medium))
                  Text(voice.referenceText)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                  Text(
                    "\(voice.createdAt.formatted(date: .abbreviated, time: .shortened)) · 参考音频 \(String(format: "%.1f", voice.duration)) 秒"
                  )
                  .font(.caption2)
                  .foregroundColor(.secondary)
                }
              }
              .padding(.vertical, 4)
            }
            .onDelete { offsets in
              for index in offsets {
                player.stop()
                store.deleteVoice(store.voices[index])
              }
            }
          }
        }
      }
      .navigationTitle("音色库")
      .toolbar {
        ToolbarItem(placement: .primaryAction) {
          Button {
            showingAdd = true
          } label: {
            Image(systemName: "plus")
          }
        }
      }
      .sheet(isPresented: $showingAdd) {
        AddVoiceView()
          .environmentObject(store)
          .environmentObject(player)
      }
    }
  }
}

struct AddVoiceView: View {
  @EnvironmentObject var store: AppStore
  @EnvironmentObject var player: Player
  @Environment(\.dismiss) var dismiss

  @StateObject private var recorder = Recorder()
  @State private var name = ""
  @State private var referenceText = ""
  @State private var pendingWav: URL?
  @State private var pendingDuration: Double = 0
  @State private var importing = false
  @State private var transcribing = false
  @State private var errorText: String?
  @State private var authorized = false

  private let prompt = "你好，这是我的声音样本。今天天气不错，我想把这段话读得清楚又自然。"

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          card {
            VStack(alignment: .leading, spacing: 8) {
              Text("音色名称").font(.headline)
              TextField("例如：我的声音", text: $name)
                .textFieldStyle(.roundedBorder)
            }
          }

          card {
            VStack(alignment: .leading, spacing: 10) {
              Text("第一步：录一段参考音频").font(.headline)
              Text("在安静环境里，用平时说话的语速朗读下面这段话，录 5–15 秒。")
                .font(.subheadline)
                .foregroundColor(.secondary)
              Text(prompt)
                .font(.body)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

              Toggle("这是我本人或已获明确授权的声音", isOn: $authorized)
                .font(.subheadline)

              HStack(spacing: 12) {
                if recorder.isRecording {
                  Button(role: .destructive) {
                    recorder.stop()
                    pendingWav = recorder.lastFile
                    pendingDuration = recorder.lastDuration
                    if referenceText.isEmpty { referenceText = prompt }
                  } label: {
                    Label(
                      String(format: "停止（%.1f 秒）", recorder.elapsed),
                      systemImage: "stop.circle.fill")
                  }
                  .buttonStyle(.borderedProminent)
                } else {
                  Button {
                    startRecording()
                  } label: {
                    Label("开始录音", systemImage: "mic.fill")
                  }
                  .buttonStyle(.borderedProminent)
                  .disabled(!authorized)
                }

                Button {
                  importing = true
                } label: {
                  Label("导入音频", systemImage: "folder")
                }
                .buttonStyle(.bordered)
                .disabled(!authorized || recorder.isRecording)
              }

              if let pendingWav {
                HStack(spacing: 12) {
                  Button {
                    player.toggle(url: pendingWav)
                  } label: {
                    Label(
                      player.playingURL == pendingWav ? "停止" : "试听",
                      systemImage: player.playingURL == pendingWav
                        ? "stop.fill" : "play.fill")
                  }
                  .buttonStyle(.bordered)
                  Text(String(format: "参考音频 %.1f 秒", pendingDuration))
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                if pendingDuration < 3 {
                  Text("太短了，至少录 3 秒，建议 5–15 秒。")
                    .font(.caption)
                    .foregroundColor(.orange)
                } else if pendingDuration > 20 {
                  Text("偏长，建议控制在 15 秒以内，太长会拖慢生成。")
                    .font(.caption)
                    .foregroundColor(.orange)
                }
              }
            }
          }

          card {
            VStack(alignment: .leading, spacing: 10) {
              Text("第二步：参考文本").font(.headline)
              Text("必须和参考音频说的内容逐字一致，差一个字都会影响相似度。照着上面朗读就不用改；导入的音频可以用本机识别先转一版再校对。")
                .font(.caption)
                .foregroundColor(.secondary)
              TextEditor(text: $referenceText)
                .frame(minHeight: 70)
                .font(.body)
              Button {
                transcribe()
              } label: {
                HStack {
                  if transcribing { ProgressView() }
                  Text(transcribing ? "识别中…" : "本机识别参考音频")
                }
              }
              .buttonStyle(.bordered)
              .disabled(pendingWav == nil || transcribing)
            }
          }

          Button {
            save()
          } label: {
            Text("保存到音色库")
              .frame(maxWidth: .infinity)
          }
          .buttonStyle(.borderedProminent)
          .disabled(
            pendingWav == nil || pendingDuration < 3
              || name.trimmingCharacters(in: .whitespaces).isEmpty
              || referenceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding()
      }
      .navigationTitle("添加音色")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("取消") {
            recorder.stop()
            player.stop()
            dismiss()
          }
        }
      }
      .fileImporter(
        isPresented: $importing,
        allowedContentTypes: [.audio],
        allowsMultipleSelection: false
      ) { result in
        switch result {
        case .success(let urls):
          guard let url = urls.first else { return }
          do {
            let converted = try AudioConvert.convertToWav24k(source: url)
            pendingWav = converted.url
            pendingDuration = converted.duration
          } catch {
            errorText = error.localizedDescription
          }
        case .failure(let error):
          errorText = error.localizedDescription
        }
      }
      .alert("出错了", isPresented: .constant(errorText != nil)) {
        Button("好") { errorText = nil }
      } message: {
        Text(errorText ?? "")
      }
    }
  }

  private func startRecording() {
    Task {
      let granted = await recorder.requestPermission()
      guard granted else {
        errorText = "没有麦克风权限。到「设置 → 隐私与安全性 → 麦克风」里打开音色克隆器。"
        return
      }
      do {
        try recorder.start()
      } catch {
        errorText = error.localizedDescription
      }
    }
  }

  private func transcribe() {
    guard let pendingWav else { return }
    transcribing = true
    Task {
      let granted = await Transcriber.requestAuthorization()
      guard granted else {
        transcribing = false
        errorText = "没有语音识别权限，请手填参考文本。"
        return
      }
      do {
        let text = try await Transcriber.transcribe(url: pendingWav)
        referenceText = text
      } catch {
        errorText = "识别失败：\(error.localizedDescription) 请手填参考文本。"
      }
      transcribing = false
    }
  }

  private func save() {
    guard let pendingWav else { return }
    do {
      _ = try store.addVoice(
        name: name.trimmingCharacters(in: .whitespaces),
        referenceText: referenceText.trimmingCharacters(in: .whitespacesAndNewlines),
        sourceWav: pendingWav,
        duration: pendingDuration)
      player.stop()
      dismiss()
    } catch {
      errorText = error.localizedDescription
    }
  }
}

// MARK: - 历史

struct HistoryView: View {
  @EnvironmentObject var store: AppStore
  @EnvironmentObject var player: Player

  var body: some View {
    NavigationStack {
      Group {
        if store.history.isEmpty {
          VStack(spacing: 12) {
            Image(systemName: "clock")
              .font(.largeTitle)
              .foregroundColor(.secondary)
            Text("还没有生成记录")
              .font(.headline)
            Text("生成的语音会存在这里，可以回听和导出 WAV。")
              .font(.subheadline)
              .foregroundColor(.secondary)
          }
          .padding()
        } else {
          List {
            ForEach(store.history) { item in
              HStack(spacing: 12) {
                Button {
                  player.toggle(url: store.historyAudioURL(item))
                } label: {
                  Image(
                    systemName: player.playingURL == store.historyAudioURL(item)
                      ? "stop.circle.fill" : "play.circle.fill"
                  )
                  .font(.title2)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 3) {
                  HStack(spacing: 6) {
                    Text(item.voiceName)
                      .font(.caption.weight(.semibold))
                    aiBadge()
                  }
                  Text(item.text)
                    .font(.subheadline)
                    .lineLimit(2)
                  Text(
                    "\(item.createdAt.formatted(date: .abbreviated, time: .shortened)) · \(String(format: "%.1f", item.duration)) 秒"
                  )
                  .font(.caption2)
                  .foregroundColor(.secondary)
                }

                Spacer()

                ShareLink(item: store.historyAudioURL(item)) {
                  Image(systemName: "square.and.arrow.up")
                }
              }
              .padding(.vertical, 4)
            }
            .onDelete { offsets in
              for index in offsets {
                player.stop()
                store.deleteHistory(store.history[index])
              }
            }
          }
        }
      }
      .navigationTitle("历史")
    }
  }
}

// MARK: - 关于

struct AboutView: View {
  @EnvironmentObject var store: AppStore
  @State private var modelStatus = TtsEngine.modelStatus()

  var body: some View {
    NavigationStack {
      List {
        Section("版本") {
          LabeledContent("音色克隆器", value: "1.0.0 (1)")
          LabeledContent("运行方式", value: "本机离线生成")
        }

        Section("模型") {
          if modelStatus.isReady {
            LabeledContent("ZipVoice-Distill int8", value: "已就绪 · \(modelStatus.sizeText)")
          } else {
            LabeledContent("模型状态", value: "不完整")
            Text("缺少：\(modelStatus.missing.joined(separator: "、"))")
              .font(.caption)
              .foregroundColor(.secondary)
          }
          Text("模型随 App 打包，首次生成时加载。生成速度取决于设备，属预估，实际以真机为准。")
            .font(.caption)
            .foregroundColor(.secondary)
        }

        Section("隐私") {
          Text("录音、导入的音频、文案和生成的语音全部只保存在这台设备上，不上传任何服务器，也不需要账号。删除音色或历史记录会同时删掉对应音频文件。")
            .font(.subheadline)
          Text("语音识别转写优先使用本机端侧识别。")
            .font(.subheadline)
        }

        Section("使用约定") {
          Text("只克隆你本人或已获明确授权的声音，不要冒充他人。所有生成音频标注「AI 生成」，分享时请保留说明。")
            .font(.subheadline)
          Button("重新查看授权确认", role: .destructive) {
            store.consented = false
          }
        }

        Section("开源与许可") {
          Text("推理引擎 sherpa-onnx（Apache-2.0），含 ONNX Runtime（MIT）。")
            .font(.caption)
          Text("音色模型 ZipVoice-Distill（代码 Apache-2.0；预训练权重 CC-BY-NC 非商用，训练数据 Emilia，CC BY-NC 4.0）。声码器 Vocos（MIT）。")
            .font(.caption)
          Text("本 App 为个人内测版本，不作商业用途。")
            .font(.caption)
        }
      }
      .navigationTitle("关于")
      .onAppear { modelStatus = TtsEngine.modelStatus() }
    }
  }
}
