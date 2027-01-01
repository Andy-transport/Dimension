# 高考3500词（独立 App）

- 显示名「高考3500词」，Bundle ID `com.andytransport.gaokao3500words`，版本 1.0.0 (1)，iOS 16+，iPhone+iPad，系统原生 SwiftUI。
- 词表实际 4,222 条（经典高考3500口径与课标词汇表并集校订，不凑3500），按2024–2026英语真题文本统计词频排序，**非官方词频**；统计口径见 `reports/audit-freq.md`，脚本 `tools/count_freq.py`。
- 功能：按词频/字母/收藏/不认识浏览、搜索、翻卡、系统 TTS 发音、认识标记、收藏、复习队列、单词小测、进度统计、每日计划默认每天 25 个、打印单词（今日/全部/收藏/不认识/自定义名次范围，A4 PDF 预览/分享/系统打印，默写模式）。
- 编译：裸 swiftc `bash build.sh`（无 Xcode 工程），未签名 IPA 输出到 `artifacts/`。
- **词表数据 `data/words3500.json` 不进公开仓**；公开构建分支只放代码 + `data/words3500.example.json` 示例词表（CI 以 `ALLOW_EXAMPLE_WORDS=1` 编译），完整词表在本地注入 IPA 后验包。释义源 ECDICT（MIT），许可声明在 App 关于页。
