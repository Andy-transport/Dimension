# 途行实时 RouteX Live

连 12306 的独立 iOS App（与离线版「途行 RouteX」共存，Bundle ID 不同）。

- 中文名：途行实时；英文名：RouteX Live
- Bundle ID：`com.andytransport.tuxinglive`；版本 1.0.2 (3)
- 车次：手动点「查询车次」才连 12306 查实时余票（leftTicket，先取 cookie，跟随 `c_url` 换接口名，已试接口不重排）；不登录、不售票、不碰验证码、不自动轮询/定时刷新。日期限今天起 15 天内（Asia/Shanghai）。
- 混合兜底：离线时刻表先出/保留；实时成功给匹配车次标席别余票与可购状态，实时独有车次也显示，并显示查询时间；实时失败或返回空时保留离线列表并横幅提示「实时查询无返回，以下为离线时刻，余票未知」，绝不空白。
- 详情：席别余票；票价点开详情时再查 queryTicketPrice，失败静默显示以 12306 为准。列车类型与交路入口保留（交路联网，界面不出现来源站名）。
- 界面：大幅削减玻璃（1.0.1），只保留底栏系统原生玻璃、查询等主按钮 `.glassProminent`、交换按钮与筛选/收藏胶囊小控件玻璃；查询卡/出发到达行/日期行/站名列表行/实时横幅/车次卡/席别标签/详情与交路卡片/交路图底图/关于页行全部系统实色（浅色白底、深色深灰，`secondarySystemGroupedBackground` 等），不用 ultraThinMaterial。无 WebView/内嵌浏览器、无外链跳转入口。
- 离线包：`app/trains.json.gz.b64`（feed 20261219，12,207 趟 / 3,286 站，2026-12-04 至 2027-03-10；wensimehrp/chinese-railway-gtfs，CC BY 4.0）。
- 源码：`app/`（SwiftUI 原生，裸 swiftc 构建，见 `build.sh`）；图标为用户高铁车头图（`icon/*.b64`）。
- 编译：借 Andy-transport/VitreaCard 的 `tuxing-live-build` 分支 CircleCI（`.circleci/config.yml`，Xcode 27.3），产物未签名 IPA `TuxingLive-1.0.2-unsigned.ipa`。

未实测项见 `BUILD-RECORD.md`：12306 实时查询须国内真机验证（VM 海外出口连 kyfw.12306.cn 超时）。
- 液态玻璃（1.0.1 削减后）：仅底栏 TabView、主按钮 `.glassProminent`、交换/收藏圆形按钮 `.glass`、筛选/收藏胶囊 `glassEffect` + 筛选组 `GlassEffectContainer`（全部 `#available(iOS 26, *)` 守卫，低版本 bordered/实色回退）；其余全部系统实色。
- 动车组图标：原创矢量（`app/EMUIcon.swift`，SwiftUI Canvas 原生绘制，无图片资源，不画 logo、不描摹现成插画），按家族区分鼻型与色带：CRH1、CRH2、CRH3、CRH5、CRH6、CRH380、CR400AF、CR400BF、CR300AF、CR300BF、CJ 城际、通用动车组兜底；modelName 最长前缀匹配（如 CR400AF-A、CRH2A、CRH380AL），匹配不上用通用图。显示于交路结果「车型」行、近期担当记录、车组号查询结果、车次详情交路区车型处。
- 自定义动车组图标：关于页入口，用户可从相册为每个家族选自己的图片，存 App 本地容器 Application Support/EMUCustomIcons/，显示优先本地图（aspectFill 圆角裁剪）、没有则自画矢量，可单删恢复；图片只在用户设备本地、不上传，包内不预置任何第三方插画。
