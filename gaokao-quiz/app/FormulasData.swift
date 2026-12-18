import Foundation

struct FormulaItem: Identifiable {
    let id = UUID()
    var subject: String   // math | physics | chemistry
    var category: String
    var name: String
    var formula: String   // 含 $...$
    var note: String
}

enum FormulaHandbook {
    static let items: [FormulaItem] = [
        // MARK: 数学
        .init(subject: "math", category: "函数与导数", name: "二次函数顶点式", formula: "$y=a(x-h)^2+k$", note: "顶点 $(h,k)$，对称轴 $x=h$"),
        .init(subject: "math", category: "函数与导数", name: "求根公式", formula: "$x=\\frac{-b\\pm\\sqrt{b^2-4ac}}{2a}$", note: "判别式 $\\Delta=b^2-4ac$"),
        .init(subject: "math", category: "函数与导数", name: "对数换底", formula: "$\\log_a b=\\frac{\\ln b}{\\ln a}$", note: "$a>0$，$a\\neq1$，$b>0$"),
        .init(subject: "math", category: "函数与导数", name: "指数对数互化", formula: "$a^x=N\\Leftrightarrow x=\\log_a N$", note: "注意定义域"),
        .init(subject: "math", category: "函数与导数", name: "基本导数", formula: "$(x^n)'=nx^{n-1}$，$(e^x)'=e^x$，$(\\ln x)'=\\frac{1}{x}$", note: "$(\\sin x)'=\\cos x$，$(\\cos x)'=-\\sin x$"),
        .init(subject: "math", category: "三角函数", name: "同角关系", formula: "$\\sin^2\\alpha+\\cos^2\\alpha=1$，$\\tan\\alpha=\\frac{\\sin\\alpha}{\\cos\\alpha}$", note: ""),
        .init(subject: "math", category: "三角函数", name: "两角和差", formula: "$\\sin(\\alpha\\pm\\beta)=\\sin\\alpha\\cos\\beta\\pm\\cos\\alpha\\sin\\beta$", note: "$\\cos(\\alpha\\pm\\beta)=\\cos\\alpha\\cos\\beta\\mp\\sin\\alpha\\sin\\beta$"),
        .init(subject: "math", category: "三角函数", name: "二倍角", formula: "$\\sin2\\alpha=2\\sin\\alpha\\cos\\alpha$，$\\cos2\\alpha=2\\cos^2\\alpha-1$", note: "$\\cos2\\alpha=1-2\\sin^2\\alpha$"),
        .init(subject: "math", category: "三角函数", name: "正弦定理", formula: "$\\frac{a}{\\sin A}=\\frac{b}{\\sin B}=\\frac{c}{\\sin C}=2R$", note: "$R$ 为外接圆半径"),
        .init(subject: "math", category: "三角函数", name: "余弦定理", formula: "$c^2=a^2+b^2-2ab\\cos C$", note: "求角：$\\cos C=\\frac{a^2+b^2-c^2}{2ab}$"),
        .init(subject: "math", category: "数列", name: "等差数列", formula: "$a_n=a_1+(n-1)d$，$S_n=\\frac{n(a_1+a_n)}{2}$", note: ""),
        .init(subject: "math", category: "数列", name: "等比数列", formula: "$a_n=a_1q^{n-1}$，$S_n=\\frac{a_1(1-q^n)}{1-q}$", note: "$q\\neq1$；$q=1$ 时 $S_n=na_1$"),
        .init(subject: "math", category: "向量", name: "数量积", formula: "$\\vec{a}\\cdot\\vec{b}=|\\vec{a}||\\vec{b}|\\cos\\theta=x_1x_2+y_1y_2$", note: "垂直：$\\vec{a}\\cdot\\vec{b}=0$"),
        .init(subject: "math", category: "解析几何", name: "两点距离与斜率", formula: "$|AB|=\\sqrt{(x_2-x_1)^2+(y_2-y_1)^2}$，$k=\\frac{y_2-y_1}{x_2-x_1}$", note: ""),
        .init(subject: "math", category: "解析几何", name: "点到直线距离", formula: "$d=\\frac{|Ax_0+By_0+C|}{\\sqrt{A^2+B^2}}$", note: "直线 $Ax+By+C=0$"),
        .init(subject: "math", category: "解析几何", name: "椭圆与双曲线", formula: "$\\frac{x^2}{a^2}+\\frac{y^2}{b^2}=1$，$\\frac{x^2}{a^2}-\\frac{y^2}{b^2}=1$", note: "椭圆 $c^2=a^2-b^2$；双曲线 $c^2=a^2+b^2$"),
        .init(subject: "math", category: "解析几何", name: "抛物线", formula: "$y^2=2px$，焦点 $(\\frac{p}{2},0)$，准线 $x=-\\frac{p}{2}$", note: "$p>0$"),
        .init(subject: "math", category: "概率统计", name: "古典概型与条件概率", formula: "$P(A)=\\frac{m}{n}$，$P(B|A)=\\frac{P(AB)}{P(A)}$", note: ""),
        .init(subject: "math", category: "概率统计", name: "二项分布", formula: "$P(X=k)=C_n^k p^k(1-p)^{n-k}$，$E(X)=np$", note: "$D(X)=np(1-p)$"),
        .init(subject: "math", category: "概率统计", name: "方差", formula: "$D(X)=\\sum_{i=1}^{n}(x_i-\\bar{x})^2 p_i$", note: "或 $D(X)=E(X^2)-[E(X)]^2$"),
        .init(subject: "math", category: "立体几何", name: "球与锥体体积", formula: "$V_{球}=\\frac{4}{3}\\pi R^3$，$V_{锥}=\\frac{1}{3}Sh$", note: "球表面积 $S=4\\pi R^2$"),
        .init(subject: "math", category: "不等式", name: "基本不等式", formula: "$\\frac{a+b}{2}\\geq\\sqrt{ab}$（$a,b>0$）", note: "一正二定三相等"),
        .init(subject: "math", category: "复数", name: "复数模", formula: "$z=a+bi$，$|z|=\\sqrt{a^2+b^2}$，$i^2=-1$", note: "共轭 $\\bar{z}=a-bi$"),
        // MARK: 物理
        .init(subject: "physics", category: "运动学", name: "匀变速直线运动", formula: "$v=v_0+at$，$x=v_0t+\\frac{1}{2}at^2$，$v^2-v_0^2=2ax$", note: "平均速度 $\\bar{v}=\\frac{v_0+v}{2}$"),
        .init(subject: "physics", category: "运动学", name: "自由落体与竖直上抛", formula: "$h=\\frac{1}{2}gt^2$，$v=gt$；上抛 $v=v_0-gt$", note: "取向上为正时 $a=-g$"),
        .init(subject: "physics", category: "运动学", name: "平抛运动", formula: "$x=v_0t$，$y=\\frac{1}{2}gt^2$，$v_y=gt$", note: "合速度 $v=\\sqrt{v_0^2+v_y^2}$"),
        .init(subject: "physics", category: "牛顿定律", name: "牛顿第二定律", formula: "$\\vec{F}_{合}=m\\vec{a}$", note: "方向与合外力相同"),
        .init(subject: "physics", category: "牛顿定律", name: "摩擦力", formula: "$f=\\mu F_N$（滑动），$0\\leq f_{静}\\leq f_{max}$", note: "静摩擦大小由平衡/动力学决定"),
        .init(subject: "physics", category: "曲线运动", name: "圆周运动", formula: "$v=\\omega r=\\frac{2\\pi r}{T}$，$a_n=\\frac{v^2}{r}=\\omega^2 r$", note: "向心力 $F_n=m\\frac{v^2}{r}$"),
        .init(subject: "physics", category: "万有引力", name: "万有引力定律", formula: "$F=G\\frac{Mm}{r^2}$", note: "卫星：$G\\frac{Mm}{r^2}=m\\frac{v^2}{r}$"),
        .init(subject: "physics", category: "万有引力", name: "第一宇宙速度", formula: "$v_1=\\sqrt{gR}\\approx7.9\\ \\mathrm{km/s}$", note: "环绕速度随轨道半径增大而减小"),
        .init(subject: "physics", category: "能量", name: "功与功率", formula: "$W=Fx\\cos\\alpha$，$P=\\frac{W}{t}=Fv\\cos\\alpha$", note: ""),
        .init(subject: "physics", category: "能量", name: "动能定理", formula: "$W_{合}=\\frac{1}{2}mv_2^2-\\frac{1}{2}mv_1^2$", note: "适用于变力做功"),
        .init(subject: "physics", category: "能量", name: "机械能守恒", formula: "$\\frac{1}{2}mv_1^2+mgh_1=\\frac{1}{2}mv_2^2+mgh_2$", note: "只有重力/弹力做功"),
        .init(subject: "physics", category: "动量", name: "动量定理与守恒", formula: "$\\vec{p}=m\\vec{v}$，$\\vec{F}t=\\Delta\\vec{p}$，$m_1v_1+m_2v_2=m_1v_1'+m_2v_2'$", note: "注意正方向"),
        .init(subject: "physics", category: "电场", name: "库仑定律与电场强度", formula: "$F=k\\frac{q_1q_2}{r^2}$，$E=\\frac{F}{q}=k\\frac{Q}{r^2}$", note: "匀强电场 $E=\\frac{U}{d}$"),
        .init(subject: "physics", category: "电场", name: "电势与电势能", formula: "$\\varphi=\\frac{E_p}{q}$，$W_{AB}=qU_{AB}=q(\\varphi_A-\\varphi_B)$", note: "沿电场线电势降低"),
        .init(subject: "physics", category: "电路", name: "欧姆定律与电功率", formula: "$I=\\frac{U}{R}$，$P=UI=I^2R=\\frac{U^2}{R}$", note: "纯电阻电路三式等价"),
        .init(subject: "physics", category: "电路", name: "闭合电路欧姆定律", formula: "$I=\\frac{E}{R+r}$，$U_{路端}=E-Ir$", note: ""),
        .init(subject: "physics", category: "磁场", name: "安培力与洛伦兹力", formula: "$F=BIL\\sin\\theta$，$f=qvB\\sin\\theta$", note: "洛伦兹力不做功"),
        .init(subject: "physics", category: "磁场", name: "带电粒子圆周运动", formula: "$qvB=m\\frac{v^2}{r}$，$r=\\frac{mv}{qB}$，$T=\\frac{2\\pi m}{qB}$", note: "周期与速度无关"),
        .init(subject: "physics", category: "电磁感应", name: "法拉第电磁感应定律", formula: "$E=n\\frac{\\Delta\\Phi}{\\Delta t}$，切割 $E=BLv$", note: "楞次定律判方向"),
        .init(subject: "physics", category: "交流电", name: "正弦交流电", formula: "$e=E_m\\sin\\omega t$，$U=\\frac{U_m}{\\sqrt{2}}$", note: "有效值用于功率计算"),
        .init(subject: "physics", category: "热学", name: "理想气体状态方程", formula: "$\\frac{p_1V_1}{T_1}=\\frac{p_2V_2}{T_2}$，$pV=nRT$", note: "$T$ 为热力学温度"),
        .init(subject: "physics", category: "热学", name: "热力学第一定律", formula: "$\\Delta U=W+Q$", note: "外界对气体做功 $W>0$，吸热 $Q>0$"),
        .init(subject: "physics", category: "光学与原子", name: "折射与光子能量", formula: "$n=\\frac{\\sin\\theta_1}{\\sin\\theta_2}=\\frac{c}{v}$，$E=h\\nu$", note: "光电效应 $E_k=h\\nu-W_0$"),
        // MARK: 化学
        .init(subject: "chemistry", category: "物质的量", name: "物质的量", formula: "$n=\\frac{m}{M}=\\frac{N}{N_A}=\\frac{V}{V_m}=cV$", note: "气体摩尔体积 $V_m\\approx22.4\\ \\mathrm{L/mol}$（标准状况）"),
        .init(subject: "chemistry", category: "物质的量", name: "物质的量浓度", formula: "$c=\\frac{n}{V}$，稀释 $c_1V_1=c_2V_2$", note: ""),
        .init(subject: "chemistry", category: "溶液", name: "pH 计算", formula: "$\\mathrm{pH}=-\\log c(\\mathrm{H^+})$，$c(\\mathrm{H^+})\\cdot c(\\mathrm{OH^-})=K_w$", note: "常温 $K_w=1.0\\times10^{-14}$"),
        .init(subject: "chemistry", category: "反应速率与平衡", name: "化学反应速率", formula: "$v=\\frac{\\Delta c}{\\Delta t}$", note: "速率之比等于化学计量数之比"),
        .init(subject: "chemistry", category: "反应速率与平衡", name: "化学平衡常数", formula: "$K=\\frac{c^d(D)\\cdot c^e(E)}{c^a(A)\\cdot c^b(B)}$", note: "对 $aA+bB\\rightleftharpoons dD+eE$；固体不写入"),
        .init(subject: "chemistry", category: "反应速率与平衡", name: "转化率", formula: "$\\alpha=\\frac{n_{已转化}}{n_{起始}}\\times100\\%$", note: ""),
        .init(subject: "chemistry", category: "电化学", name: "原电池与电解池", formula: "负极氧化、正极还原；阳极氧化、阴极还原", note: "电子由负极经外电路流向正极"),
        .init(subject: "chemistry", category: "电化学", name: "电极反应示例", formula: "$Zn-2e^-=Zn^{2+}$，$Cu^{2+}+2e^-=Cu$", note: "注意电荷守恒与介质（酸/碱）"),
        .init(subject: "chemistry", category: "氧化还原", name: "电子转移守恒", formula: "氧化剂得电子总数 $=$ 还原剂失电子总数", note: "配平与计算核心"),
        .init(subject: "chemistry", category: "离子反应", name: "电荷守恒", formula: "$c(Na^+)+c(H^+)=c(Cl^-)+c(OH^-)$", note: "以 $NaCl$ 溶液为例，系数为离子电荷数"),
        .init(subject: "chemistry", category: "离子反应", name: "物料守恒示例", formula: "$c(Na^+)=c(CH_3COO^-)+c(CH_3COOH)$", note: "醋酸钠溶液中含碳微粒守恒"),
        .init(subject: "chemistry", category: "水溶液", name: "弱酸电离常数", formula: "$K_a=\\frac{c(H^+)\\cdot c(A^-)}{c(HA)}$", note: "$K_a$ 越大酸性越强"),
        .init(subject: "chemistry", category: "水溶液", name: "溶度积", formula: "$K_{sp}=c^m(A^{n+})\\cdot c^n(B^{m-})$", note: "$Q>K_{sp}$ 时生成沉淀"),
        .init(subject: "chemistry", category: "常见方程式", name: "铝与氢氧化钠", formula: "$2Al+2NaOH+2H_2O=2NaAlO_2+3H_2\\uparrow$", note: ""),
        .init(subject: "chemistry", category: "常见方程式", name: "铁与水蒸气", formula: "$3Fe+4H_2O(g)\\xrightarrow{高温}Fe_3O_4+4H_2$", note: ""),
        .init(subject: "chemistry", category: "常见方程式", name: "铜与浓硫酸", formula: "$Cu+2H_2SO_4(浓)\\xrightarrow{\\Delta}CuSO_4+SO_2\\uparrow+2H_2O$", note: ""),
        .init(subject: "chemistry", category: "常见方程式", name: "氯气与氢氧化钠", formula: "$Cl_2+2NaOH=NaCl+NaClO+H_2O$", note: "歧化反应"),
        .init(subject: "chemistry", category: "有机化学", name: "乙醇催化氧化", formula: "$2CH_3CH_2OH+O_2\\xrightarrow{Cu,\\Delta}2CH_3CHO+2H_2O$", note: ""),
        .init(subject: "chemistry", category: "有机化学", name: "酯化反应", formula: "$CH_3COOH+C_2H_5OH\\rightleftharpoons CH_3COOC_2H_5+H_2O$", note: "浓硫酸催化、加热"),
        .init(subject: "chemistry", category: "有机化学", name: "加聚反应", formula: "$nCH_2=CH_2\\rightarrow[CH_2-CH_2]_n$", note: "聚乙烯"),
        .init(subject: "chemistry", category: "结构化学", name: "核外电子排布", formula: "$1s^2\\ 2s^2\\ 2p^6\\ 3s^1$（$Na$）", note: "能量最低原理、泡利原理、洪特规则"),
        .init(subject: "chemistry", category: "热化学", name: "盖斯定律与反应热", formula: "$\\Delta H=\\sum\\Delta H_{生成物}-\\sum\\Delta H_{反应物}$", note: "燃烧热、中和热注意符号"),
    ]
}
