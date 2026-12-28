// 3.6.3 异构岛式 FPGA 硬件架构、4-LUT 逻辑片机理与比特流映射工具链图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 8.20] 异构岛式架构与 4-LUT 逻辑片内部数据通路
  rect((0, 0), (8.20, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((4.10, 6.16), anchor: "center", [*异构岛式 FPGA 硬件架构与查找表逻辑片*])

  // 上半：异构岛式阵列与可编程开关盒互连
  rect((0.22, 3.36), (7.98, 5.82), radius: 0.10, fill: white, stroke: 0.75pt + accent)
  content((4.10, 5.56), anchor: "center",
    tiny(text(fill: accent)[*可编程纵横互连通道（占芯片面积 `70%~80%`、关键延迟逾六成）*]))

  // 阵列示意：两列 CLB + 一列 BRAM + 一列 DSP，中间夹着 SB 开关盒
  let cols_x = (0.48, 2.38, 4.30, 6.18)
  let col_titles = ([CLB 块], [BRAM 块], [CLB 块], [DSP 块])
  let col_cols = (accent, okcol, accent, warm)
  for i in range(4) {
    let x0 = cols_x.at(i)
    let c0 = col_cols.at(i)
    unit(draw, (x0, 4.54), (x0 + 1.38, 5.24), tiny[*#col_titles.at(i)*], bg: c0.lighten(90%), c: c0)
    unit(draw, (x0, 3.54), (x0 + 1.38, 4.24), tiny[*#col_titles.at(i)*], bg: c0.lighten(90%), c: c0)
  }
  // 水平与垂直互连通道及开关盒 SB
  for i in range(3) {
    let sx = cols_x.at(i) + 1.54
    line((sx + 0.18, 3.48), (sx + 0.18, 5.30), stroke: 0.65pt + ink.lighten(30%))
    rect((sx, 4.24), (sx + 0.36, 4.54), radius: 0.04, fill: warn.lighten(82%), stroke: 0.6pt + warn)
    content((sx + 0.18, 4.39), anchor: "center", tiny[SB])
  }
  line((0.40, 4.39), (7.80, 4.39), stroke: 0.65pt + ink.lighten(30%))

  // 下半：CLB 逻辑片（Slice）内部放大图
  rect((0.22, 0.22), (7.98, 3.16), radius: 0.10, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((4.10, 2.90), anchor: "center",
    tiny(text(fill: accent)[*可配置逻辑片（CLB Slice）内部重构通路*]))

  unit(draw, (0.38, 1.20), (2.10, 2.60),
    tiny[*`16` 位配置*\ *SRAM*\ 存四变量布尔\ 完整真值表], bg: warn.lighten(91%), c: warn)

  unit(draw, (2.34, 1.20), (4.16, 2.60),
    tiny[*`16:1` 多路树*\ *(4-LUT)*\ 输入 `a,b,c,d`\ 选通真值位], bg: white, c: accent)
  line((2.10, 1.90), (2.34, 1.90), stroke: 0.8pt + warn, mark: arrow(warn))

  // 输入引脚示意
  line((3.25, 0.72), (3.25, 1.20), stroke: 0.75pt + ink, mark: arrow(ink))
  content((3.25, 0.50), anchor: "center", tiny[四路输入 `a,b,c,d`])

  unit(draw, (4.40, 1.88), (5.96, 2.60),
    tiny[*高速进位链*\ 直连相邻进位], bg: warm.lighten(90%), c: warm)
  line((4.16, 2.22), (4.40, 2.22), stroke: 0.75pt + warm, mark: arrow(warm))

  unit(draw, (4.40, 0.94), (5.96, 1.66),
    tiny[*触发器 (DFF)*\ 带使能端 `CE`], bg: white, c: okcol)
  line((4.16, 1.48), (4.40, 1.32), stroke: 0.75pt + accent, mark: arrow(accent))

  unit(draw, (6.20, 1.18), (7.84, 2.38),
    tiny[*输出旁路选通*\ 组合直出或\ 寄存器同步出], bg: white, c: ink)
  line((5.96, 2.15), (6.20, 1.98), stroke: 0.7pt + warm, mark: arrow(warm))
  line((5.96, 1.32), (6.20, 1.56), stroke: 0.7pt + okcol, mark: arrow(okcol))

  // 右栏 [8.48, 14.18] RTL 到比特流五步专用编译流程
  rect((8.48, 0), (14.18, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((11.33, 6.16), anchor: "center", [*RTL 到比特流五步映射流程*])

  let steps = (
    ([*1. 逻辑综合与技术映射*], [切分组合锥映射至 `K-LUT`、`BRAM` 与 `DSP`], accent),
    ([*2. 装箱打包（Packing）*], [将强关联 `LUT` 与触发器聚合成 `CLB` 簇], accent),
    ([*3. 二维物理布局（Placement）*], [为逻辑簇与硬核指派阵列最优网格坐标], okcol),
    ([*4. 协商拥塞布线（Routing）*], [求取无冲突金属线段并确定开关盒通断], warm),
    ([*5. 时序签核与比特流生成*], [核验全路径时序，汇编 `.bit` 配置全片 SRAM], warn),
  )

  for i in range(5) {
    let y_top = 5.74 - i * 1.12
    let y_bot = y_top - 0.86
    let (stitle, sdesc, scol) = steps.at(i)
    unit(draw, (8.74, y_bot), (13.92, y_top),
      tiny[#text(fill: scol)[#stitle]\ #sdesc],
      bg: white, c: scol, w: 0.8pt)
    if i < 4 {
      line((11.33, y_bot), (11.33, y_bot - 0.26), stroke: 0.8pt + ink, mark: arrow(ink))
    }
  }
})
