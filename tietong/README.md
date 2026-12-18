# 铁通 Tietong

Swift 原生 iOS App（SwiftUI，iOS 16+，iPhone+iPad 通用）。

- 车次 / 余票 / 票价：12306 公开查询实时拉取（先取 cookie，跟随 c_url 接口名，票价 queryTicketPrice）。仅查询，不售票，不登录12306账号。
- 列车类型：按车次首字母（G 高速动车组 / D 动车组 / C 城际动车组 / Z 直达特快 / T 特快 / K 快速 / S 市郊 / 纯数字 普速），详情另显示 rail.re 实际车型。
- 交路 / 运用：rail.re（api.rail.re/train、/emu；交路图 rail.re/img/{车次}.png），并原生绘制同一车组担当顺序链图。
- 数据来源署名：交路信息微博 @CRH380AL动车组，运用信息 GitHub @Arnie97。非官方工具。

版本 1.0.0 (1)，Bundle ID com.andytransport.tietong。裸 swiftc 编译未签名 IPA：`bash build.sh`（macOS）。
