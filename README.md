# 途行实时 RouteX Live

连 12306 的独立 iOS App（与离线版「途行 RouteX」共存，Bundle ID 不同）。

- 中文名：途行实时；英文名：RouteX Live
- Bundle ID：`com.andytransport.tuxinglive`；版本 1.0.0 (1)
- 车次：手动点「查询车次」才连 12306 查实时余票（leftTicket，先取 cookie，跟随 `c_url` 换接口名，已试接口不重排）；不登录、不售票、不碰验证码、不自动轮询/定时刷新。日期限今天起 15 天内（Asia/Shanghai）。
- 混合兜底：离线时刻表先出/保留；实时成功给匹配车次标席别余票与可购状态，实时独有车次也显示，并显示查询时间；实时失败或返回空时保留离线列表并横幅提示「实时查询无返回，以下为离线时刻，余票未知」，绝不空白。
- 详情：席别余票；票价点开详情时再查 queryTicketPrice，失败静默显示以 12306 为准。列车类型与交路入口保留（交路联网，界面不出现来源站名）。
- 界面：系统原生液态玻璃（iOS 26+ 玻璃 API，低版本系统材质回退）、系统原生底栏；无 WebView/内嵌浏览器、无外链跳转入口。
- 离线包：`app/trains.json.gz.b64`（12,127 趟 / 3,293 站，2026-12-01 至 2027-03-06；wensimehrp/chinese-railway-gtfs，CC BY 4.0）。
- 源码：`app/`（SwiftUI 原生，裸 swiftc 构建，见 `build.sh`）；图标为用户高铁车头图（`icon/*.b64`）。
- 编译：借 Andy-transport/VitreaCard 的 `tuxing-live-build` 分支 CircleCI（`.circleci/config.yml`，Xcode 27.3），产物未签名 IPA `TuxingLive-1.0.0-unsigned.ipa`。

未实测项见 `BUILD-RECORD.md`：12306 实时查询须国内真机验证（VM 海外出口连 kyfw.12306.cn 超时）。
