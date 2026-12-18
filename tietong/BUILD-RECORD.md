# 铁通 1.0.0 (1) 构建记录
- 源码：~/workspace/tietong/（SwiftUI 原生，iOS 16+，iPhone+iPad）
- 构建：CircleCI macOS Xcode 27.3，裸 swiftc。借 Andy-transport/VitreaCard 的 tietong-build 分支编译（连接器建不了新仓库、子代理无浏览器；main 未动，分支可删）。提交 42d7405（源码）+ ebc1285（用户图标），pipeline #7/#8 success。
- 成品：~/workspace/your_files/Tietong-1.0.0-unsigned.ipa（未签名）
- 图标：用户供图银黑高铁车头，抠掉深灰圆角框、铺满方形 1024 无透明，深浅色同图。
- 未实测：VM 海外出口连 kyfw.12306.cn / rail.re 超时，两数据源均未在本机实测；须国内真机验证。

## 第二版 1.0.0 (2) — 2026-12-18
- 名称：中文「途行」，英文 TrackGo（en 显示名 TrackGo / zh-Hans 途行），Bundle ID 不变 com.andytransport.tietong，覆盖安装保数据。IPA：Tuxing-1.0.0-unsigned.ipa（1.8MB，SHA256 6b206cb751bfbf2d060b7bde6cf8654f6da8f2e730eb0bbcfaf2339ec8538a5d）。
- 彻底不连 12306（官方条款不允许未经认可的机器人/爬虫访问）：删全部 12306 请求与域名，包内二进制 grep 12306.cn/kyfw 均为 0，仅关于页纯文字「以12306为准」声明。删余票/票价/只看有票。
- 车次/调图对比/站表完全离线：预置 trains.json.gz（750,118 B，SHA256 与离线包 README 一致，12,127 趟/3,293 站，2026-12-01 至 2027-03-06，feed 20261216），启动本地 gunzip（Compression 框架）解析建索引。类型口径 G/D/C/S市域/Z/N特快/V快速/Y旅游，筛选 chips 全部+G/D/C/S/Z/N/V/Y。724 趟仅首末站如实标注。调图对比离线按开行日历，文案注明同包时刻不变、差异来自开行日。
- 交路保留联网（全 App 唯一联网处，api.rail.re/train、/emu，二进制中仅此域名）：原生时空图重画（时刻取离线包）、收录全部车次、当前高亮、本地缓存断网可看、收藏、车组号精确+车型模糊查系列。界面无 rail.re 字样。EMURoutingTracker 仓库无 LICENSE，仅参考功能、未抄代码。
- 关于页：途行 TrackGo、仅查询不售票、数据包版本/覆盖期、CC BY 4.0 署名一行（纯文字）、非官方声明。数据来源节已按用户要求删除，署名行是许可强制保留。
- 无内置/跳转网页：grep 无 WKWebView/WebKit/SFSafariViewController/openURL/外链 Link。
- 液态玻璃全 App：系统原生单层（iOS 26+ glassEffect/.glass/.glassProminent，iOS 16–25 ultraThinMaterial/bordered 回退），底栏系统原生。
- 构建：VitreaCard tietong-build 分支 commit b4ca409，CircleCI pipeline #21 success（Xcode 27.3/SDK 27.3）。验包：显示名途行/TrackGo、1.0.0 (2)、arm64、iPhone+iPad、iOS 16+、图标齐、离线包在包内。
- 未实测：真机离线查询/对比、玻璃视觉、交路模糊查返回结构、gunzip 真机首启。锦州北→北京朝阳包内 8 趟、2026-12-18 全开行（本地数据核对）。
- 下一版（已本地完成待推）：自画原创矢量动车组车头图标 EmuIcons.swift，覆盖 CRH1/2/3/5/6、CRH380、CR400AF/BF、CR300AF/BF、CJ+通用兜底，鼻型/风挡/色带区分，显示于交路车型行与车组查询。

## 下一版 1.0.0 (3) — 2026-12-18 自画动车组图标
- 自画原创矢量车头图标 EmuIcons.swift（不用 dreamrail 图）：CRH1/2/3/5/6、CRH380、CR400AF/BF、CR300AF/BF、CJ+通用兜底，鼻型/风挡/色带区分，交路车型行与车组查询显示。
- 构建：commit a7e2981 CircleCI pipeline #24 success，但 CFBundleVersion 仍为 2；升至 3 后 commit c8d8ae3，pipeline #27 success。
- 成品：~/workspace/your_files/Tuxing-1.0.0-unsigned.ipa（1,826,592 B，SHA256 6b4c73e310289ce5cfd9f7c3db17a5e70ef6f5afc1579be8bc02d75f7d818985），覆盖上一包。验包：途行/TrackGo、1.0.0 (3)、com.andytransport.tietong、arm64、iPhone+iPad、iOS 16+、trains.json.gz 750,118 B 在包内、二进制域名仅 api.rail.re、无 12306.cn/kyfw。无真机结论。

## 1.0.0 (4) — 2026-12-18 白底/实色修正
- 车次主页顶部查询卡浅色纯白底（深色深灰）；只关于页去液态玻璃改实色分组底；交路时空图容器改实色底（浅色白/深色深色）；交路图标题删「（原生重画）」只留「交路图」；关于页版本文字同步 1.0.0 (4)。
- 推送 commit bed69ba，CircleCI pipeline #28 success，但产物验包 CFBundleVersion 仍为 3、大小与 build 3 完全相同，疑似旧 checkout，触发重编后以新产物验包为准。无真机结论。
- 追加：站名选择页每行取消液态玻璃，改普通列表行实色底+分隔线，搜索框系统样式。
- 更正：commit bed69ba/73fbe76 误推到仓库根 app/（CI 实际编 tietong/ 子目录），pipeline #28/#29 产物仍为 build 3 旧代码；改按 tietong/ 路径重推后验包。
