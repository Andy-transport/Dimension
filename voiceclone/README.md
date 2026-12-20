# 音色克隆器 VoiceClone（iOS 离线版，第一阶段）

iPhone 本机离线音色克隆：录制/导入本人或已授权声音（5–15 秒），输入文案生成语音，播放/导出 WAV。录音、文案、生成音频全部只存本机，不上传、不需要账号。

- Bundle ID：`com.andytransport.voiceclone`（暂定）
- 显示名：音色克隆器（暂定）
- 版本：1.0.0 (1)，iOS 16+，iPhone 为主、iPad 可用
- 引擎：ZipVoice-Distill int8（中英零样本克隆）+ sherpa-onnx v2.0.4 iOS 静态 xcframework + ONNX Runtime 1.28.2
- 定位：**个人内测**。模型权重 CC-BY-NC 非商用，公开发布前必须换权重或取得授权，见 `LICENSE-NOTES.md`。

## 功能

- 首次授权确认（本人/已授权声音）+ AI 生成标识
- 录音（5–15 秒引导、朗读提示句）/ 导入音频（自动转 24kHz 单声道 WAV）
- 参考文本手填 + Apple Speech 本机转写（zh-CN，优先端侧）
- 音色库本机保存/试听/删除
- 输入文案生成（语速 0.8–1.2×）、播放、导出/分享 WAV、历史记录
- 关于页：模型状态、隐私说明、开源许可

## 模型分发

模型随 IPA 打包在 `.app/Model/`（6 个文件，未压缩约 184MB，zip 后约 143MB，整包预估 200MB 内）。
只打包必需文件，**不打包** `espeak-ng-data/`（sherpa-onnx v2.x 已移除 espeak-ng，走 lexicon 路径）和 `test_wavs/`（模型自带测试音频不进 App）。
理由与国内下载源核查见 `MODEL-DISTRIBUTION.md`，本机实测数据见 `MODEL-TEST.md`，样音 `sample-zh.wav`。

## 编译

与途行/高考 App 相同的裸 swiftc + CircleCI 做法（无 Xcode 工程）：

```bash
bash build.sh   # 在 macOS + Xcode 上运行，产出 artifacts/VoiceClone-1.0.0-unsigned.ipa
```

`build.sh` 会按固定版本下载并校验 SHA-256 的 sherpa-onnx / ONNX Runtime xcframework，缺模型时从官方 release 下载，只复制必需模型文件进包，并做验包检查。`.circleci/config.yml` 已备好（xcode 27.3.0）。

第一阶段尚未实际跑 CI 编译：新建 GitHub 仓库和交付方式（TestFlight 还是自签）等用户听完样音后确认。本地已验证：vendor 两个 zip 的 SHA-256 与官方 Package.swift 一致、arm64 静态库含 `SherpaOnnxCreateOfflineTts` 等关键符号、`c-api.h` clang 语法检查通过、全部 Swift 文件语法解析通过、Info.plist/storyboard 解析通过。Swift 类型检查与链接需在云 Mac 上完成，未真机验证。

## 目录

- `app/` SwiftUI 源码（`SherpaOnnx.swift` 为官方 Swift 封装，Apache-2.0，原样引入）
- `icon/` 自绘声波图标
- `models/` 本机实测下载的模型（不进源码仓时由 build.sh 下载）
- `vendor/` sherpa-onnx / ONNX Runtime xcframework zip（build.sh 可重新下载校验）
- `LICENSE-NOTES.md` / `MODEL-TEST.md` / `MODEL-DISTRIBUTION.md` 核查与实测记录
- `sample-zh.wav` 本机 Linux 用模型自带参考音频生成的中文样音

构建分支：VitreaCard voiceclone-build（自签 IPA，模型随包）。
