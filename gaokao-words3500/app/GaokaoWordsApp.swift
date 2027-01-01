import SwiftUI

@main
struct GaokaoWordsApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                NavigationStack { Words3500HomeView() }
                    .tabItem { Label("背词", systemImage: "text.book.closed") }
                NavigationStack { PrintWordsView() }
                    .tabItem { Label("打印单词", systemImage: "printer") }
                NavigationStack { AboutView() }
                    .tabItem { Label("关于", systemImage: "info.circle") }
            }
        }
    }
}

struct AboutView: View {
    @ObservedObject var store = WordsStore.shared

    var body: some View {
        List {
            Section("高考3500词") {
                Text("版本 1.0.0（1）")
                Text("每日计划默认每天 25 个，可在背词页调整；今日队列先排不认识的词，再按词频从高到低补新词。")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Section("词表口径") {
                Text("经典高考3500口径与《普通高中英语课程标准》词汇表并集校订，实际 \(store.words.count) 词，不凑3500。缺音标的词条音标留空，未编造。")
                    .font(.subheadline)
            }
            Section("词频口径（非官方）") {
                Text("名次与出现次数按2024–2026英语真题文本统计，非官方词频、非官方排名。统计范围为本机题库收录的821道英语真题（2024年311道、2025年255道、2026年255道）的材料（去重）、题干与选项，词形变化合并到原形；真题中未出现的词排在后面。排名只作背词先后参考。")
                    .font(.subheadline)
            }
            Section("第三方许可") {
                Text("音标与释义据开源词典 ECDICT 整理。")
                    .font(.subheadline)
                Text(ecdictLicense)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .navigationTitle("关于")
    }

    private var ecdictLicense: String {
        """
        ECDICT — MIT License

        Copyright (c) 2025 Linwei

        Permission is hereby granted, free of charge, to any person obtaining a copy \
        of this software and associated documentation files (the "Software"), to deal \
        in the Software without restriction, including without limitation the rights \
        to use, copy, modify, merge, publish, distribute, sublicense, and/or sell \
        copies of the Software, and to permit persons to whom the Software is \
        furnished to do so, subject to the following conditions:

        The above copyright notice and this permission notice shall be included in all \
        copies or substantial portions of the Software.

        THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR \
        IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, \
        FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE \
        AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER \
        LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, \
        OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE \
        SOFTWARE.
        """
    }
}
