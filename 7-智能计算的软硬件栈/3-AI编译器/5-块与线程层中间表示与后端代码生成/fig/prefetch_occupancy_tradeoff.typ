// 7.3.5 多级软件加载前置预取流水与物理寄存器占用率权衡
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上层：软件加载前置流水线时间轴
  card(draw, (0.0, 2.7), (4.6, 4.25),
    [序言预取阶段\ #small[提前发出前 `S-1` 步加载]],
    tone: "blue")

  card(draw, (5.3, 2.7), (12.4, 4.25),
    [稳态主循环重叠阶段\ #small[计算第 `t` 槽矩阵乘，后台预取 `t+S-1` 槽]],
    tone: "green")

  card(draw, (13.1, 2.7), (17.2, 4.25),
    [尾声排空阶段\ #small[完成剩余在途片上分块]],
    tone: "grey")

  line((4.6, 3.47), (5.3, 3.47), stroke: 0.85pt + c_blue, mark: arrow(c_blue))
  line((12.4, 3.47), (13.1, 3.47), stroke: 0.85pt + c_green, mark: arrow(c_green))

  // 下层：预取级数增加时的寄存器配额与占用率定量对比
  card(draw, (0.0, 0.0), (5.3, 2.05),
    [`S = 2` 级浅流水\ #small[单线程存活 128 寄存器]\ #small[驻留 16 束，占用率 25.0%]],
    tone: "green")

  card(draw, (5.95, 0.0), (11.25, 2.05),
    [`S = 4` 级深流水\ #small[单线程存活 192 寄存器]\ #small[驻留 10 束，占用率 15.6%]],
    tone: "blue")

  card(draw, (11.9, 0.0), (17.2, 2.05),
    [`S = 7` 级过深溢出\ #small[存活 288 突破 255 上限]\ #small[溢出 33 寄存器落回局部显存]],
    tone: "orange")

  line((5.3, 1.02), (5.95, 1.02), stroke: 0.85pt + c_blue, mark: arrow(c_blue))
  line((11.25, 1.02), (11.9, 1.02), stroke: 0.85pt + c_orange, mark: arrow(c_orange))
})
