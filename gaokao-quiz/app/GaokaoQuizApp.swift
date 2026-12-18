import SwiftUI

@main
struct GaokaoQuizApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup {
            // 系统原生 TabView / NavigationStack；材质只用系统 .ultraThinMaterial 单层，
            // iOS 26 上系统底栏自动呈液态玻璃，不手搭衬底/描边/阴影双层效果。
            TabView {
                NavigationStack { HomeView() }
                    .tabItem { Label("首页", systemImage: "house") }
                NavigationStack { PracticeView() }
                    .tabItem { Label("刷题", systemImage: "pencil.and.list.clipboard") }
                NavigationStack { KnowledgeView() }
                    .tabItem { Label("知识点", systemImage: "list.bullet.indent") }
                NavigationStack { FormulaHandbookView() }
                    .tabItem { Label("公式", systemImage: "function") }
                NavigationStack { MineView() }
                    .tabItem { Label("我的", systemImage: "person.crop.circle") }
            }
            .environmentObject(store)
        }
    }
}
