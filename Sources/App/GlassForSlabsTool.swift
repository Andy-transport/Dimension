// SPDX-License-Identifier: GPL-3.0-only
//
//  GlassForSlabsTool.swift
//  直板也要玻璃（GlassForSlabs v2.1.1，VincentGan260，GPL-3.0）融入
//  Dimension：按应用单独/批量开关液态玻璃、状态检查与还原。
//  数据层为上游 ZB*Store（Sources/GlassForSlabs），沙盒访问复用
//  Dimension 现有 hotd0g / worse_query 通道（ZBDimensionBridge）。
//  备份就地存于本 App 沙盒 Documents/Backups，卸载前必须先还原。
//

import SwiftUI

// MARK: - 模块定义（与上游 Models.swift 清单一致）

private enum ZBModuleKind: String, Hashable {
    case qq, wechat, wecom, x, jd, weibo, taobao, bili, dp, xhs, tiktok
}

private enum ZBAction {
    case inspect, enable, disable, restore
    var title: String {
        switch self {
        case .inspect: return "检查状态"
        case .enable: return "开启"
        case .disable: return "关闭"
        case .restore: return "还原"
        }
    }
}

private struct ZBModule: Identifiable, Hashable {
    let id: String
    let kind: ZBModuleKind
    let title: String
    let subtitle: String
    let detail: String
    let symbol: String
    let notes: [String]
    var bundleID: String? = nil
    /// 是否支持「关闭但不还原」兜底（与上游 supportsDisable 一致）。
    var supportsDisable: Bool = true

    static let all: [ZBModule] = [
        ZBModule(id: "qq", kind: .qq, title: "QQ",
                 subtitle: "按 QQ 号写入偏好 · 兼容旧版 MMKV",
                 detail: "按 QQ 号改写偏好 plist 的 qq_liquid_glass_enabled_<uin>（QQ 9.3.95 的 NSUserDefaults 开关），并兼容双写旧版 MMKV 键；首次操作保存原始状态，还原时按账号恢复。",
                 symbol: "bubble.left.and.bubble.right.fill",
                 notes: ["偏好文件：Library/Preferences/com.tencent.mqq.plist",
                         "开关键：qq_liquid_glass_enabled_<uin>（NSUserDefaults 布尔值）",
                         "兼容键：Documents/mmkv/<uin>_mmkv.UnitedConfig.storage 的 qq_liquid_glass_enabled_key_switch",
                         "QQ 9.3.95 需 iOS 27 及以上、非 SE 机型；请先完全退出 QQ 再操作。"]),
        ZBModule(id: "wechat", kind: .wechat, title: "微信",
                 subtitle: "按账号缓存开启 · Duo 搜索样式",
                 detail: "整合 WCLab 的微信实验缓存引擎，写入 clicfg_ios26_redesign_enabled（液态玻璃界面）；首次操作保存原始状态快照，关闭时解锁并还原。",
                 symbol: "message.fill",
                 notes: ["数据位置：Library/Caches/<账号哈希>/mmexpt（exptappkey.cache / exptappitem.cache）",
                         "实验键：clicfg_ios26_redesign_enabled（液态玻璃界面）",
                         "写入后锁定缓存防微信回写；关闭时解锁并还原原始值",
                         "请先完全退出微信（上滑结束进程）后再操作。"]),
        ZBModule(id: "wecom", kind: .wecom, title: "企业微信",
                 subtitle: "关闭旧外观回退 · 原生 Solarium 玻璃",
                 detail: "企业微信 5.0.16 以 SDK 27 编译，系统默认渲染 Liquid Glass，但内置兼容逻辑会在非折叠屏启动时强制回退旧外观。本模块在 MemoryMappedKV 末尾追加 WWKLegacyUIKitAppearanceForceEnabled = -1（关闭旧外观回退）并同步重算 CRC；首次写入前自动备份原始配置，关闭/还原时只追加关闭值，保留企业微信后来追加的其他条目。",
                 symbol: "briefcase.fill",
                 notes: ["目标文件：Documents/MMappedKV/mmkv.default 与 mmkv.default.crc",
                         "开关键：WWKLegacyUIKitAppearanceForceEnabled（-1 开启 / 1 强制回退 / 缺失跟随设备）",
                         "备份位置：本 App Documents/Backups/WeCom/state.plist；请先完全退出企业微信再操作。"]),
        ZBModule(id: "x", kind: .x, title: "X",
                 subtitle: "12.52 灰度 override · 启动重算门控",
                 detail: "按 X 12.52 的 TFSFeatureSwitches 读取链，改写归档中的 overrideConfig.values.ios_liquid_glass_redesign_enabled = true；仅开启主开关，不启用子开关。每个 X 账号独立判断。",
                 symbol: "xmark",
                 notes: ["数据位置：Documents/com.twitter.TFSFeatureSwitches.config",
                         "操作前请先完全退出 X，写入后重新打开生效。"]),
        ZBModule(id: "jd", kind: .jd, title: "京东",
                 subtitle: "主题 + 灰度 + 偏好导航 · 锁定灰度文件",
                 detail: "按京东 16.2.50 的玻璃判定同时写入三处配置：主题缓存导航字段、灰度文件 GlassEffectAdapter.Switch.enable 与 JDTabBar.AINavStartVersion.value、偏好中的导航字典。开启时只对灰度文件及其目录标记不可变，避免京东下次启动写回。",
                 symbol: "cart.fill",
                 notes: ["主题文件：Library/Caches/JDUCTheme/JDThemeAssistant_currentCustomThemeInfo.plist",
                         "灰度文件：Library/Caches/JDMobileConfig/JDMobileConfigFile.plist",
                         "偏好文件：Library/Preferences/com.360buy.jdmobile.plist",
                         "关闭写入关闭值；还原恢复首次保存的原始字段，保留其他配置的后续变化",
                         "请先完全退出京东再操作，写入后重新打开生效。"]),
        ZBModule(id: "weibo", kind: .weibo, title: "微博",
                 subtitle: "WBAB2 实验表 · 账号优先双字典",
                 detail: "按微博 16.12.1（WBAB2 SDK）实际读取路径改写实验配置：把 p_current_liquidGlass_tab_enable 写成 \"true\"、feature_use_liquidGlass_tab_disable 写成 \"false\"，并清理版本字典里的同键。首次操作保存逐文件快照，写入后冻结缓存文件。",
                 symbol: "text.bubble.fill",
                 notes: ["生效配置：登录后只读 <uid>_WBAB2Configuration.plist；未登录读 WBAB2GlobalConfiguration.plist",
                         "适配微博 16.12.1（WBAB2 SDK）；实验键与 AB 文件布局来自 WBDuoGlass（GPL-3.0）。"]),
        ZBModule(id: "taobao", kind: .taobao, title: "淘宝",
                 subtitle: "改用系统的液态玻璃底栏",
                 detail: "改写 Documents/orange_storage 下的 TBUIKitConfig 与 launch 缓存：开启时把 DeprecatedSystemTabV2、enableIPadCustomTabBar、enableFoldableCustomTabBar 写成字符串 \"false\"，其余三个键写成 \"true\"；关闭时写入对应的默认值。不区分登录账号。",
                 symbol: "bag.fill",
                 notes: ["配置位置：Documents/orange_storage/orange_config_<a>_<b>_TBUIKitConfig.json",
                         "请先完全退出淘宝再操作；首次写入前完整备份到 Documents/Backups/Taobao/manifest.plist。"]),
        ZBModule(id: "bili", kind: .bili, title: "哔哩哔哩",
                 subtitle: "国内版 · 自适应布局底栏",
                 detail: "改写 dd_core_data.plist 的 dd.adaptive_layout.enabled，并把当前机型写入 adaptive_layout.ios_models；写入前校验结构，失败自动回滚。国内版与国际版各自独立。",
                 symbol: "play.tv.fill",
                 notes: ["包名：tv.danmaku.bilianime（国内版）",
                         "目标文件：Library/Preferences/dd_core_data.plist",
                         "备份文件：Library/Preferences/dd_core_data.glassbackup.plist",
                         "开启后请完全退出哔哩哔哩再重新打开。"],
                 bundleID: "tv.danmaku.bilianime", supportsDisable: false),
        ZBModule(id: "biliIntl", kind: .bili, title: "bilibili",
                 subtitle: "国际版 · 自适应布局底栏",
                 detail: "改写 dd_core_data.plist 的 dd.adaptive_layout.enabled，并把当前机型写入 adaptive_layout.ios_models；写入前校验结构，失败自动回滚。与国内版配置互相独立。",
                 symbol: "globe.americas.fill",
                 notes: ["包名：com.bilibili.inter（国际版 6.10.1）",
                         "目标文件：Library/Preferences/dd_core_data.plist",
                         "备份文件：Library/Preferences/dd_core_data.glassbackup.plist",
                         "开启后请完全退出 bilibili 再重新打开。"],
                 bundleID: "com.bilibili.inter", supportsDisable: false),
        ZBModule(id: "dp", kind: .dp, title: "大众点评",
                 subtitle: "Halo 配置补丁",
                 detail: "定位 dp_halo_config_storage 下的 Halo_cip_key_newparam，把 enable_home_liquid_tabbar 的布尔值从 false 改为 true；写入前备份原文件并冻结目标。",
                 symbol: "fork.knife",
                 notes: ["备份位置：Documents/Backups/DP/Halo_backup_original.bplist",
                         "补丁后文件会被标记为不可改（UF_IMMUTABLE），还原时会自动解冻。",
                         "请先完全退出大众点评后再操作。"],
                 supportsDisable: false),
        ZBModule(id: "xhs", kind: .xhs, title: "小红书",
                 subtitle: "全局版 / 直板优化版",
                 detail: "同时写入 representation JSON 与 MMKV v3：打开已识别的玻璃开关，并把机型写入折叠机型数组 ios_device_foldable_arr。全局版打开全部开关，直板优化版关闭笔记 / 搜索 / 视频等 Duo 布局开关。建议开启前打开飞行模式或断网，写入后先断网启动小红书确认玻璃出现，再恢复网络。",
                 symbol: "book.fill",
                 notes: ["配置 JSON：Documents/XYStorageCoreRoot/Infra/storage.infra.configCenter/Files/storage.infra.configCenter.representation",
                         "不锁定配置文件（锁定会导致小红书无法读写 MMKV、玻璃失效）。",
                         "建议开启前先打开飞行模式或断开网络；小红书升级后请先打开一次新版并完全退出再写入。",
                         "请先完全退出小红书再写入，再重新打开。"]),
        ZBModule(id: "tiktok", kind: .tiktok, title: "TikTok",
                 subtitle: "仅只读检查 · 当前不写入",
                 detail: "按 TikTok 48.2.0（com.zhiliaoapp.musically）二进制中 TTKTabBarLiquidGlassConfig / TUXLiquidGlass 读取的设置键进行只读检查。当前版本暂不写入 TikTok 配置、不复制样本，也不会改动任何目标文件；如需清理旧版本留下的备份，可执行还原。",
                 symbol: "music.note",
                 notes: ["包名：com.zhiliaoapp.musically（TikTok 国际版 48.2.0）",
                         "底栏主开关：ttk_tabbar_liquid_glass_enabled",
                         "当前版本仅只读检查，不写入任何文件。"],
                 supportsDisable: false),
    ]
}

// MARK: - 状态与分发（映射与上游 ISBBuiltinModules 逐条一致）

private struct ZBOutcome: Equatable {
    let ok: Bool
    let message: String
    let date: Date
}

@MainActor
private final class ZBGlassState: ObservableObject {
    @Published var outcomes: [String: ZBOutcome] = [:]
    @Published var logs: [String: String] = [:]
    @Published var running: Set<String> = []
    @Published var enabledStates: [String: Bool] = [:]
    @Published var batchRunning = false
    @Published var probeText: String?
    @Published var probing = false

    private var didStartup = false

    init() {
        for module in ZBModule.all {
            enabledStates[module.id] = UserDefaults.standard.bool(forKey: "ZBEnabled_\(module.id)")
        }
    }

    /// 首次进入页面时后台跑上游启动维护：旧备份迁移、解除小红书旧锁定。
    func startupIfNeeded() {
        guard !didStartup else { return }
        didStartup = true
        DispatchQueue.global(qos: .utility).async {
            ZBMigrateLegacyBackups()
            ZBXHSStore.unlockLegacyLocks()
        }
    }

    func isRunning(_ module: ZBModule) -> Bool { running.contains(module.id) }
    func isEnabled(_ module: ZBModule) -> Bool { enabledStates[module.id] ?? false }

    private nonisolated static func perform(_ module: ZBModule, action: ZBAction, option: Int) -> ZBResult {
        let log = NSMutableString()
        switch module.kind {
        case .qq:
            switch action {
            case .inspect: return ZBQQStore.inspect(withLog: log)
            case .enable: return ZBQQStore.setEnabled(true, log: log)
            case .disable: return ZBQQStore.setEnabled(false, log: log)
            case .restore: return ZBQQStore.restoreLog(log)
            }
        case .wechat:
            switch action {
            case .inspect: return ZBWeChatStore.inspect(withLog: log)
            case .enable: return ZBWeChatStore.setEnabled(true, log: log)
            case .disable: return ZBWeChatStore.setEnabled(false, log: log)
            case .restore: return ZBWeChatStore.restoreLog(log)
            }
        case .wecom:
            switch action {
            case .inspect: return ZBWeComStore.inspect(withLog: log)
            case .enable: return ZBWeComStore.setEnabled(true, log: log)
            case .disable: return ZBWeComStore.setEnabled(false, log: log)
            case .restore: return ZBWeComStore.restoreLog(log)
            }
        case .x:
            switch action {
            case .inspect: return ZBXStore.inspect(withLog: log)
            case .enable: return ZBXStore.setEnabled(true, log: log)
            case .disable: return ZBXStore.setEnabled(false, log: log)
            case .restore: return ZBXStore.restoreLog(log)
            }
        case .jd:
            switch action {
            case .inspect: return ZBJDStore.inspect(withLog: log)
            case .enable: return ZBJDStore.setEnabled(true, log: log)
            case .disable: return ZBJDStore.setEnabled(false, log: log)
            case .restore: return ZBJDStore.restoreLog(log)
            }
        case .weibo:
            switch action {
            case .inspect: return ZBWeiboStore.inspect(withLog: log)
            case .enable: return ZBWeiboStore.setEnabled(true, log: log)
            case .disable: return ZBWeiboStore.setEnabled(false, log: log)
            case .restore: return ZBWeiboStore.restoreLog(log)
            }
        case .taobao:
            switch action {
            case .inspect: return ZBTaobaoStore.inspect(withLog: log)
            case .enable: return ZBTaobaoStore.setEnabled(true, log: log)
            case .disable: return ZBTaobaoStore.setEnabled(false, log: log)
            case .restore: return ZBTaobaoStore.restoreLog(log)
            }
        case .bili:
            guard let bundle = module.bundleID, !bundle.isEmpty else {
                return ZBRes(false, "哔哩哔哩模块缺少包名配置，未执行操作", "未配置 bundleID", nil)
            }
            switch action {
            case .inspect: return ZBBiliStore.inspectBundle(bundle, log: log)
            case .enable: return ZBBiliStore.performBundle(bundle, restore: false, log: log)
            case .disable, .restore: return ZBBiliStore.performBundle(bundle, restore: true, log: log)
            }
        case .dp:
            switch action {
            case .inspect: return ZBDPStore.inspectLog(log)
            case .enable: return ZBDPStore.applyLog(log)
            case .disable, .restore: return ZBDPStore.restoreLog(log)
            }
        case .xhs:
            switch action {
            case .inspect: return ZBXHSStore.inspect(withLog: log)
            case .enable: return ZBXHSStore.applyMode(option, log: log)
            case .disable: return ZBXHSStore.disableLog(log)
            case .restore: return ZBXHSStore.restoreLog(log)
            }
        case .tiktok:
            switch action {
            case .inspect: return ZBTikTokStore.inspect(withLog: log)
            case .enable:
                return ZBRes(false, "TikTok 液态玻璃暂不生效，本次未写入任何文件",
                             "已跳过 TikTok 写入（当前版本暂不生效）", ["enabled": false])
            case .disable, .restore: return ZBTikTokStore.restoreLog(log)
            }
        }
    }

    func run(_ module: ZBModule, action: ZBAction, option: Int = 0,
             completion: ((Bool) -> Void)? = nil) {
        guard !running.contains(module.id) else { completion?(false); return }
        running.insert(module.id)
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Self.perform(module, action: action, option: option)
            let outcome = ZBOutcome(ok: result.ok, message: result.message, date: Date())
            let logText = result.log
            let enabledInfo = (result.info["enabled"] as? NSNumber)?.boolValue
            DispatchQueue.main.async {
                self.outcomes[module.id] = outcome
                self.logs[module.id] = logText
                if let enabledInfo, result.ok {
                    self.enabledStates[module.id] = enabledInfo
                    UserDefaults.standard.set(enabledInfo, forKey: "ZBEnabled_\(module.id)")
                }
                self.running.remove(module.id)
                UINotificationFeedbackGenerator().notificationOccurred(result.ok ? .success : .error)
                completion?(result.ok)
            }
        }
    }

    /// 开关：打开 → 开启；关闭 → 优先还原原始备份，无备份时退回关闭写入。
    func setToggle(_ module: ZBModule, on: Bool, option: Int,
                   completion: @escaping (Bool) -> Void) {
        guard !running.contains(module.id) else { completion(false); return }
        if on {
            run(module, action: .enable, option: option) { ok in
                if ok {
                    self.enabledStates[module.id] = true
                    UserDefaults.standard.set(true, forKey: "ZBEnabled_\(module.id)")
                }
                completion(ok)
            }
            return
        }
        run(module, action: .restore, option: option) { ok in
            if ok {
                self.enabledStates[module.id] = false
                UserDefaults.standard.set(false, forKey: "ZBEnabled_\(module.id)")
                completion(true)
                return
            }
            guard module.supportsDisable else { completion(false); return }
            self.run(module, action: .disable, option: option) { ok2 in
                if ok2 {
                    self.enabledStates[module.id] = false
                    UserDefaults.standard.set(false, forKey: "ZBEnabled_\(module.id)")
                }
                completion(ok2)
            }
        }
    }

    // MARK: 批量（顺序执行，单个失败不中断；TikTok 不参与）

    func setToggleBatch(on: Bool) {
        guard !batchRunning else { return }
        let queue = ZBModule.all.filter { $0.kind != .tiktok && !running.contains($0.id) }
        guard !queue.isEmpty else { return }
        batchRunning = true
        runBatchStep(queue, index: 0, on: on)
    }

    private func runBatchStep(_ queue: [ZBModule], index: Int, on: Bool) {
        guard index < queue.count else { batchRunning = false; return }
        let module = queue[index]
        guard !running.contains(module.id) else {
            runBatchStep(queue, index: index + 1, on: on)
            return
        }
        // 批量模式与详情页默认值一致：小红书用直板优化版（1）。
        let option = module.kind == .xhs ? 1 : 0
        setToggle(module, on: on, option: option) { _ in
            self.runBatchStep(queue, index: index + 1, on: on)
        }
    }

    func probe() {
        guard !probing else { return }
        probing = true
        DispatchQueue.global(qos: .userInitiated).async {
            let status = ZBBackend.shared().probeSandboxStatus()
            let ok = (status["ok"] as? NSNumber)?.boolValue ?? false
            let route = status["route"] as? String ?? "?"
            let detail = status["detail"] as? String ?? ""
            DispatchQueue.main.async {
                self.probeText = (ok ? "通道可用" : "通道不可用") + "（\(route)）" + (detail.isEmpty ? "" : "：\(detail)")
                self.probing = false
            }
        }
    }
}

// MARK: - 列表页

struct GlassForSlabsTool: View {
    @StateObject private var state = ZBGlassState()
    @AppStorage("ZBPreferWorseQuery") private var preferWorseQuery = false
    @State private var confirmBatchOn = false
    @State private var confirmBatchOff = false

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Label("使用前必读", systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(.orange)
                    Text("本工具通过沙盒逃逸改写各应用自己容器内的配置文件（灰度/实验开关），不是系统设置。操作前请先完全退出目标应用；首次写入会自动备份原始配置到本 App 沙盒 Documents/Backups，关闭开关优先还原备份。卸载 Dimension 前必须先逐个还原，否则备份会随 App 一起删除、无法恢复。建议先拿淘宝、京东试能开能还原，再碰微信。TikTok 当前仅只读检查，暂不生效。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)
                .eyeCareRow()
            }

            Section("批量操作") {
                Button {
                    confirmBatchOn = true
                } label: {
                    Label("全部开启（不含 TikTok）", systemImage: "square.grid.2x2.fill")
                }
                .disabled(state.batchRunning || !state.running.isEmpty)
                .eyeCareRow()
                Button(role: .destructive) {
                    confirmBatchOff = true
                } label: {
                    Label("全部关闭并还原", systemImage: "arrow.uturn.backward.square.fill")
                }
                .disabled(state.batchRunning || !state.running.isEmpty)
                .eyeCareRow()
                if state.batchRunning {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("批量操作进行中，逐个应用顺序执行…")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .eyeCareRow()
                }
            }

            Section("应用") {
                ForEach(ZBModule.all) { module in
                    NavigationLink {
                        ZBModuleDetailView(module: module)
                            .environmentObject(state)
                    } label: {
                        ZBModuleRow(module: module,
                                    enabled: state.isEnabled(module),
                                    running: state.isRunning(module))
                    }
                    .eyeCareRow()
                }
            }

            Section("通道") {
                Button {
                    state.probe()
                } label: {
                    HStack {
                        Label("检查沙盒通道状态", systemImage: "antenna.radiowaves.left.and.right")
                        Spacer()
                        if state.probing { ProgressView() }
                    }
                }
                .disabled(state.probing)
                .eyeCareRow()
                if let probeText = state.probeText {
                    Text(probeText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .eyeCareRow()
                }
                Toggle("只用 worse_query（降级）", isOn: $preferWorseQuery)
                    .eyeCareRow()
                Text("默认 hotd0g 优先、worse_query 回退，与 Dimension 其他工具共用同一通道。降级只在 hotd0g 不可用时尝试；切换后会清空授权缓存。worse_query 需要签名带可用 App Group，iOS 27.3 beta 2 起可能已被系统修补。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()
            }

            Section {
                Text("超级玻璃（GlassForSlabs v2.1.1）作者 VincentGan260，GPL-3.0。微信模块整合 WCLab 实验缓存引擎，微博模块复用 WBDuoGlass 实验键。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .eyeCareRow()
            }
        }
        .navigationTitle("超级玻璃")
        .eyeCareList()
        .onAppear { state.startupIfNeeded() }
        .onChange(of: preferWorseQuery) { _ in
            DispatchQueue.global(qos: .utility).async {
                ZBBackend.shared().resetGrantCache()
            }
        }
        .confirmationDialog("全部开启液态玻璃？", isPresented: $confirmBatchOn, titleVisibility: .visible) {
            Button("全部开启") { state.setToggleBatch(on: true) }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将逐个改写各应用容器内的配置文件（TikTok 除外）。请先完全退出这些应用；首次写入会自动备份，可随时全部关闭还原。")
        }
        .confirmationDialog("全部关闭并还原？", isPresented: $confirmBatchOff, titleVisibility: .visible) {
            Button("全部关闭并还原", role: .destructive) { state.setToggleBatch(on: false) }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将逐个还原各应用的原始配置（无备份时写入关闭值）。请先完全退出这些应用。")
        }
    }
}

private extension ZBModule {
    var brandColor: Color {
        switch kind {
        case .qq: return Color(red: 0.07, green: 0.64, blue: 0.96)
        case .wechat: return Color(red: 0.03, green: 0.76, blue: 0.38)
        case .wecom: return Color(red: 0.15, green: 0.45, blue: 0.95)
        case .x: return .black
        case .jd: return Color(red: 0.89, green: 0.09, blue: 0.13)
        case .weibo: return Color(red: 0.92, green: 0.15, blue: 0.13)
        case .taobao: return Color(red: 1.0, green: 0.42, blue: 0.0)
        case .bili: return Color(red: 0.98, green: 0.45, blue: 0.65)
        case .dp: return Color(red: 1.0, green: 0.55, blue: 0.0)
        case .xhs: return Color(red: 1.0, green: 0.14, blue: 0.25)
        case .tiktok: return .black
        }
    }
}

private struct ZBModuleRow: View {
    let module: ZBModule
    let enabled: Bool
    let running: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: module.symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(module.kind == .x || module.kind == .tiktok ? .white : module.brandColor)
                .frame(width: 40, height: 40)
                .facetGlassSurface(cornerRadius: 11, tint: module.brandColor.opacity(module.kind == .x || module.kind == .tiktok ? 0.85 : 0.18))
            VStack(alignment: .leading, spacing: 2) {
                Text(module.title).font(.body)
                Text(module.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if running {
                ProgressView()
            } else if module.kind == .tiktok {
                Text("暂不生效")
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else {
                Text(enabled ? "已开启" : "未开启")
                    .font(.caption)
                    .foregroundStyle(enabled ? .green : .secondary)
            }
        }
        .padding(.vertical, 3)
    }
}

// MARK: - 详情页

private struct ZBModuleDetailView: View {
    @EnvironmentObject private var state: ZBGlassState
    let module: ZBModule
    @State private var xhsMode = 1
    @State private var showLog = false
    @State private var confirmRestore = false

    private var running: Bool { state.isRunning(module) }
    private var isOn: Bool { state.isEnabled(module) }
    private var outcome: ZBOutcome? { state.outcomes[module.id] }
    private var logText: String { state.logs[module.id] ?? "" }

    var body: some View {
        List {
            if module.kind == .tiktok {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("暂时不生效", systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(.orange)
                        Text("TikTok 的液态玻璃写入暂未启用；当前仅保留只读检查入口，不会写入或复制任何文件。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                    .eyeCareRow()
                }
            }
            if module.kind == .xhs {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("开启前必须断网并退出小红书", systemImage: "airplane.circle.fill")
                            .font(.subheadline.bold())
                            .foregroundStyle(.orange)
                        Text("1. 从后台彻底划掉小红书\n2. 打开飞行模式（或关闭 Wi‑Fi 与蜂窝数据）\n3. 回到本页开启\n4. 保持断网打开小红书，确认玻璃出现后再恢复网络")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 2)
                    .eyeCareRow()
                }
            }

            Section {
                Text("请先完全退出\(module.title)，设置后再重新打开。")
                    .font(.subheadline)
                    .eyeCareRow()
                if module.kind == .xhs {
                    Picker(isOn ? "下次开启模式" : "开启模式", selection: $xhsMode) {
                        Text("直板优化版（推荐）").tag(1)
                        Text("全局版").tag(0)
                    }
                    .eyeCareRow()
                    Text(xhsMode == 1
                         ? "直板优化版保留首页、底栏、消息、我的和直播的玻璃效果，笔记、搜索和视频使用直板布局。"
                         : "全局版开启所有已识别的玻璃效果。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .eyeCareRow()
                }
                Toggle("液态玻璃", isOn: Binding(
                    get: { isOn },
                    set: { newValue in setSwitch(newValue) }
                ))
                .disabled(running || state.batchRunning || module.kind == .tiktok)
                .eyeCareRow()
                if running {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("操作中…")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .eyeCareRow()
                }
            }

            Section("操作") {
                Button {
                    state.run(module, action: .inspect)
                } label: {
                    Label("检查当前状态", systemImage: "magnifyingglass")
                }
                .disabled(running || state.batchRunning)
                .eyeCareRow()
                Button(role: .destructive) {
                    confirmRestore = true
                } label: {
                    Label("还原原始配置", systemImage: "arrow.uturn.backward")
                }
                .disabled(running || state.batchRunning)
                .eyeCareRow()
                if !logText.isEmpty {
                    Button {
                        showLog = true
                    } label: {
                        Label("查看操作日志", systemImage: "doc.text")
                    }
                    .eyeCareRow()
                }
            }

            if let outcome {
                Section("最近结果") {
                    Label(outcome.message,
                          systemImage: outcome.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(outcome.ok ? .green : .red)
                        .font(.subheadline)
                        .eyeCareRow()
                }
            }

            Section("说明") {
                Text(module.detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .eyeCareRow()
                ForEach(module.notes, id: \.self) { note in
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .eyeCareRow()
                }
                Text("备份就地存于 Dimension 沙盒 Documents/Backups；卸载 Dimension 前请先还原，备份会随 App 删除。")
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .eyeCareRow()
            }
        }
        .navigationTitle(module.title)
        .eyeCareList()
        .confirmationDialog("还原\(module.title)原始配置？", isPresented: $confirmRestore,
                            titleVisibility: .visible) {
            Button("还原", role: .destructive) {
                state.setToggle(module, on: false, option: 0) { _ in }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("优先恢复首次写入前备份的原始配置；请先完全退出\(module.title)。")
        }
        .sheet(isPresented: $showLog) {
            NavigationStack {
                ScrollView {
                    Text(logText.isEmpty ? "暂无日志" : logText)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .textSelection(.enabled)
                }
                .navigationTitle("\(module.title)日志")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { showLog = false }
                    }
                }
            }
        }
    }

    private func setSwitch(_ on: Bool) {
        let option = module.kind == .xhs && on ? xhsMode : 0
        state.setToggle(module, on: on, option: option) { _ in }
    }
}
