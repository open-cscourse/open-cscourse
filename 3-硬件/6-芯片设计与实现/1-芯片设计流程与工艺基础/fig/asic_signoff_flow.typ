// 从架构规格、RTL、逻辑综合、物理布局布线到 GDSII 流片签核闭环
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左框：前端功能设计闭环
  rect((0, 0.35), (8.10, 7.10), radius: 0.14, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((4.05, 6.70), anchor: "center", text(fill: accent)[前端设计闭环（布尔功能与时序目标）])

  unit(draw, (0.40, 5.10), (7.70, 6.20),
    small[架构规格与功耗、性能、面积预算分解], bg: white, c: accent)
  line((4.05, 5.10), (4.05, 4.55), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.40, 2.85), (3.85, 4.55),
    small[可综合 RTL 编码\ 静态与跨时钟检查], bg: white, c: accent)
  line((3.85, 3.70), (4.25, 3.70), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (4.25, 2.85), (7.70, 4.55),
    small[受限随机与形式验证\ FPGA 原型系统压测], bg: white, c: accent)

  line((4.05, 2.85), (4.05, 2.15), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (0.40, 0.85), (7.70, 2.15),
    small[交付冻结 RTL 网表与 SDC 时序约束], bg: accent.lighten(88%), c: accent)

  // 前后端交接主箭头
  line((7.70, 1.50), (8.55, 1.50), (8.55, 5.65), (9.30, 5.65),
    stroke: 1.0pt + ink, mark: arrow(ink))

  // 右框：后端物理实现与流片签核闭环
  rect((8.90, 0.35), (17.40, 7.10), radius: 0.14, fill: okcol.lighten(95%), stroke: 0.8pt + okcol)
  content((13.15, 6.70), anchor: "center", text(fill: okcol)[后端物理实现与光刻签核闭环])

  unit(draw, (9.30, 5.10), (16.55, 6.20),
    small[逻辑综合（映射标准单元门级网表）], bg: white, c: okcol)
  line((12.92, 5.10), (12.92, 4.55), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (9.30, 3.25), (16.55, 4.55),
    small[物理设计（布图规划、布局、时钟树、布线）], bg: white, c: okcol)
  line((12.92, 3.25), (12.92, 2.70), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (9.30, 1.65), (16.55, 2.70),
    small[寄生 RC 提取、多角 STA 与 DRC/LVS 签核], bg: white, c: okcol)
  line((12.92, 1.65), (12.92, 1.15), stroke: 0.85pt + bad, mark: arrow(bad))

  unit(draw, (9.30, 0.50), (16.55, 1.15),
    tiny[导出 GDSII / OASIS 掩膜文件流片], bg: bad.lighten(92%), c: bad)

  // ECO 工程变更反馈虚线
  line((16.55, 2.18), (17.08, 2.18), (17.08, 3.90), (16.55, 3.90),
    stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))
  content((13.15, 0.05), anchor: "center", tiny(text(fill: bad)[签核违例触发 ECO 局部迭代收敛]))
})
