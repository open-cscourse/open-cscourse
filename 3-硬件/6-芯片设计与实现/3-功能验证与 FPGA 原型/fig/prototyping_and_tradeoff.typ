// 3.6.3 四级验证平台速度光谱、ASIC 移植改造与 FPGA/ASIC 物理经济边界权衡图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 7.15] 四级验证平台速度光谱与 ASIC 移植三大改造
  rect((0, 0), (7.15, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.58, 6.16), anchor: "center", [*启动 Linux（$2 times 10^9$ 拍）四级平台速度光谱*])

  let tiers = (
    ([*软件 RTL 仿真*], [`5 kHz`], [耗时 `4.63 天`], [全波形可见，早期模块除错], accent, 1.30),
    ([*商用硬件仿真器*], [`2 MHz`], [耗时 `16.7 分钟`], [编译快，全片软硬协同除错], warm, 2.55),
    ([*FPGA 原型平台*], [`50 MHz`], [耗时 `40.0 秒`], [快万倍，接真实外设压测系统], okcol, 3.85),
    ([*量产定制 ASIC*], [`2 GHz`], [耗时 `1.0 秒`], [极致性能能效，流片不可逆], warn, 4.95),
  )

  for i in range(4) {
    let y_top = 5.76 - i * 0.96
    let y_bot = y_top - 0.78
    let (nm, fq, tm, role, col, barw) = tiers.at(i)
    rect((0.22, y_bot), (6.93, y_top), radius: 0.08, fill: white, stroke: 0.75pt + col)
    rect((0.28, y_bot + 0.42), (0.28 + barw, y_top - 0.08), radius: 0.04,
      fill: col.lighten(78%), stroke: 0.55pt + col)
    content((0.38, y_bot + 0.56), anchor: "west", tiny[#text(fill: col)[#nm]（#fq）])
    content((6.82, y_bot + 0.56), anchor: "east", tiny[*#tm*])
    content((3.58, y_bot + 0.18), anchor: "center", tiny[#role])
  }

  // 下方：ASIC RTL 移植至 FPGA 原型的三大硬件改造
  rect((0.22, 0.22), (6.93, 1.88), radius: 0.10, fill: accent.lighten(94%), stroke: 0.75pt + accent)
  content((3.58, 1.62), anchor: "center",
    tiny(text(fill: accent)[*ASIC 代码移植至 FPGA 原型的三大工程改造*]))

  unit(draw, (0.36, 0.36), (2.40, 1.36),
    tiny[*门控时钟转换*\ 改接触发器专用\ 时钟使能端 `CE`], bg: white, c: accent)
  unit(draw, (2.56, 0.36), (4.60, 1.36),
    tiny[*存储结构映射*\ 多端口寄存器堆\ 多体复制入 `BRAM`], bg: white, c: okcol)
  unit(draw, (4.76, 0.36), (6.80, 1.36),
    tiny[*跨片分割复用*\ 超大核切分多片\ 引脚时分复用], bg: white, c: warm)

  // 右栏 [7.45, 14.18] FPGA vs 同工艺定制 ASIC 物理开销与量产成本交点
  rect((7.45, 0), (14.18, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.82, 6.16), anchor: "center", [*FPGA 与定制 ASIC 的物理开销及经济边界*])

  // 上半：同工艺物理 PPA 倍率对比（Kuon & Rose 标尺）
  rect((7.67, 3.60), (13.96, 5.80), radius: 0.10, fill: white, stroke: 0.75pt + warn)
  content((10.82, 5.52), anchor: "center",
    tiny(text(fill: warn)[*同工艺节点纯软逻辑 FPGA 相对定制 ASIC 的物理代价*]))

  unit(draw, (7.86, 4.20), (9.74, 5.30),
    tiny[*硅片面积开销*\ 约 `20~35` 倍\ 互连配置占大头], bg: warn.lighten(92%), c: warn)
  unit(draw, (9.90, 4.20), (11.76, 5.30),
    tiny[*关键路径延迟*\ 慢约 `3~4` 倍\ 经多级编程开关], bg: warm.lighten(92%), c: warm)
  unit(draw, (11.92, 4.20), (13.78, 5.30),
    tiny[*动态翻转功耗*\ 高约 `10~14` 倍\ 分段寄生电容大], bg: accent.lighten(92%), c: accent)

  content((10.82, 3.86), anchor: "center",
    tiny[调用硬化 `BRAM/DSP` 后，差距可收窄至 `4~10` 倍])

  // 下半：NRE 掩膜固定成本摊薄与量产盈亏平衡曲线示意
  rect((7.67, 0.22), (13.96, 3.38), radius: 0.10, fill: white, stroke: 0.75pt + okcol)
  content((10.82, 3.10), anchor: "center",
    tiny(text(fill: okcol)[*总成本交点核算（ASIC 掩膜 `$1200` 万、单颗省 `$400`）*]))

  // 坐标轴
  line((8.26, 0.76), (13.56, 0.76), stroke: 0.75pt + ink, mark: arrow(ink))
  line((8.26, 0.76), (8.26, 2.76), stroke: 0.75pt + ink, mark: arrow(ink))
  content((13.50, 0.50), anchor: "east", tiny[出货量（颗）])
  content((8.38, 2.70), anchor: "west", tiny[总成本])

  // FPGA 成本线：过原点 (8.26, 0.76) -> (13.20, 2.66)
  line((8.26, 0.76), (13.20, 2.66), stroke: 1.1pt + accent)
  content((12.50, 2.62), anchor: "east", tiny(text(fill: accent)[*FPGA*（零掩膜费，单颗 `$435`）]))

  // ASIC 成本线：高截距 (8.26, 1.56) -> (13.20, 1.94)，交点在 x=10.56, y=1.645
  line((8.26, 1.56), (13.20, 1.94), stroke: 1.1pt + warn)
  content((13.68, 1.62), anchor: "east", tiny(text(fill: warn)[*ASIC*（掩膜 `$12M`，单颗 `$35`）]))

  // 交点标注
  circle((10.56, 1.65), radius: 0.08, fill: okcol, stroke: 0.7pt + okcol)
  line((10.56, 1.65), (10.56, 0.76), stroke: (paint: okcol, thickness: 0.7pt, dash: "dashed"))
  content((10.56, 0.50), anchor: "center", tiny(text(fill: okcol)[*盈亏点 `30,000` 颗*]))
})
