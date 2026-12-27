import SwiftUI
import PhotosUI

// MARK: - 列车型号检索（离线自有事实表，自绘线条图标按系列区分）
// 数据为公开事实（型号/制造商/速度/编组/定员）逐项整理随包，不联网、不搬运第三方站点原文与图片。
// 本批收录主力型号，覆盖率如实标注；未核实字段留空不编造。


// 带 J 车型（检测车等）型号文字用黄色，用户 2026-12-19 定；金黄保证浅色底可读
func ttModelNameColor(_ name: String) -> Color {
    // 早期 NZJ/NDJ/DJJ/NYJ 等型号中的 J 不是检测车标记，不染黄
    let early = ["NZJ", "NDJ", "DJJ", "DJF", "NYJ", "NYF", "KDZ", "DDJ", "GDJ"]
    if early.contains(where: { name.uppercased().hasPrefix($0) }) { return .primary }
    return name.uppercased().contains("J") ? Color(red: 0.85, green: 0.62, blue: 0.0) : .primary
}

struct TrainModel: Identifiable, Hashable {
    var name: String          // 型号，如 CR400AF
    var category: String      // 复兴号 / 和谐号 / 城际市域
    var maker: String         // 制造商
    var opSpeed: Int          // 运营速度 km/h
    var designSpeed: Int?     // 设计速度 km/h
    var formation: String     // 编组，如 8辆编组
    var powerConfig: String?  // 动力配置，如 4M4T
    var capacity: Int?        // 定员（人），随席位布局可能不同
    var note: String?         // 一句说明（自有表述）
    var id: String { name }

    var paramLine: String {
        var parts = ["\(opSpeed) km/h", formation]
        if let p = powerConfig { parts.append(p) }
        if let c = capacity { parts.append("定员 \(c) 人") }
        return parts.joined(separator: " · ")
    }

    /// 用途定位（公开事实自有整理）
    var purpose: String {
        let n = name
        if n.contains("-J") || n.contains("J-0") || n.hasPrefix("CRH380AJ") || n.hasPrefix("CRH380BJ")
            || n.hasPrefix("CRH5J") || n.hasPrefix("CRH2J") { return "高速综合检测 / 试验" }
        if category == "磁悬浮" { return "高速磁悬浮试验 / 样车" }
        if n.contains("综合检测") || n.hasSuffix("-CIT") { return "综合检测 / 试验" }
        if n.contains("货运") { return "高速货运" }
        if n.contains("氢能") || n.contains("H2") { return "氢能源市域客运" }
        if n.contains("动力集中") { return "动力集中客运" }
        if category == "出口与早期" { return "出口 / 早期探索车型" }
        if n == "CR400AF-EX" { return "高速动卧（夕发朝至）" }
        if n.contains("动卧") || n.hasSuffix("E") && n.hasPrefix("CRH") { return "卧铺动车组" }
        if category == "城际市域" { return "城际 / 市域客运" }
        if n.hasPrefix("CR200J") || n.hasPrefix("LCR200J") { return "普速干线客运（动力集中）" }
        if opSpeed >= 350 { return "高速干线客运" }
        return "快速 / 城际客运"
    }

    /// 车型介绍：参考公开资料的事实（平台、速度等级、编组与用途）自有整理成文，
    /// 不搬运第三方站点原文；未核实的具体参数不在此编造。
    var introduction: String {
        let n = name
        var parts: [String] = []
        // 平台与来历
        if n == "CR400AF-EX" {
            parts.append("CR400AF-EX 是中车青岛四方研制的新一代高速动卧，基于复兴号智能 3.0 平台，2026 年问世，共 13 列，编号范围 2568–2580。定位为接替、补充既有 CR400AF-AE，用于长途夜间动卧，服务跨城夕发朝至客流。")
            parts.append("基本参数：16 辆编组、8 动 8 拖（8M8T）动力分散，设计最高速度 350 km/h；供电 25 kV、50 Hz，轮周牵引功率约 19500 kW，装机功率标注 20000 kW；转向架 SWM-400E1 / SWT-400E1，最大轴重不超过 17 t，铝合金车体宽 3360 mm，环境适用 −25℃～+40℃。定员合计 652 人，其中优选一等座 24 人、二等座 90 人、一等卧（软卧）538 人；8 车为卧餐合造车，含无障碍包厢。")
            parts.append("智能 3.0 升级包括万兆光纤列车网络与网络安全防护、动力电池自救援（可自主走行不低于 40 km）、极限制动优化（350 km/h 制动距离明显缩短）、车窗防脱结构、气压调节策略优化与降噪提升，并延续智能动车组车载安全监测、以太网控车与智能运维体系；配套 CED420 主动控制受电弓，部分首批暂未换装。铺位沿用封闭式包间布局，每个铺位配阅读灯、插座、置物与氛围灯，全列卫生间与饮水设施配置充足。")
        } else if n.hasPrefix("CR450") {
            parts.append("\(n) 属于 CR450 科技创新工程，是复兴号中国标准动车组的下一代产品。2024年12月29日，CR450AF 与 CR450BF 两列样车在北京国家铁道试验中心亮相，目标运营时速 400 公里、试验时速 450 公里。公开报道称其通过气动减阻、全要素轻量化和永磁牵引等技术，力争在 400 公里时速下把能耗、噪声和制动距离控制在与既有复兴号 350 公里时速运行时相当的水平；样车之后还要经历线路试验与运用考核，何时批量投入商业运营以国铁集团公布为准。")
        } else if n.hasPrefix("CR400") {
            parts.append("\(n) 属于复兴号 CR400 系列，即中国标准动车组。这一平台 2013 年启动研制，2017 年 6 月定名「复兴号」并在京沪高铁首发，随后承担时速 350 公里运营。不同厂家生产的同速度等级列车采用统一标准，可重联运行、互相救援，关键部件统型互换；8 辆编组为 4 动 4 拖，长编组与超长编组在此基础上扩编，以适应京沪、京广等大客流干线。")
            if n.contains("-Z") || n.contains("-S") || n.contains("-X") {
                parts.append("带 Z、S、X 后缀的为智能型及后续技术提升型，在标准型基础上强化智能服务与旅客界面，如智能座舱、座椅服务设施、车厢状态感知等；其中智能动车组曾在京张高铁等线路承担自动驾驶（ATO）等智能化运用。具体配置随批次不同，以实车为准。")
            }
            if n.contains("-C") {
                parts.append("带 C 后缀的为耐高寒型，针对严寒地区做了抗风、沙、雨、雪、雾等适应性设计，可在零下 40 摄氏度环境下运行，主要服务京哈等寒冷地区干线。")
            }
            if n.contains("-G") && !n.contains("-J") {
                parts.append("带 G 后缀的为高寒型，针对严寒地区做了抗风、沙、雨、雪、雾等适应性设计，可在零下 40 摄氏度环境下运行。")
            }
        } else if n.hasPrefix("CR300") {
            parts.append("\(n) 属于复兴号 CR300 系列，是时速 250 公里级的动力分散型动车组，2020 年底起陆续投入运营。它承接中国标准动车组的统型思路，面向 250 公里级客运专线和城际铁路，用来逐步更新早期和谐号 250 公里级车型；8 辆编组、4 动 4 拖，可重联运行。")
        } else if n.hasPrefix("CR200J") || n.hasPrefix("LCR200J") {
            parts.append("\(n) 属于复兴号 CR200J 系列，是时速 160 公里级的动力集中型动车组，2019 年春运起投入运营，因绿色涂装被车迷称为「绿巨人」。它由动力车、拖车和控制车组成，动力集中在动力车上，编组辆数可按客流调整；主要用于普速干线提质升级，替代部分既有普速旅客列车，乘坐环境和运行品质较传统绿皮车有明显提升。")
        } else if n.hasPrefix("CRH380") {
            parts.append("\(n) 属于和谐号 CRH380 系列，是 2010 年前后推出的新一代高速动车组，设计时速 380 公里、运营时速 350 公里，曾是京沪、沪杭等高速干线的主力车型。CRH380A/AL 为四方平台，CRH380B/BL/CL 为长客与唐山平台，CRH380D 为四方平台；长编组车型以 16 辆编组承担大客流区段。")
        } else if n.hasPrefix("CRH1") {
            parts.append("\(n) 属于和谐号 CRH1 系列，由青岛四方庞巴迪生产，源于庞巴迪 Regina 平台，时速 250 公里级，5 动 3 拖（16 辆长编组为 10 动 6 拖）。该系列早期主要用于广深、沪宁等城际与快速客运，其中 CRH1E 为 16 辆卧铺动车组。")
        } else if n.hasPrefix("CRH2") {
            parts.append("\(n) 属于和谐号 CRH2 系列，由中车四方生产，技术源于日本新干线 E2 系平台并国产化改进。CRH2A 为时速 250 公里级 8 辆编组，CRH2B 为 16 辆长编组，CRH2C 提升到时速 350 公里级并曾用于京津城际，CRH2E 为卧铺动车组；该系列是中国动车组国产化的早期主力之一。")
        } else if n.hasPrefix("CRH3") {
            parts.append("\(n) 属于和谐号 CRH3 系列，技术源于西门子 Velaro 平台。CRH3C 为时速 350 公里级 8 辆编组，曾用于京津城际等高速线路；CRH3A 为时速 250 公里级车型，由中车长客生产，面向快速与城际客运。")
        } else if n.hasPrefix("CRH5") {
            parts.append("\(n) 属于和谐号 CRH5 系列，由中车长客生产，技术源于阿尔斯通 Pendolino 平台，时速 250 公里级、5 动 3 拖。该系列以耐寒设计见长，长期用于东北、西北等寒冷地区；CRH5G 为耐高寒抗风沙型，曾服务兰新高铁，CRH5E 为卧铺动车组。")
        } else if n.hasPrefix("CRH6") {
            parts.append("\(n) 属于和谐号 CRH6 系列城际动车组，由中车四方生产，面向城际铁路站距短、停站密的特点，强调快起快停、大载客量和快速乘降。CRH6A 为时速 200 公里级，CRH6F 为时速 160 公里级，均有 8 辆与 4 辆编组，短编组可重联运行。")
        } else if n.hasPrefix("CJ") {
            parts.append("\(n) 属于 CJ 系列城际市域动车组，时速 160 公里级，面向城际与市域铁路通勤化运营，强调快起快停和大载客量，通常为 4 辆编组并可重联。")
        } else if n.contains("货运") {
            parts.append("时速 350 公里高速货运动车组 2020 年 12 月下线，把动车组技术用于高附加值货物与快递运输，货舱为大开门、模块化装载设计，公开口径载重不低于 110 吨。它不载客，运用方式与客运列车不同。")
        } else if category == "磁悬浮" {
            parts.append("\(n) 属于高速磁悬浮列车，靠电磁力悬浮与直线电机牵引，与轮轨动车组原理不同。国内时速 600 公里级高速磁浮样车 2021 年在青岛下线，目前仍处于试验与工程化阶段，未投入载客运营；本页速度为公开的设计/试验口径。")
        } else if n.hasPrefix("KCIC") {
            parts.append("\(n) 是复兴号平台的出口车型，用于印度尼西亚雅万高铁，2023 年随雅万高铁开通投入运营，是中国高铁技术整体出口的代表车型；CIT 型为同平台综合检测列车。")
        } else if n == "700T" || n == "N700ST" {
            parts.append("\(n) 是台湾高铁的列车，技术源于日本新干线平台，由日本厂商制造，运营于台北至高雄的台湾高铁线路；它不是大陆国铁配属车型，本页收录供对照检索。")
        } else if category == "出口与早期" {
            parts.append("\(n) 属于出口或早期探索车型：早期探索车型是和谐号、复兴号之前国内动车组研制的探索阶段产物，多数已退役或封存；出口车型为国内厂家为海外市场生产的动车组。公开资料相对有限，本页只列已核实参数，未核实内容留空。")
        } else if category == "城际市域" {
            parts.append("\(n) 属于城际市域动车组，面向城际与市域铁路站距短、停站密、通勤化运营的特点，强调快起快停、大载客量和快速乘降，短编组可重联运行。不同厂家平台（Cinova、CJ、GSYE、SRC/CCD、ZBS 等）参数各异，本页只列已核实字段。")
        } else {
            parts.append("\(n) 为\(category)动车组，公开资料相对有限，本页只列已核实的平台与参数，未核实内容留空。")
        }
        // 特殊用途补充
        if purpose.contains("检测") {
            parts.append("带 J 的为综合检测列车，车上装有轨道、接触网、信号等检测设备，定期在高速线路上运行采集数据，为线路养护和新线开通提供依据；它不承担载客任务，涂装和设备配置与载客列车不同。")
        }
        if n.contains("动卧") {
            parts.append("动卧即卧铺动车组，用于夕发朝至的长途夜间运行；纵向与横向指铺位布置方向不同，纵向铺位私密性更好，横向铺位更接近传统卧铺布局。")
        }
        if n.hasPrefix("CRH380AF-0251") {
            parts.append("该车组公开口径为港铁「动感号」，用于广深港高铁香港段，2018 年随香港段开通投入服务，定员 581 人。")
        }
        // 本车参数小结（只写已收录字段）
        var spec = "本条收录参数：\(formation)，运营时速 \(opSpeed) 公里"
        if let d = designSpeed { spec += "，设计时速 \(d) 公里" }
        if let pc = powerConfig { spec += "，动力配置 \(pc)" }
        if let c = capacity { spec += "，定员约 \(c) 人（随席位布局可能不同）" }
        spec += maker == "制造商待核" ? "；制造商待核。未收录的字段表示公开口径尚未核实，不作推测。" : "；制造商为\(maker)。未收录的字段表示公开口径尚未核实，不作推测。"
        parts.append(spec)
        return parts.joined(separator: "\n\n")
    }
}

enum TrainModelData {
    static let coverageNote = "收录动车组型号 252 型，含复兴号、和谐号、城际市域、出口与早期、磁悬浮；参数为公开事实逐项整理，定员随席位布局可能不同，未核实字段留空，速度口径待核条目已在备注注明。车型车头图为用户提供图片抠图或自行渲染示意，无图车型用自绘线条图标，涂装细节以实车为准。"

    /// 车头图（用户提供图抠图 + 自行渲染补齐，随包 ModelHead-<key>.png），key 为车型名或 freight
    static let headImages: [String: String] = [
        "CR450BF": "CR450BF", "CR450AF": "CR450AF",
        // A 系列（16辆长编组）车头图标同母型，用户 2026-12-19 定
        "CR450BF-A": "CR450BF", "CR450AF-A": "CR450AF",
        "CR450AF-J-0004": "CR450AF-J-0004", "CR450BF-J-0005": "CR450BF-J-0005",
        "CR400BF-J-0001": "CR400BF-J-0001", "CR400BF-J-0002": "CR400BF-J-0002",
        "CR400BF-J-0003": "CR400BF-J-0003",
        "高速货运动车组": "freight",
        "CR400BF-X": "CR400BF-X", "CR400BF-S": "CR400BF-S",
        "CR400BF-Z": "CR400BF-Z", "CR400BF-Z-0524": "CR400BF-Z-0524",
        "CR400BF-0031": "CR400BF-0031", "CR400BFG-0051": "CR400BFG-0051",
        // 2026-12-19 追加 10 图 8 组（/ 为同图多型）；2 张余图存 icon/model-heads/alt/ 待用户确认，未入包
        "CR400BF-C": "CR400BF-C", "CR400BF-C-5162": "CR400BF-C-5162",
        "CR400BF": "CR400BF", "CR400BF-A": "CR400BF",
        "CR400BF-G": "CR400BF", "CR400BF-B": "CR400BF",
        "CR400AF-X": "CR400AF-X",
        "CR400AF-S": "CR400AF-S", "CR400AF-BS": "CR400AF-S", "CR400AF-AE": "CR400AF-S",
        "CR400AF": "CR400AF", "CR400AF-A": "CR400AF",
        "CR300BF二阶段": "CR300BF-2stage", "CR300BF-H": "CR300BF-H",
        // 2026-12-19 追加 3 图：CR300AF(2.0) 两图，用户定第二图写实版为主图，第一图卡通版存 alt/
        "CR300AF(2.0)": "CR300AF-20", "CR300AF-H(2.0)": "CR300AF-H-20",
        // 2026-12-19 追加 5 图：CR200J 系列
        "LCR200J3-B": "LCR200J3-B", "CR200JC-9101": "CR200JC-9101",
        "CR200J-C": "CR200J-C", "CR200J": "CR200J", "CR200J-H": "CR200J-H",
        // 2026-12-19 追加 9 图 10 名：第 6、7 图内容相同（CR200JG-B(2.0)/CR200JS-A(2.0) 共用一图）；
        // CR200J-A 无单独图，暂共用该图，待用户确认
        "CR200J3-B": "CR200J3-B", "CR200J3-B-2.0": "CR200J3-B-20",
        "CR200J1-D": "CR200J1-D", "CR200J1-D(2.0)": "CR200J1-D-20",
        "CR200JS-G": "CR200JS-G",
        "CR200JG-B(2.0)": "CR200JG-B-20", "CR200JS-A(2.0)": "CR200JG-B-20",
        "CR200J-A": "CR200JG-B-20",
        "CRH380AM": "CRH380AM", "CRH380BJ-0301": "CRH380BJ-0301",
        // 2026-12-19 追加 8 图 7 组（/ 为同图多型）+ AF 换新图：
        // 第 6 图白蓝统型风存 alt/alt-CRH380A-tong.png 待用户确认，未入包；
        // CRH380AF-0251 主图为追加新图（银红橙），原第 7 图存 alt/alt-CRH380AF-0251-1.png
        "CRH380BJ-A-0504": "CRH380BJ-A-0504", "CRH380AJ": "CRH380AJ",
        "CRH380D": "CRH380D",
        "CRH380CL": "CRH380B", "CRH380BG": "CRH380B", "CRH380B": "CRH380B",
        "CRH380BL": "CRH380B", "CRH380B货运": "CRH380B",
        "CRH380A": "CRH380A", "CRH380AL": "CRH380A", "CRH380AN": "CRH380A",
        "CRH380AF-0251": "CRH380AF-0251",
        "CJ6": "CJ6",
        // 2026-12-19 追加 8 图：CJ6F/CJ6F(2.0)/CRH5G/CRH5E/CRH5J-0501/CRH5A/CRH3A/CRH3A沈阳 各一图
        "CJ6F": "CJ6F", "CJ6F(2.0)": "CJ6F-20",
        "CRH5G": "CRH5G", "CRH5E": "CRH5E", "CRH5J-0501": "CRH5J-0501",
        "CRH5A": "CRH5A", "CRH3A": "CRH3A", "CRH3A沈阳": "CRH3A-shenyang",
        // 2026-12-19 自行渲染补齐没图车型（用户「你自己渲染啊/渲染图片」）：13 张渲染图覆盖 19 型，
        // 同车头形态同图（CRH1A-A/1B 同 CRH1A，CRH2B/2C 同 CRH2A，CRH6A-A 同 CRH6A，CRH6F-A 同 CRH6F）；
        // 渲染图源存 icon/model-heads/render-src/，涂装为示意、以实车为准
        "CR400AF-Z": "CR400AF-Z", "CR300AF": "CR300AF", "CR300BF": "CR300BF",
        // 2026-12-19 末批 10 图 13 名：顺序映射，CRH2G纵向/横向动卧同图，
        // 末图 CRH1E NG/CRH1E/CRH1B/CRH1A 同图（10 图少于 13 名，待用户确认是否补图）
        "CRH1A": "CRH1E-NG", "CRH1A-A": "CRH1A-A", "CRH1B": "CRH1E-NG", "CRH1E": "CRH1E-NG", "CRH1E NG": "CRH1E-NG",
        "CRH2A": "CRH2A", "CRH2A-2460": "CRH2A-2460", "CRH2B": "CRH2B", "CRH2C": "CRH2C", "CRH2E": "CRH2E",
        "CRH2G": "CRH2G", "CRH2G纵向动卧": "CRH2G-sleeper", "CRH2G横向动卧": "CRH2G-sleeper",
        "CRH2J-0205": "CRH2J-0205",
        "CRH3C": "CRH3C",
        "CRH6A": "CRH6A", "CRH6A-A": "CRH6A", "CRH6F": "CRH6F", "CRH6F-A": "CRH6F",
        "CJ1": "CJ1", "CJ2": "CJ2", "CJ5": "CJ5",
        "CR450AF-J": "CR450AF",
        "CR450BF-J": "CR450BF",
        "CR400AF-B": "CR400AF",
        "CR400AF-G": "CR400AF",
        "CR400AF-J": "CR400AF",
        "CR400AF-C": "CR400AF",
        "CR400AF-AZ": "CR400AF",
        "CR400AF-BZ": "CR400AF",
        "CR400AF-AS": "CR400AF",
        "CR400AF-AX": "CR400AF",
        "CR400AF-BX": "CR400AF",
        "CR400AF-EX": "CR400AF-EX",
        "CR400BF-AZ": "CR400BF",
        "CR400BF-BZ": "CR400BF",
        "CR400BF-GZ": "CR400BF",
        "CR400BF-Z(双层)": "CR400BF-Z",
        "CR400BF-Z(纵向卧铺)": "CR400BF-Z",
        "CR400BF-AS": "CR400BF",
        "CR400BF-BS": "CR400BF",
        "CR400BF-GS": "CR400BF",
        "CR400BF-AX": "CR400BF",
        "CR400BF-BX": "CR400BF",
        "CR400BF-GX": "CR400BF-GX",  // 用户供图专属头图（智能3.0高寒型），不再复用普通 CR400BF 金白图
        "CR300AF-H": "CR300AF",
        "CR200J1-A": "CR200J",
        "CR200J2-A": "CR200J",
        "CR200J3-A": "CR200J",
        "CR200JN(试制)": "CR200J",
        "CR200J1-B": "CR200J",
        "CR200J2-B": "CR200J",
        "CR200J1-C": "CR200J",
        "CR200J1-J": "CR200J",
        "CR200J3-C": "CR200J",
        "CR200J3-J": "CR200J",
        "CR200JN": "CR200J",
        "CR200J(乌兹别克斯坦)": "CR200J",
        "CRH380BJ-A": "CRH380B",
        "CRH380BJ": "CRH380B",
        "CRH380DL": "CRH380D",
        "CRH2A(NG)": "CRH2A",
        "CRH3A-A": "CRH3A",
        "CRH6A-A(2.0)": "CRH6A",
        "CRH6F(2.0)": "CRH6F",
        "CRH6F-A(2.0)": "CRH6F",
        "CR220J1": "CR200J", "CR220J1-H": "CR200J", "CR220J3": "CR200J", "CR220J3-H": "CR200J",
        "CRH2J": "CRH2J-0205", "CRH3E": "CRH3A", "CRH3X": "CRH3A", "CRH3X-350": "CRH3A", "CRH5J": "CRH5J-0501",
        "KCIC400AF": "CR400AF", "KCIC400AF-CIT": "CR400AF",
        "时速350公里高速货运动车组(四方)": "freight", "时速350公里高速货运动车组(长春)": "freight",
        "QN250(SF)": "CR300AF", "QN250(CK)": "CR300BF",
        "内电双源动力集中动车组": "CR200J", "ECRL动力集中动车组": "CR200J", "拉各斯红线动力集中动车组": "CR200J",
        "Cinova H2": "CRH6F",
    ]

    static let all: [TrainModel] = [
        // 复兴号 CR450（样车，未投入运营）
        .init(name: "CR450BF", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 400, designSpeed: 450, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CR450 样车「科技之光」，2024年12月29日发布，试验速度450 km/h，尚未投入运营。"),
        .init(name: "CR450BF-A", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 400, designSpeed: 450, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "CR450BF 的16辆长编组型（A系列），车头图标同 CR450BF；具体参数待核，涂装以实车为准。"),
        .init(name: "CR450AF", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 400, designSpeed: 450, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CR450 样车「锐龙追梦」，2024年12月29日发布，试验速度450 km/h，尚未投入运营。"),
        .init(name: "CR450AF-A", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 400, designSpeed: 450, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "CR450AF 的16辆长编组型（A系列），车头图标同 CR450AF；具体参数待核，涂装以实车为准。"),
        .init(name: "CR450AF-J-0004", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 400, designSpeed: 450, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CR450 平台高速综合检测列车（用户提供图名），具体参数待核，涂装以实车为准。"),
        .init(name: "CR450BF-J-0005", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 400, designSpeed: 450, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CR450 平台高速综合检测列车（用户提供图名），具体参数待核，涂装以实车为准。"),
        // 复兴号
        .init(name: "CR400AF", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: 576,
              note: "复兴号中国标准动车组，时速350公里级。"),
        .init(name: "CR400AF-A", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "16辆长编组", powerConfig: "8M8T", capacity: 1193,
              note: "CR400AF 的16辆长编组型。"),
        .init(name: "CR400AF-Z", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "智能动车组，配智能座舱等设施。"),
        .init(name: "CR400AF-S", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "技术提升型智能动车组；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-BS", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "17辆超长编组", powerConfig: "8M9T", capacity: nil,
              note: "技术提升型智能动车组超长编组型，车头图标同 CR400AF-S；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-AE", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "技术提升型智能动车组长编组型，车头图标同 CR400AF-S；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-X", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "智能3.0迭代升级型；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: 576,
              note: "复兴号中国标准动车组，时速350公里级。"),
        .init(name: "CR400BF-A", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "16辆长编组", powerConfig: "8M8T", capacity: 1193,
              note: "CR400BF 的16辆长编组型。"),
        .init(name: "CR400BF-G", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "耐高寒型，车头图标同 CR400BF；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-B", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "17辆超长编组", powerConfig: "8M9T", capacity: nil,
              note: "超长编组型，车头图标同 CR400BF；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-C", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "智能动车组；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-C-5162", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CR400BF-C 车组 5162，冬奥主题涂装（雪花纹）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-0031", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CR400BF 车组 0031（用户提供图名），金色色带涂装；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BFG-0051", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CR400BFG 车组 0051，金色色带涂装；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-Z", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "智能动车组，配智能座舱等设施。"),
        .init(name: "CR400BF-Z-0524", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: 578,
              note: "杭州亚运主题列车「润泽江南」，虹韵紫涂装，2023年9月16日载客运行。"),
        .init(name: "CR400BF-S", category: "复兴号", maker: "中车长春轨道客车股份有限公司/中车唐山机车车辆有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "技术提升型智能动车组，客室空间扩大、定员增加，2024年起交付。"),
        .init(name: "CR400BF-X", category: "复兴号", maker: "中车长春轨道客车股份有限公司/中车唐山机车车辆有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: 619,
              note: "智能3.0迭代升级型，应用CR450创新成果，2026年9月起投运（公开口径）。"),
        .init(name: "CR400BF-J-0001", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 400, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "高速综合检测列车，CR450项目试验车，试验速度达453 km/h，车体下方警戒黄涂装。"),
        .init(name: "CR400BF-J-0002", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "高速综合检测列车（用户提供图名）；公开口径同编号检测车为 CR400AF-J-0002，本条参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-J-0003", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 380, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "高速综合检测列车，日常检测用途，龙凤呈祥检测版涂装（金色色带），2023年9月投用。"),
        .init(name: "高速货运动车组", category: "复兴号", maker: "中车唐山机车车辆有限公司/中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "时速350公里高速货运动车组，货舱容积约820 m³、载重不低于110吨（唐山型公开口径），2020年12月下线。"),
        .init(name: "CR300AF", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: 613,
              note: "复兴号时速250公里级动车组。"),
        .init(name: "CR300AF(2.0)", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CR300AF 2.0 型（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR300AF-H(2.0)", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CR300AF 2.0 耐高寒型（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR300BF", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: 613,
              note: "复兴号时速250公里级动车组。"),
        .init(name: "CR300BF二阶段", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CR300BF 二阶段型（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR300BF-H", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "耐高寒型；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J", category: "复兴号", maker: "中车大连/大同/株洲等（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: nil, capacity: nil,
              note: "复兴号动力集中型动车组（绿巨人），编组辆数随交路调整。"),
        .init(name: "CR200J-C", category: "复兴号", maker: "中车大连/大同/株洲等（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: nil, capacity: nil,
              note: "CR200J 长编组型（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200JC-9101", category: "复兴号", maker: "中车大连/大同/株洲等（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: nil, capacity: nil,
              note: "CR200J-C 车组 9101（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J-H", category: "复兴号", maker: "中车大连/大同/株洲等（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: nil, capacity: nil,
              note: "CR200J 耐高寒型（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "LCR200J3-B", category: "复兴号", maker: "待核（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: nil, capacity: nil,
              note: "LCR200J3-B（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J3-B", category: "复兴号", maker: "待核（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: "1M8T", capacity: nil,
              note: "CR200J3-B（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J3-B-2.0", category: "复兴号", maker: "待核（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: nil, capacity: nil,
              note: "CR200J3-B 2.0 型（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J1-D", category: "复兴号", maker: "待核（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: "1M8T", capacity: nil,
              note: "CR200J1-D（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J1-D(2.0)", category: "复兴号", maker: "待核（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: nil, capacity: nil,
              note: "CR200J1-D 2.0 型（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200JS-G", category: "复兴号", maker: "待核（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: "3M9T", capacity: nil,
              note: "CR200JS-G（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200JG-B(2.0)", category: "复兴号", maker: "待核（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: nil, capacity: nil,
              note: "CR200JG-B 2.0 型（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200JS-A(2.0)", category: "复兴号", maker: "待核（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: nil, capacity: nil,
              note: "CR200JS-A 2.0 型（用户提供图名），车头图与 CR200JG-B(2.0) 相同；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J-A", category: "复兴号", maker: "待核（动力集中型）",
              opSpeed: 160, designSpeed: 160, formation: "动力集中编组", powerConfig: nil, capacity: nil,
              note: "CR200J-A（用户提供图名），暂无单独车头图、暂共用 CR200JG-B(2.0) 图；具体参数待核，涂装以实车为准。"),
        // 和谐号 380 系列
        .init(name: "CRH380A", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "8辆编组", powerConfig: "6M2T", capacity: 494,
              note: "新一代高速动车组。"),
        .init(name: "CRH380AL", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "16辆长编组", powerConfig: "14M2T", capacity: 1061,
              note: "CRH380A 的16辆长编组型。"),
        .init(name: "CRH380B", category: "和谐号", maker: "中车长春轨道客车股份有限公司/中车唐山机车车辆有限公司",
              opSpeed: 350, designSpeed: 380, formation: "8辆编组", powerConfig: "4M4T", capacity: 556,
              note: "新一代高速动车组。"),
        .init(name: "CRH380BL", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "16辆长编组", powerConfig: "8M8T", capacity: 1005,
              note: "CRH380B 的16辆长编组型。"),
        .init(name: "CRH380CL", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "16辆长编组", powerConfig: nil, capacity: nil,
              note: "新一代高速动车组长编组型。"),
        .init(name: "CRH380D", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "8辆编组", powerConfig: "4M4T", capacity: 557,
              note: "新一代高速动车组。"),
        .init(name: "CRH380AM", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 450, designSpeed: nil, formation: "6辆编组", powerConfig: nil, capacity: nil,
              note: "高速试验列车（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH380BJ-0301", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 400, designSpeed: 400, formation: "8辆编组", powerConfig: "6M2T", capacity: nil,
              note: "高速综合检测列车 CRH380BJ 车组 0301（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH380BJ-A-0504", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 385, designSpeed: nil, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "高速综合检测列车 CRH380BJ-A 车组 0504（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH380AJ", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 400, designSpeed: nil, formation: "8辆编组", powerConfig: "7M1T", capacity: nil,
              note: "高速综合检测列车，含 0201、0202～0203、2808、2818（原公务车）等车组，车头图标同图；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH380BG", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "耐高寒型，车头图标同 CRH380B；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH380B货运", category: "和谐号", maker: "中车长春轨道客车股份有限公司/中车唐山机车车辆有限公司",
              opSpeed: 350, designSpeed: 380, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CRH380B 货运型，车头图标同 CRH380B；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH380AN", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "永磁电机试验车，车头图标同 CRH380A；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH380AF-0251", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 310, designSpeed: 350, formation: "8辆编组", powerConfig: "6M2T", capacity: 581,
              note: "用户图名 CRH380AF-0251/0252～0259；公开口径为港铁动感号 CRH380A-0251～0259，银红橙涂装，涂装以实车为准。"),
        // 和谐号 CRH1
        .init(name: "CRH1A", category: "和谐号", maker: "青岛四方庞巴迪铁路运输设备有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "5M3T", capacity: 668,
              note: "和谐号动车组。"),
        .init(name: "CRH1A-A", category: "和谐号", maker: "青岛四方庞巴迪铁路运输设备有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "5M3T", capacity: nil,
              note: "CRH1A 的改进型。"),
        .init(name: "CRH1B", category: "和谐号", maker: "青岛四方庞巴迪铁路运输设备有限公司",
              opSpeed: 250, designSpeed: 250, formation: "16辆长编组", powerConfig: "10M6T", capacity: 1299,
              note: "CRH1 系列16辆长编组型。"),
        .init(name: "CRH1E", category: "和谐号", maker: "青岛四方庞巴迪铁路运输设备有限公司",
              opSpeed: 250, designSpeed: 250, formation: "16辆长编组", powerConfig: "10M6T", capacity: 618,
              note: "卧铺动车组。"),
        .init(name: "CRH1E NG", category: "和谐号", maker: "青岛四方庞巴迪铁路运输设备有限公司",
              opSpeed: 250, designSpeed: nil, formation: "16辆长编组", powerConfig: nil, capacity: nil,
              note: "CRH1E NG 型（用户提供图名）；具体参数待核，涂装以实车为准。"),
        // 和谐号 CRH2
        .init(name: "CRH2A", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: 610,
              note: "和谐号动车组。"),
        .init(name: "CRH2B", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "16辆长编组", powerConfig: "8M8T", capacity: 1230,
              note: "CRH2 系列16辆长编组型。"),
        .init(name: "CRH2C", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "8辆编组", powerConfig: "6M2T", capacity: 610,
              note: "时速350公里级动车组。"),
        .init(name: "CRH2E", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "卧铺动车组。"),
        .init(name: "CRH2A-2460", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CRH2A 车组 2460（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH2G", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: nil, formation: "8辆编组", powerConfig: nil, capacity: nil,
              note: "耐高寒型（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH2G纵向动卧", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: nil, formation: "16辆长编组", powerConfig: nil, capacity: nil,
              note: "纵向卧铺动车组，车头图标同横向动卧；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH2G横向动卧", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: nil, formation: "16辆长编组", powerConfig: nil, capacity: nil,
              note: "横向卧铺动车组，车头图标同纵向动卧；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH2J-0205", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: nil, formation: "8辆编组", powerConfig: nil, capacity: nil,
              note: "综合检测列车 CRH2J 车组 0205（用户提供图名）；具体参数待核，涂装以实车为准。"),
        // 和谐号 CRH3 / CRH5
        .init(name: "CRH3A", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "和谐号动车组。"),
        .init(name: "CRH3A沈阳", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "CRH3A 沈阳局涂装（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH3C", category: "和谐号", maker: "中车唐山机车车辆有限公司",
              opSpeed: 350, designSpeed: 350, formation: "8辆编组", powerConfig: "4M4T", capacity: 556,
              note: "时速350公里级动车组。"),
        .init(name: "CRH5A", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "5M3T", capacity: 622,
              note: "和谐号动车组，耐寒设计。"),
        .init(name: "CRH5E", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "16辆长编组", powerConfig: nil, capacity: nil,
              note: "卧铺动车组。"),
        .init(name: "CRH5G", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "5M3T", capacity: nil,
              note: "耐高寒抗风沙型动车组。"),
        .init(name: "CRH5J-0501", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 275, designSpeed: nil, formation: "8辆编组", powerConfig: "5M3T", capacity: nil,
              note: "CRH5J 综合检测车 0501（用户提供图名）；具体参数待核，涂装以实车为准。"),
        // 城际市域
        .init(name: "CRH6A", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 200, designSpeed: 200, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "城际动车组。"),
        .init(name: "CRH6A-A", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 200, designSpeed: 200, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "CRH6A 的4辆短编组型。"),
        .init(name: "CRH6F", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "城际动车组。"),
        .init(name: "CRH6F-A", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "CRH6F 的4辆短编组型。"),
        .init(name: "CJ1", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "4辆编组", powerConfig: nil, capacity: nil,
              note: "城际动车组。"),
        .init(name: "CJ2", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "4辆编组", powerConfig: nil, capacity: nil,
              note: "城际动车组。"),
        .init(name: "CJ5", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "4辆编组", powerConfig: nil, capacity: nil,
              note: "城际动车组。"),
        .init(name: "CJ6", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "4辆编组", powerConfig: nil, capacity: nil,
              note: "城际动车组。"),
        .init(name: "CJ6F", category: "城际市域", maker: "待核",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: nil, capacity: nil,
              note: "城际市域动车组（用户提供图名）；具体参数待核，涂装以实车为准。"),
        .init(name: "CJ6F(2.0)", category: "城际市域", maker: "待核",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: nil, capacity: nil,
              note: "CJ6F 2.0 型（用户提供图名）；具体参数待核，涂装以实车为准。"),
        // CR/CRH 车型补齐（公开事实整理，不整库搬；参数待核标注）
        .init(name: "CR450AF-J", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 400, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR450BF-J", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 400, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-B", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "17辆编组", powerConfig: "8M9T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-G", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-J", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-C", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-AZ", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-BZ", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "17辆编组", powerConfig: "8M9T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-AS", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-AX", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-BX", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "17辆编组", powerConfig: "8M9T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400AF-EX", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "16辆长编组", powerConfig: "8M8T", capacity: 652,
              note: "智能3.0平台新一代高速动卧，2026年问世，共13列（2568–2580）；优选一等座24、二等座90、一等卧538，8车卧餐合造含无障碍包厢。"),
        .init(name: "CR400BF-AZ", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-BZ", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "17辆编组", powerConfig: "8M9T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-GZ", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-Z(双层)", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "变体/阶段型，公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-Z(纵向卧铺)", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "变体/阶段型，公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-AS", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-BS", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "17辆编组", powerConfig: "8M9T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-GS", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-AX", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-BX", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "17辆编组", powerConfig: "8M9T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR400BF-GX", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "智能3.0高寒型（CR400BF 智能系列），车头图为用户供图专属图；具体参数待核，涂装以实车为准。"),
        .init(name: "CR300AF-H", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR220J1", category: "复兴号", maker: "中车株洲电力机车有限公司",
              opSpeed: 200, designSpeed: 200, formation: "9辆编组", powerConfig: "1M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR220J1-H", category: "复兴号", maker: "中车株洲电力机车有限公司",
              opSpeed: 200, designSpeed: 200, formation: "14辆编组", powerConfig: "2M12T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR220J3", category: "复兴号", maker: "中车大连机车车辆有限公司",
              opSpeed: 200, designSpeed: 200, formation: "9辆编组", powerConfig: "1M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR220J3-H", category: "复兴号", maker: "中车大连机车车辆有限公司",
              opSpeed: 200, designSpeed: 200, formation: "14辆编组", powerConfig: "2M12T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J1-A", category: "复兴号", maker: "中车株洲电力机车有限公司",
              opSpeed: 160, designSpeed: 160, formation: "9辆编组", powerConfig: "1M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J2-A", category: "复兴号", maker: "中车大连机车车辆有限公司",
              opSpeed: 160, designSpeed: 160, formation: "9辆编组", powerConfig: "1M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J3-A", category: "复兴号", maker: "中车唐山机车车辆有限公司",
              opSpeed: 160, designSpeed: 160, formation: "9辆编组", powerConfig: "1M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200JN(试制)", category: "复兴号", maker: "中车唐山机车车辆有限公司",
              opSpeed: 160, designSpeed: 160, formation: "12辆编组", powerConfig: "2M10T", capacity: nil,
              note: "变体/阶段型，公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J1-B", category: "复兴号", maker: "中车株洲电力机车有限公司",
              opSpeed: 160, designSpeed: 160, formation: "9辆编组", powerConfig: "1M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J2-B", category: "复兴号", maker: "中车大连机车车辆有限公司",
              opSpeed: 160, designSpeed: 160, formation: "9辆编组", powerConfig: "1M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J1-C", category: "复兴号", maker: "中车株洲电力机车有限公司",
              opSpeed: 160, designSpeed: 160, formation: "9辆编组", powerConfig: "1M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J1-J", category: "复兴号", maker: "中车株洲电力机车有限公司",
              opSpeed: 160, designSpeed: 160, formation: "6辆编组", powerConfig: "1M5T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J3-C", category: "复兴号", maker: "中车唐山机车车辆有限公司",
              opSpeed: 160, designSpeed: 160, formation: "9辆编组", powerConfig: "1M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J3-J", category: "复兴号", maker: "中车唐山机车车辆有限公司",
              opSpeed: 160, designSpeed: 160, formation: "6辆编组", powerConfig: "1M5T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200JN", category: "复兴号", maker: "中车唐山机车车辆有限公司",
              opSpeed: 160, designSpeed: 160, formation: "9辆编组", powerConfig: "1M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CR200J(乌兹别克斯坦)", category: "复兴号", maker: "中车唐山机车车辆有限公司",
              opSpeed: 160, designSpeed: 160, formation: "6辆编组", powerConfig: "1M5T", capacity: nil,
              note: "变体/阶段型，公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH380BJ-A", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 385, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH380BJ", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 400, formation: "8辆编组", powerConfig: "6M2T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH380DL", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: 380, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH2J", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 275, designSpeed: 275, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH2A(NG)", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "变体/阶段型，公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH3A-A", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 200, designSpeed: 200, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH3E", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "16辆长编组", powerConfig: "8M8T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH3X", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: 250, formation: "8辆编组", powerConfig: "3M5T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH3X-350", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: 350, formation: "灵活编组", powerConfig: nil, capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH5J", category: "和谐号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 275, designSpeed: 275, formation: "8辆编组", powerConfig: "5M3T", capacity: nil,
              note: "公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH6A-A(2.0)", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 200, designSpeed: 200, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "变体/阶段型，公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH6F(2.0)", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "变体/阶段型，公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        .init(name: "CRH6F-A(2.0)", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 160, designSpeed: 160, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "变体/阶段型，公开事实整理补齐；具体参数待核，涂装以实车为准。"),
        // 2026-12-19 (60) 逐项补录：城际市域长尾、出口、磁悬浮、早期探索等 106 型。
        // 只取型号/速度/动力配置事实自有整理，不搬第三方原文与图片；制造商未核实写待核，定员留空。
        // CRH2-300/CRH2H/CRH5H/RapidTransit 速度未核实，未收录不编造。
        .init(name: "时速350公里高速货运动车组(四方)", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: nil, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "KCIC400AF", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: nil, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "出口印度尼西亚雅万高铁的复兴号平台车型。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "KCIC400AF-CIT", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 385, designSpeed: nil, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "雅万高铁综合检测列车。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "时速350公里高速货运动车组(长春)", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 350, designSpeed: nil, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "QN250(SF)", category: "复兴号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "QN250(CK)", category: "复兴号", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 250, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "CRRC Tiger", category: "复兴号", maker: "中车株洲电力机车有限公司",
              opSpeed: 200, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "出口型时速200公里级动车组。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "内电双源动力集中动车组", category: "复兴号", maker: "制造商待核",
              opSpeed: 160, designSpeed: nil, formation: "12辆编组", powerConfig: "2M10T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "ECRL动力集中动车组", category: "复兴号", maker: "中车大连机车车辆有限公司",
              opSpeed: 160, designSpeed: nil, formation: "6辆编组", powerConfig: "1M5T", capacity: nil,
              note: "马来西亚东海岸铁路动力集中动车组。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "ECRL综合检测列车", category: "复兴号", maker: "中车大连机车车辆有限公司",
              opSpeed: 160, designSpeed: nil, formation: "6辆编组", powerConfig: "1M5T", capacity: nil,
              note: "马来西亚东海岸铁路综合检测列车。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "拉各斯红线动力集中动车组", category: "复兴号", maker: "中车大连机车车辆有限公司",
              opSpeed: 120, designSpeed: nil, formation: "8辆编组", powerConfig: "1M7T", capacity: nil,
              note: "尼日利亚拉各斯红线动力集中动车组。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "700T", category: "和谐号", maker: "川崎重工 / 日立 / 日本车辆",
              opSpeed: 300, designSpeed: nil, formation: "12辆编组", powerConfig: "9M3T", capacity: nil,
              note: "台湾高铁700T型，源于日本新干线700系平台。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "N700ST", category: "和谐号", maker: "日立 / 日本车辆",
              opSpeed: 300, designSpeed: nil, formation: "12辆编组", powerConfig: "10M2T", capacity: nil,
              note: "台湾高铁N700ST型，源于日本新干线N700S系平台。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "X80", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 200, designSpeed: nil, formation: "3辆编组", powerConfig: "2M1T", capacity: nil,
              note: "出口瑞典的城际动车组。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SJ250", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 250, designSpeed: nil, formation: "6辆编组", powerConfig: "4M2T", capacity: nil,
              note: "面向瑞典市场的时速250公里级动车组。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "CRH380A实验车", category: "和谐号", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 350, designSpeed: nil, formation: "8辆编组", powerConfig: "6M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "Cinova H2", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "Cinova平台氢能源市域动车组。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "140 km/h双供电制式动车组", category: "城际市域", maker: "制造商待核",
              opSpeed: 140, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SFEMU-EU01", category: "城际市域", maker: "制造商待核",
              opSpeed: 160, designSpeed: nil, formation: "3辆编组", powerConfig: "2M1T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "GSYE10", category: "城际市域", maker: "中车南京浦镇车辆有限公司",
              opSpeed: 140, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "GSYE13", category: "城际市域", maker: "中车南京浦镇车辆有限公司",
              opSpeed: 140, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "GSYE20", category: "城际市域", maker: "中车南京浦镇车辆有限公司",
              opSpeed: 160, designSpeed: nil, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "GSYE23", category: "城际市域", maker: "中车南京浦镇车辆有限公司",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "GSYE36", category: "城际市域", maker: "中车南京浦镇车辆有限公司",
              opSpeed: 140, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "GSYE46", category: "城际市域", maker: "中车南京浦镇车辆有限公司",
              opSpeed: 140, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "GSYE61", category: "城际市域", maker: "中车南京浦镇车辆有限公司",
              opSpeed: 200, designSpeed: nil, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "GSYE62", category: "城际市域", maker: "中车南京浦镇车辆有限公司",
              opSpeed: 200, designSpeed: nil, formation: "4辆编组", powerConfig: "3M1T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SRC160DA-A(未定名)", category: "城际市域", maker: "中车南京浦镇车辆有限公司",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "型号未定名，按公开名单登记。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "PM222", category: "城际市域", maker: "制造商待核",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "CJ3", category: "城际市域", maker: "中车唐山机车车辆有限公司",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "CJ4", category: "城际市域", maker: "制造商待核",
              opSpeed: 120, designSpeed: nil, formation: "3辆编组", powerConfig: "2M1T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "D型城际动车组", category: "城际市域", maker: "制造商待核",
              opSpeed: 200, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "D型市域动车组", category: "城际市域", maker: "制造商待核",
              opSpeed: 140, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "公开名单中同名条目有两条，区分口径待核。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "新型都市快轨列车", category: "城际市域", maker: "制造商待核",
              opSpeed: 200, designSpeed: nil, formation: "编组待核", powerConfig: nil, capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "CJ5E", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "CJ5E-A", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "CJ5E-B", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 120, designSpeed: nil, formation: "3辆编组", powerConfig: "2M1T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "氢能市域动车组", category: "城际市域", maker: "制造商待核",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: "3M1T", capacity: nil,
              note: "氢能源市域动车组样车。逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "CCD2031", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: nil, formation: "4/8辆编组", powerConfig: "3M1T / 4M4T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SRC160B4-L", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: "3M1T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SRC160B8-W", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: nil, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SRC160BA", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: nil, formation: "8辆编组", powerConfig: "4M4T（待核）", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SRC160BA-A", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: "3M1T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "CCD5086", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: "3M1T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "CCD5089", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 160, designSpeed: nil, formation: "6辆编组", powerConfig: "4M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "ZEMU01", category: "城际市域", maker: "中车株洲电力机车有限公司",
              opSpeed: 160, designSpeed: nil, formation: "3辆编组", powerConfig: "2M1T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "ZDMU01", category: "城际市域", maker: "中车株洲电力机车有限公司",
              opSpeed: 140, designSpeed: nil, formation: "3辆编组", powerConfig: "2M1T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "DEMU1", category: "城际市域", maker: "制造商待核",
              opSpeed: 250, designSpeed: nil, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "DEMU2", category: "城际市域", maker: "制造商待核",
              opSpeed: 200, designSpeed: nil, formation: "6辆编组", powerConfig: "2M4T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "Sirius", category: "城际市域", maker: "制造商待核",
              opSpeed: 160, designSpeed: nil, formation: "6辆编组", powerConfig: "2M4T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "200 km/h动力集中动车组", category: "城际市域", maker: "中车株洲电力机车有限公司",
              opSpeed: 200, designSpeed: nil, formation: "9辆编组", powerConfig: "1M8T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "280 km/h动力集中动车组", category: "城际市域", maker: "制造商待核",
              opSpeed: 280, designSpeed: nil, formation: "10辆编组", powerConfig: "1M9T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SYC", category: "城际市域", maker: "制造商待核",
              opSpeed: 200, designSpeed: nil, formation: "8辆编组", powerConfig: "6M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SRC160CZ", category: "城际市域", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 180, designSpeed: nil, formation: "8辆编组", powerConfig: "6M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SYD160", category: "城际市域", maker: "制造商待核",
              opSpeed: 180, designSpeed: nil, formation: "8辆编组", powerConfig: "6M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "市域D1型", category: "城际市域", maker: "制造商待核",
              opSpeed: 160, designSpeed: nil, formation: "8辆编组", powerConfig: "6M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "市域D2型", category: "城际市域", maker: "制造商待核",
              opSpeed: 160, designSpeed: nil, formation: "8辆编组", powerConfig: "6M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "160 km/h城际动车组", category: "城际市域", maker: "中车大连机车车辆有限公司",
              opSpeed: 160, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "ZBS01", category: "城际市域", maker: "中车北京二七机车有限公司",
              opSpeed: 160, designSpeed: nil, formation: "8辆编组", powerConfig: "6M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "ZBS03", category: "城际市域", maker: "中车北京二七机车有限公司",
              opSpeed: 200, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "ZBS04", category: "城际市域", maker: "中车北京二七机车有限公司",
              opSpeed: 160, designSpeed: nil, formation: "8辆编组", powerConfig: "4M4T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "ZBS06", category: "城际市域", maker: "中车北京二七机车有限公司",
              opSpeed: 160, designSpeed: nil, formation: "8辆编组", powerConfig: "6M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SYD01", category: "城际市域", maker: "制造商待核",
              opSpeed: 160, designSpeed: nil, formation: "10辆编组", powerConfig: "2M8T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SFD29", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 200, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SFD30", category: "城际市域", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 200, designSpeed: nil, formation: "7辆编组", powerConfig: "2M5T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NZJ1-7001新曙光", category: "出口与早期", maker: "戚墅堰机车车辆厂",
              opSpeed: 180, designSpeed: nil, formation: "11辆编组", powerConfig: "2M9T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NZJ2神州号", category: "出口与早期", maker: "戚墅堰机车车辆厂",
              opSpeed: 180, designSpeed: nil, formation: "12辆编组", powerConfig: "2M10T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NZJ2金轮号(单层)", category: "出口与早期", maker: "戚墅堰机车车辆厂",
              opSpeed: 160, designSpeed: nil, formation: "10辆编组", powerConfig: "2M8T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NZJ2金轮号(双层)", category: "出口与早期", maker: "戚墅堰机车车辆厂",
              opSpeed: 160, designSpeed: nil, formation: "8辆编组", powerConfig: "2M6T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "PTN01普天号", category: "出口与早期", maker: "制造商待核",
              opSpeed: 160, designSpeed: nil, formation: "8辆编组", powerConfig: "2M6T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NDJ3", category: "出口与早期", maker: "制造商待核",
              opSpeed: 160, designSpeed: nil, formation: "9辆编组", powerConfig: "2M7T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NDJ3N", category: "出口与早期", maker: "制造商待核",
              opSpeed: 150, designSpeed: nil, formation: "10辆编组", powerConfig: "2M8T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SFCF01", category: "磁悬浮", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 600, designSpeed: nil, formation: "编组待核", powerConfig: nil, capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "CF600", category: "磁悬浮", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 600, designSpeed: nil, formation: "5节编组", powerConfig: "5M", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "长客常导高速磁悬浮", category: "磁悬浮", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 600, designSpeed: nil, formation: "5节编组", powerConfig: "5M", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "长客高温超导高速磁悬浮", category: "磁悬浮", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 600, designSpeed: nil, formation: "8节编组", powerConfig: "8M", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "唐山高温超导高速磁悬浮", category: "磁悬浮", maker: "中车唐山机车车辆有限公司",
              opSpeed: 620, designSpeed: nil, formation: "5节编组", powerConfig: "5M", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SFCF03", category: "磁悬浮", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 600, designSpeed: nil, formation: "编组待核", powerConfig: nil, capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "KDZ1", category: "出口与早期", maker: "制造商待核",
              opSpeed: 140, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "KDZ1A春城号", category: "出口与早期", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 120, designSpeed: nil, formation: "6辆编组", powerConfig: "3M3T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "DDJ1大白鲨", category: "出口与早期", maker: "中车长春轨道客车股份有限公司",
              opSpeed: 210, designSpeed: nil, formation: "7辆编组", powerConfig: "1M6T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "DJJ1蓝箭", category: "出口与早期", maker: "中车株洲电力机车有限公司",
              opSpeed: 200, designSpeed: nil, formation: "7辆编组", powerConfig: "1M6T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "DJJ2中华之星", category: "出口与早期", maker: "中车株洲电力机车有限公司 / 中车大连机车车辆有限公司",
              opSpeed: 270, designSpeed: nil, formation: "11辆编组", powerConfig: "2M9T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "DJF2先锋", category: "出口与早期", maker: "中车南京浦镇车辆有限公司",
              opSpeed: 200, designSpeed: nil, formation: "6辆编组", powerConfig: "4M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "DJF1中原之星", category: "出口与早期", maker: "中车株洲电力机车有限公司",
              opSpeed: 200, designSpeed: nil, formation: "6辆编组", powerConfig: "4M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "DJF3长白山", category: "出口与早期", maker: "制造商待核",
              opSpeed: 210, designSpeed: nil, formation: "9辆编组", powerConfig: "6M3T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "自行公务动车GW97326", category: "出口与早期", maker: "制造商待核",
              opSpeed: 120, designSpeed: nil, formation: "1辆编组", powerConfig: "1M", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "自行公务动车JY98001", category: "出口与早期", maker: "制造商待核",
              opSpeed: 120, designSpeed: nil, formation: "1辆编组", powerConfig: "1M", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NZJ庐山号", category: "出口与早期", maker: "制造商待核",
              opSpeed: 120, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NZJ1-0001庐山号", category: "出口与早期", maker: "制造商待核",
              opSpeed: 120, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NZJ1-0002集通", category: "出口与早期", maker: "制造商待核",
              opSpeed: 120, designSpeed: nil, formation: "4辆编组", powerConfig: "2M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NYJ1九江号(SFD01)", category: "出口与早期", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 120, designSpeed: nil, formation: "6辆编组", powerConfig: "2M4T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NYJ1北亚号(SFD03)", category: "出口与早期", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 140, designSpeed: nil, formation: "7辆编组", powerConfig: "2M5T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NYJ1罕露号(SFD06)", category: "出口与早期", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 120, designSpeed: nil, formation: "6辆编组", powerConfig: "2M4T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NYJ1晋龙号(SFD07)", category: "出口与早期", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 140, designSpeed: nil, formation: "7辆编组", powerConfig: "2M5T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NYJ1罕露号(SFD08)", category: "出口与早期", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 120, designSpeed: nil, formation: "7辆编组", powerConfig: "2M5T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NYJ1北海号(SFD09)", category: "出口与早期", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 140, designSpeed: nil, formation: "7辆编组", powerConfig: "2M5T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NYJ1包神号(SFD12)", category: "出口与早期", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 120, designSpeed: nil, formation: "10辆编组", powerConfig: "2M8T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NYJ1罕露号(SFD15)", category: "出口与早期", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 120, designSpeed: nil, formation: "7辆编组", powerConfig: "2M5T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "KDZ2北亚号", category: "出口与早期", maker: "制造商待核",
              opSpeed: 140, designSpeed: nil, formation: "7辆编组", powerConfig: "2M5T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "天安1001", category: "出口与早期", maker: "制造商待核",
              opSpeed: 120, designSpeed: nil, formation: "1辆编组", powerConfig: "0.5M0.5T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "天安2001", category: "出口与早期", maker: "制造商待核",
              opSpeed: 120, designSpeed: nil, formation: "1辆编组", powerConfig: "1M", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "NYF1天安A0001/2(SFD13)", category: "出口与早期", maker: "制造商待核",
              opSpeed: 120, designSpeed: nil, formation: "2辆编组", powerConfig: "2M", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "SFD14天安A0003", category: "出口与早期", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 120, designSpeed: nil, formation: "1辆编组", powerConfig: "1M", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "TSD09三茂铁路", category: "出口与早期", maker: "制造商待核",
              opSpeed: 160, designSpeed: nil, formation: "5辆编组", powerConfig: "4M1T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
        .init(name: "GDJ1天驰(SFD10)", category: "出口与早期", maker: "中车青岛四方机车车辆股份有限公司",
              opSpeed: 200, designSpeed: nil, formation: "3辆编组", powerConfig: "1M2T", capacity: nil,
              note: "逐项补录：速度与动力配置为公开事实自有整理，速度口径（运营/设计/最高）待核，未核实字段留空。"),
    ]

    static let categories = ["复兴号", "和谐号", "城际市域", "出口与早期", "磁悬浮"]

    /// 输入完整车组号（如 CR400AF-2033 / CRH2A2001）提取型号：最长前缀匹配
    static func model(forEmu input: String) -> TrainModel? {
        let s = input.uppercased().replacingOccurrences(of: " ", with: "")
        return all.filter { s.hasPrefix($0.name) }
            .sorted { $0.name.count > $1.name.count }.first
    }

    static func isEmuNumber(_ input: String) -> Bool {
        let s = input.uppercased().replacingOccurrences(of: " ", with: "")
        // 型号后跟 -数字 或直接数字结尾
        guard let m = model(forEmu: s) else { return false }
        let rest = String(s.dropFirst(m.name.count))
        let digits = rest.hasPrefix("-") ? String(rest.dropFirst()) : rest
        return !digits.isEmpty && digits.allSatisfy { $0.isNumber }
    }

    /// 交路查到的车组号 → 车型图标用型号名。
    /// 特殊车组（有专属车头图）优先精确匹配，其次 S/Z/X/A 等变体归对应车型，
    /// 再其次最长前缀母型；都对不上时回退去尾号的型号串（系列线条图标按前缀识别）。
    static func iconModelName(forEmu emu: String) -> String {
        let compact = emu.uppercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
        let special: [String: String] = [
            "CR400BF0031": "CR400BF-0031",
            "CR400BFG0051": "CR400BFG-0051",
            "CR400BFZ0524": "CR400BF-Z-0524",
            "CR450AFJ0004": "CR450AF-J-0004",
            "CR450BFJ0005": "CR450BF-J-0005",
            "CR400BFJ0001": "CR400BF-J-0001",
            "CR400BFJ0002": "CR400BF-J-0002",
            "CR400BFJ0003": "CR400BF-J-0003",
            "CR400BFC5162": "CR400BF-C-5162",
            "CR200JC9101": "CR200JC-9101",
            "CRH380BJ0301": "CRH380BJ-0301",
            "CRH380BJA0504": "CRH380BJ-A-0504",
            "CRH5J0501": "CRH5J-0501", "CRH2J0205": "CRH2J-0205", "CRH2A2460": "CRH2A-2460",
            "CRH380AJ0201": "CRH380AJ", "CRH380AJ0202": "CRH380AJ",
            "CRH380AJ0203": "CRH380AJ", "CRH380AJ2808": "CRH380AJ",
            "CRH380AJ2818": "CRH380AJ",
            // AF-0251/0252～0259（公开口径 CRH380A-0251～0259 港铁动感号）；0205 为用户追加写法一并归此图
            "CRH380AF0251": "CRH380AF-0251", "CRH380A0251": "CRH380AF-0251",
            "CRH380AF0252": "CRH380AF-0251", "CRH380A0252": "CRH380AF-0251",
            "CRH380AF0253": "CRH380AF-0251", "CRH380A0253": "CRH380AF-0251",
            "CRH380AF0254": "CRH380AF-0251", "CRH380A0254": "CRH380AF-0251",
            "CRH380AF0255": "CRH380AF-0251", "CRH380A0255": "CRH380AF-0251",
            "CRH380AF0256": "CRH380AF-0251", "CRH380A0256": "CRH380AF-0251",
            "CRH380AF0257": "CRH380AF-0251", "CRH380A0257": "CRH380AF-0251",
            "CRH380AF0258": "CRH380AF-0251", "CRH380A0258": "CRH380AF-0251",
            "CRH380AF0259": "CRH380AF-0251", "CRH380A0259": "CRH380AF-0251",
            "CRH380AF0205": "CRH380AF-0251", "CRH380A0205": "CRH380AF-0251",
        ]
        if let hit = special[compact] { return hit }
        var base = compact
        while let last = base.last, last.isNumber { base.removeLast() }
        let variants: [String: String] = [
            "CR450AFA": "CR450AF-A", "CR450BFA": "CR450BF-A",
            "CR400AFA": "CR400AF-A", "CR400AFZ": "CR400AF-Z",
            "CR400BFA": "CR400BF-A", "CR400BFZ": "CR400BF-Z",
            "CR400BFS": "CR400BF-S", "CR400BFX": "CR400BF-X",
            "CR400BFC": "CR400BF-C", "CR400BFG": "CR400BF-G", "CR400BFB": "CR400BF-B",
            "CR400AFX": "CR400AF-X", "CR400AFS": "CR400AF-S",
            "CR400AFBS": "CR400AF-BS", "CR400AFAE": "CR400AF-AE", "CR400AFEX": "CR400AF-EX",
            "CR300BFH": "CR300BF-H", "CR300AFH": "CR300AF-H(2.0)",
            "CR200JC": "CR200J-C", "CR200JH": "CR200J-H", "LCR200J3B": "LCR200J3-B",
            "CR200J3B": "CR200J3-B", "CR200J1D": "CR200J1-D",
            "CR200JSG": "CR200JS-G", "CR200JGB": "CR200JG-B(2.0)",
            "CR200JSA": "CR200JS-A(2.0)", "CR200JA": "CR200J-A",
            "CRH380BG": "CRH380BG", "CRH380AN": "CRH380AN",
            "CRH5J": "CRH5J-0501", "CJ6F": "CJ6F",
            "CRH1AA": "CRH1A-A", "CRH6AA": "CRH6A-A", "CRH6FA": "CRH6F-A",
        ]
        if let hit = variants[base] { return hit }
        if all.contains(where: { $0.name == base }) { return base }
        if let m = model(forEmu: emu) { return m.name }
        return base.isEmpty ? emu : base
    }
}


enum TrainModelHistory {
    static let key = "ttModelHistory"
    static func all() -> [String] { UserDefaults.standard.stringArray(forKey: key) ?? [] }
    static func record(_ name: String) {
        var list = all().filter { $0 != name }; list.insert(name, at: 0)
        UserDefaults.standard.set(Array(list.prefix(30)), forKey: key)
    }
    static func clear() { UserDefaults.standard.removeObject(forKey: key) }
}
enum TrainModelImage {
    static var dir: URL {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("model-images", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    static func url(_ name: String) -> URL { dir.appendingPathComponent(name + ".jpg") }
    static func image(_ name: String) -> UIImage? {
        guard let data = try? Data(contentsOf: url(name)) else { return nil }
        return UIImage(data: data)
    }
    static func save(_ img: UIImage, name: String) {
        let maxSide: CGFloat = 1600
        let scale = min(1, maxSide / max(img.size.width, img.size.height))
        let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
        let out = UIGraphicsImageRenderer(size: size).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
        try? out.jpegData(compressionQuality: 0.85)?.write(to: url(name))
    }
    static func remove(_ name: String) { try? FileManager.default.removeItem(at: url(name)) }
    // 照片备注：与照片同存本机，按车型名存 UserDefaults 字典
    static let noteKey = "ttModelImageNotes"
    static func note(_ name: String) -> String {
        (UserDefaults.standard.dictionary(forKey: noteKey) as? [String: String])?[name] ?? ""
    }
    static func saveNote(_ text: String, name: String) {
        var dict = (UserDefaults.standard.dictionary(forKey: noteKey) as? [String: String]) ?? [:]
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { dict.removeValue(forKey: name) } else { dict[name] = trimmed }
        UserDefaults.standard.set(dict, forKey: noteKey)
    }
}
struct TrainModelHistoryView: View {
    @State private var names = TrainModelHistory.all()
    var body: some View {
        List {
            if names.isEmpty {
                Text("暂无历史记录").foregroundColor(.secondary)
            }
            ForEach(names, id: \.self) { name in
                if let m = TrainModelData.all.first(where: { $0.name == name }) {
                    NavigationLink { TrainModelDetailView(model: m, emuNumber: nil) } label: {
                        HStack(spacing: 10) {
                        TrainModelIconView(modelName: m.name, size: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.name).font(.headline).foregroundColor(ttModelNameColor(m.name))
                            Text(m.paramLine).font(.caption).foregroundColor(.secondary)
                        }
                        }
                    }
                }
            }
        }
        .navigationTitle("历史记录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("清空", role: .destructive) { TrainModelHistory.clear(); names = [] }
                    .disabled(names.isEmpty)
            }
        }
        .onAppear { names = TrainModelHistory.all() }
    }
}


// MARK: - 车型线条图标（自画，按系列区分车头形态，透明底）

struct TrainModelIconView: View {
    let modelName: String
    var size: CGFloat = 48
    @Environment(\.colorScheme) private var colorScheme

    private var series: (key: String, accent: Color, margin: CGFloat, top: CGFloat,
                         windshield: Int, lights: Int, nose: Int) {
        let n = modelName.uppercased()
        switch true {
        case n.hasPrefix("CR450AF"): return ("CR450AF 系列", .red, 16, 11, 0, 0, 0)
        case n.hasPrefix("CR450BF"): return ("CR450BF 系列", .cyan, 16, 11, 0, 0, 1)
        case n == "CR400AF-EX": return ("CR400AF-EX 专属图", .red, 17, 12, 0, 0, 0)
        case n.hasPrefix("CR400AF"): return ("CR400AF 系列", .red, 17, 12, 0, 0, 0)
        case n == "CR400BF-GX": return ("CR400BF-GX 专属图", .orange, 15, 13, 0, 1, 1)
        case n.hasPrefix("CR400BF"): return ("CR400BF 系列", .orange, 15, 13, 0, 1, 1)
        case n.hasPrefix("CR300"): return ("CR300 系列", .blue, 18, 15, 0, 2, 0)
        case n.hasPrefix("CR200J"): return ("CR200J 系列", .green, 14, 16, 1, 1, 3)
        case n.hasPrefix("CRH380A"): return ("CRH380A 系列", .blue, 19, 11, 2, 2, 2)
        case n.hasPrefix("CRH380B"): return ("CRH380B 系列", .red, 16, 13, 0, 2, 1)
        case n.hasPrefix("CRH380C"): return ("CRH380C 系列", .purple, 16, 12, 2, 1, 1)
        case n.hasPrefix("CRH380D"): return ("CRH380D 系列", .teal, 18, 12, 2, 0, 2)
        case n.hasPrefix("CRH1"): return ("CRH1 系列", .blue, 15, 16, 1, 2, 3)
        case n.hasPrefix("CRH2"): return ("CRH2 系列", .cyan, 20, 12, 2, 2, 2)
        case n.hasPrefix("CRH3"): return ("CRH3 系列", .red, 17, 14, 2, 1, 3)
        case n.hasPrefix("CRH5"): return ("CRH5 系列", .indigo, 14, 15, 1, 2, 1)
        case n.hasPrefix("CRH6"): return ("CRH6 系列", .teal, 13, 15, 3, 2, 3)
        case n.hasPrefix("CJ"): return ("CJ 城际系列", .orange, 16, 16, 3, 1, 1)
        default: return ("动车组", .gray, 17, 13, 0, 2, 0)
        }
    }
    var seriesName: String { series.key }

    var body: some View {
        if let key = TrainModelData.headImages[modelName],
           let img = UIImage(named: "ModelHead-\(key).webp") {
            Image(uiImage: img).resizable().interpolation(.high).antialiased(true).scaledToFit()
                .frame(width: size, height: size)
                .accessibilityLabel("\(modelName)车头图")
        } else {
            lineIcon
        }
    }

    private var lineIcon: some View {
        Canvas { ctx, sz in
            let k = sz.width / 100
            let line = colorScheme == .dark ? Color.white : Color.black
            let accent = series.accent
            let m = series.margin, top = series.top
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * k, y: y * k) }
            func stroke(_ path: Path, _ color: Color, _ width: CGFloat = 3) {
                ctx.stroke(path, with: .color(color),
                           style: StrokeStyle(lineWidth: width * k, lineCap: .round, lineJoin: .round))
            }
            // 车体轮廓
            var body = Path()
            body.move(to: pt(m + 8, 88))
            body.addLine(to: pt(m + 2, 62))
            body.addQuadCurve(to: pt(m + 6, top + 12), control: pt(m, top + 34))
            body.addQuadCurve(to: pt(50, top), control: pt(m + 14, top))
            body.addQuadCurve(to: pt(94 - m, top + 12), control: pt(86 - m, top))
            body.addQuadCurve(to: pt(98 - m, 62), control: pt(100 - m, top + 34))
            body.addLine(to: pt(92 - m, 88))
            body.addQuadCurve(to: pt(50, 92), control: pt(50, 90))
            body.closeSubpath()
            ctx.fill(body, with: .color(line.opacity(0.04)))
            stroke(body, line, 3.4)
            // 顶部小天线/受电弓基座
            var ant = Path()
            ant.move(to: pt(50, top)); ant.addLine(to: pt(50, top - 5))
            ant.move(to: pt(45, top - 5)); ant.addLine(to: pt(55, top - 5))
            stroke(ant, line, 2.4)
            // 前挡风玻璃
            var glass = Path()
            switch series.windshield {
            case 1: // 分体两片（动力集中/CRH1/CRH5）
                for side in [0, 1] {
                    let x0: CGFloat = side == 0 ? m + 9 : 52
                    let x1: CGFloat = side == 0 ? 48 : 91 - m
                    glass.move(to: pt(x0, top + 16))
                    glass.addLine(to: pt(x1, top + 16))
                    glass.addLine(to: pt(x1 - (side == 0 ? 2 : -2), top + 34))
                    glass.addLine(to: pt(x0 + (side == 0 ? 2 : -2), top + 34))
                    glass.closeSubpath()
                }
            case 2: // 楔形尖头（380A/D、CRH2/3）
                glass.move(to: pt(m + 10, top + 13))
                glass.addQuadCurve(to: pt(90 - m, top + 13), control: pt(50, top + 7))
                glass.addQuadCurve(to: pt(50, top + 38), control: pt(72, top + 30))
                glass.addQuadCurve(to: pt(m + 10, top + 13), control: pt(28, top + 30))
                glass.closeSubpath()
            case 3: // 城际大玻璃 + 中柱
                glass.move(to: pt(m + 7, top + 14))
                glass.addLine(to: pt(93 - m, top + 14))
                glass.addLine(to: pt(90 - m, top + 38))
                glass.addLine(to: pt(m + 10, top + 38))
                glass.closeSubpath()
                glass.move(to: pt(50, top + 14)); glass.addLine(to: pt(50, top + 38))
            default: // 宽弧形（复兴号/380B）
                glass.move(to: pt(m + 9, top + 15))
                glass.addQuadCurve(to: pt(91 - m, top + 15), control: pt(50, top + 8))
                glass.addQuadCurve(to: pt(50, top + 36), control: pt(74, top + 34))
                glass.addQuadCurve(to: pt(m + 9, top + 15), control: pt(26, top + 34))
                glass.closeSubpath()
            }
            ctx.fill(glass, with: .color(line.opacity(0.10)))
            stroke(glass, line, 2.8)
            // 车灯
            switch series.lights {
            case 0: // 顶部三灯
                for dx in [-9.0, 0.0, 9.0] {
                    let c = CGRect(x: (50 + dx - 3) * k, y: (top + 3) * k, width: 6 * k, height: 6 * k)
                    ctx.stroke(Path(ellipseIn: c), with: .color(accent), lineWidth: 2.4 * k)
                }
            case 1: // 顶部灯带
                var bar = Path()
                bar.move(to: pt(38, top + 6)); bar.addLine(to: pt(62, top + 6))
                stroke(bar, accent, 4)
            default: // 两侧圆灯
                for cx in [m + 11, 89 - m] {
                    let c = CGRect(x: (cx - 4) * k, y: 58 * k, width: 8 * k, height: 8 * k)
                    ctx.stroke(Path(ellipseIn: c), with: .color(accent), lineWidth: 2.6 * k)
                }
            }
            // 鼻部线条 / 涂装带
            var nose = Path()
            switch series.nose {
            case 0: // V 形红线（AF/CR300）
                nose.move(to: pt(m + 13, 50))
                nose.addQuadCurve(to: pt(50, 68), control: pt(34, 64))
                nose.addQuadCurve(to: pt(87 - m, 50), control: pt(66, 64))
            case 1: // 横贯涂装带
                nose.move(to: pt(m + 5, 56))
                nose.addQuadCurve(to: pt(95 - m, 56), control: pt(50, 62))
            case 2: // 尖头中线
                nose.move(to: pt(50, top + 36)); nose.addLine(to: pt(50, 78))
                nose.move(to: pt(m + 12, 62))
                nose.addQuadCurve(to: pt(88 - m, 62), control: pt(50, 74))
            default: // 方正格栅（CR200J/CRH1/3/6）
                nose.move(to: pt(m + 12, 60)); nose.addLine(to: pt(88 - m, 60))
                nose.move(to: pt(m + 12, 68)); nose.addLine(to: pt(88 - m, 68))
                nose.move(to: pt(50, 60)); nose.addLine(to: pt(50, 68))
            }
            stroke(nose, accent, 3)
            // 下部裙板与车钩盖
            var skirt = Path()
            skirt.move(to: pt(m + 7, 80))
            skirt.addQuadCurve(to: pt(93 - m, 80), control: pt(50, 84))
            skirt.move(to: pt(38, 74))
            skirt.addQuadCurve(to: pt(62, 74), control: pt(50, 70))
            skirt.addQuadCurve(to: pt(38, 74), control: pt(50, 80))
            stroke(skirt, line, 2.4)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("\(seriesName)线条图标")
    }
}

// MARK: - 车型检索页（轻地铁「车型检索」同款形态，纯文字）

struct TrainModelListView: View {
    @State private var search = ""

    private var filtered: [TrainModel] {
        let q = search.trimmingCharacters(in: .whitespaces).uppercased()
        if q.isEmpty { return TrainModelData.all }
        return TrainModelData.all.filter {
            $0.name.uppercased().contains(q) || $0.maker.contains(search) || $0.category.contains(search)
                || ($0.note?.contains(search) ?? false)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 顶部搜索框（液态玻璃单层）
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("搜型号或车组号，如 CR400AF / CRH2A2001", text: $search)
                        .autocapitalization(.allCharacters)
                        .disableAutocorrection(true)
                    if !search.isEmpty {
                        Button { search = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .ttGlassCard(cornerRadius: 12)

                // 完整车组号：提取型号直达详情并可查运用
                if TrainModelData.isEmuNumber(search),
                   let m = TrainModelData.model(forEmu: search) {
                    NavigationLink {
                        TrainModelDetailView(model: m,
                                             emuNumber: search.trimmingCharacters(in: .whitespaces).uppercased())
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(search.trimmingCharacters(in: .whitespaces).uppercased())
                                    .font(.headline)
                                    .foregroundColor(ttModelNameColor(search))
                                Text("车型 \(m.name) · 点进看参数与近期运用")
                                    .font(.subheadline).foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        .padding()
                        .ttSolidCard()
                    }
                    .buttonStyle(.plain)
                }

                ForEach(TrainModelData.categories, id: \.self) { cat in
                    let rows = filtered.filter { $0.category == cat }
                    if !rows.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(cat).font(.subheadline).foregroundColor(.secondary)
                            VStack(spacing: 0) {
                                ForEach(Array(rows.enumerated()), id: \.element.id) { idx, m in
                                    NavigationLink {
                                        TrainModelDetailView(model: m, emuNumber: nil)
                                    } label: {
                                        HStack(alignment: .center, spacing: 12) {
                                            TrainModelIconView(modelName: m.name, size: 46)
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(m.name).font(.headline).foregroundColor(ttModelNameColor(m.name))
                                                Text(m.maker)
                                                    .font(.subheadline).foregroundColor(.secondary)
                                                Text(m.paramLine)
                                                    .font(.subheadline).foregroundColor(.secondary)
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right")
                                                .font(.caption).foregroundColor(.secondary)
                                        }
                                        .padding(.vertical, 12)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    if idx < rows.count - 1 { Divider() }
                                }
                            }
                            .padding(.horizontal)
                            .ttSolidCard()
                        }
                    }
                }

                if filtered.isEmpty {
                    Text("未收录该型号。本批收录主力型号 \(TrainModelData.all.count) 型，长尾型号后续批次补充。")
                        .font(.subheadline).foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .ttSolidCard()
                }

                Text(TrainModelData.coverageNote)
                    .font(.caption).foregroundColor(.secondary)
            }
            .padding()
            .ttReadableWidth(1180)
        }
        .ttPageBackground()
        .navigationTitle("车型检索")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { TrainModelHistoryView() } label: {
                    Image(systemName: "clock.arrow.circlepath")
                }
                .accessibilityLabel("历史记录")
            }
        }
    }
}

// MARK: - 车型详情（参数分组表，纯文字）

struct TrainModelDetailView: View {
    let model: TrainModel
    let emuNumber: String?
    @State private var sightings: [Sighting] = []
    @State private var loading = false
    @State private var errorText: String? = nil
    @State private var queried = false
    @State private var photoItem: PhotosPickerItem?
    @State private var imageRefresh = 0
    @State private var editingNote = false
    @State private var noteDraft = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let img = TrainModelImage.image(model.name) {
                    VStack(alignment: .leading, spacing: 6) {
                        Image(uiImage: img).resizable().scaledToFit()
                            .frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        let photoNote = TrainModelImage.note(model.name)
                        if !photoNote.isEmpty {
                            Text(photoNote)
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        HStack(spacing: 16) {
                            Button(photoNote.isEmpty ? "添加备注" : "编辑备注") {
                                noteDraft = photoNote; editingNote = true
                            }
                            Spacer()
                            Button("删除图片", role: .destructive) {
                                TrainModelImage.remove(model.name)
                                TrainModelImage.saveNote("", name: model.name)
                                imageRefresh += 1
                            }
                        }.font(.caption)
                    }
                    .id(imageRefresh)
                }
                HStack(alignment: .center, spacing: 16) {
                    VStack(spacing: 4) {
                        TrainModelIconView(modelName: model.name, size: 104)
                        Text(TrainModelIconView(modelName: model.name).seriesName)
                            .font(.caption2).foregroundColor(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.name).font(.title2).bold().foregroundColor(ttModelNameColor(model.name))
                        Text("\(model.category) · \(model.maker)")
                            .font(.subheadline).foregroundColor(.secondary)
                        if let note = model.note {
                            Text(note).font(.subheadline).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                VStack(alignment: .leading, spacing: 8) {
                    Text("车型介绍").font(.subheadline).foregroundColor(.secondary)
                    Text(model.introduction)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("介绍参考公开资料自有整理，参数以实车与运营单位公布为准。")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                paramGroup("性能", rows: [
                    ("运营速度", "\(model.opSpeed) km/h"),
                    ("设计速度", model.designSpeed.map { "\($0) km/h" }),
                    ("编组", model.formation),
                    ("动力配置", model.powerConfig),
                ])
                paramGroup("载客", rows: [
                    ("定员", model.capacity.map { "\($0) 人" }),
                ])
                paramGroup("基本信息", rows: [
                    ("类别", model.category),
                    ("制造商", model.maker),
                    ("用途", model.purpose),
                    ("常见配属路局", EmuAssignmentData.bureaus(forModel: model.name)),
                ])

                // 同系列相关车型
                let related = TrainModelData.all.filter {
                    $0.category == model.category && $0.name != model.name
                        && String($0.name.prefix(6)) == String(model.name.prefix(6))
                }
                if !related.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("同系列车型").font(.subheadline).foregroundColor(.secondary)
                        VStack(spacing: 0) {
                            ForEach(Array(related.enumerated()), id: \.element.id) { idx, m in
                                NavigationLink {
                                    TrainModelDetailView(model: m, emuNumber: nil)
                                } label: {
                                    HStack(spacing: 10) {
                                        TrainModelIconView(modelName: m.name, size: 36)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(m.name).font(.headline).foregroundColor(ttModelNameColor(m.name))
                                            Text(m.paramLine)
                                                .font(.caption).foregroundColor(.secondary)
                                        }
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                            .font(.caption).foregroundColor(.secondary)
                                    }
                                    .padding(.vertical, 10)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                if idx < related.count - 1 { Divider() }
                            }
                        }
                        .padding(.horizontal)
                        .ttSolidCard()
                    }
                }

                // 车组运用（接现有交路数据源，联网）
                VStack(alignment: .leading, spacing: 10) {
                    Text(emuNumber.map { "车组 \($0) 近期运用" } ?? "该车型近期运用")
                        .font(.subheadline).bold()
                    // 查询中保留原列表不塌陷，避免卡片高度骤变把按钮弹走；
                    // 首次查询无列表时用定高占位行，按钮位置全程恒定
                    if !sightings.isEmpty {
                        ForEach(Array(sightings.prefix(15))) { s in
                            HStack {
                                Text(s.dateText).font(.caption).foregroundColor(.secondary)
                                Spacer()
                                Text(s.emuDisplay).font(.caption).foregroundColor(.secondary)
                                Text(s.trainNo).font(.subheadline)
                                RoutingLinkChip(code: s.trainNo,
                                                date: RoutingChain.date(fromRecordText: s.date))
                            }
                        }
                        .opacity(loading ? 0.45 : 1)
                    } else if loading {
                        HStack { ProgressView(); Text("正在查询运用…").foregroundColor(.secondary) }
                            .frame(height: 24)
                    } else if let errorText = errorText {
                        Text(errorText).font(.subheadline).foregroundColor(.secondary)
                    } else if queried {
                        Text("暂未查到运用记录。").font(.subheadline).foregroundColor(.secondary)
                    }
                    HStack(spacing: 10) {
                        Button(queried ? "重新查询运用" : "查询近期运用") { querySightings() }
                            .ttProminentButton()
                            .disabled(loading)
                        if loading && !sightings.isEmpty {
                            ProgressView()
                            Text("正在查询…").font(.caption).foregroundColor(.secondary)
                        }
                    }
                    .frame(height: 38)
                    Text("运用记录联网查询，仅供参考；车型参数离线可用。")
                        .font(.caption2).foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .ttSolidCard()

                Text(TrainModelData.coverageNote)
                    .font(.caption).foregroundColor(.secondary)
            }
            .padding()
            .ttReadableWidth(1180)
        }
        .ttPageBackground()
        .navigationTitle(model.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Image(systemName: "photo.badge.plus")
                }
                .accessibilityLabel("添加图片")
            }
        }
        .sheet(isPresented: $editingNote) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 12) {
                    Text("为这张 \(model.name) 照片添加备注，备注只存本机。")
                        .font(.subheadline).foregroundColor(.secondary)
                    TextEditor(text: $noteDraft)
                        .frame(minHeight: 140)
                        .padding(8)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.3)))
                    if !TrainModelImage.note(model.name).isEmpty {
                        Button("清空备注", role: .destructive) { noteDraft = "" }
                    }
                    Spacer()
                }
                .padding()
                .navigationTitle("照片备注")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消") { editingNote = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            TrainModelImage.saveNote(noteDraft, name: model.name)
                            imageRefresh += 1; editingNote = false
                        }.bold()
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .onAppear { TrainModelHistory.record(model.name) }
        .onChange(of: photoItem) { item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    await MainActor.run {
                        TrainModelImage.save(img, name: model.name); imageRefresh += 1
                        noteDraft = TrainModelImage.note(model.name); editingNote = true
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func paramGroup(_ title: String, rows: [(String, String?)]) -> some View {
        let visible = rows.filter { $0.1 != nil }
        if !visible.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.subheadline).foregroundColor(.secondary)
                VStack(spacing: 0) {
                    ForEach(Array(visible.enumerated()), id: \.offset) { idx, row in
                        HStack {
                            Text(row.0).foregroundColor(.secondary)
                            Spacer()
                            Text(row.1 ?? "")
                        }
                        .padding(.vertical, 10)
                        if idx < visible.count - 1 { Divider() }
                    }
                }
                .padding(.horizontal)
                .ttSolidCard()
            }
        }
    }

    private func querySightings() {
        // 状态切换禁用隐式动画，防列表/按钮跳版弹动
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) { loading = true; errorText = nil; queried = true }
        let target = emuNumber ?? model.name
        Task {
            var result: [Sighting]? = nil
            var failure: String? = nil
            do {
                result = try await RailService.shared.sightings(emu: target)
            } catch {
                failure = "查询失败：\(error.localizedDescription)"
            }
            var t2 = Transaction(); t2.disablesAnimations = true
            withTransaction(t2) {
                if let result { sightings = result }
                errorText = failure
                loading = false
            }
        }
    }
}
