import SwiftUI

@main
struct VoiceCloneApp: App {
  @StateObject private var store = AppStore()
  @StateObject private var player = Player()

  var body: some Scene {
    WindowGroup {
      Group {
        if store.consented {
          TabView {
            GenerateView()
              .tabItem { Label("生成", systemImage: "waveform") }
            VoicesView()
              .tabItem { Label("音色库", systemImage: "person.wave.2") }
            HistoryView()
              .tabItem { Label("历史", systemImage: "clock") }
            AboutView()
              .tabItem { Label("关于", systemImage: "info.circle") }
          }
        } else {
          ConsentView()
        }
      }
      .environmentObject(store)
      .environmentObject(player)
    }
  }
}
