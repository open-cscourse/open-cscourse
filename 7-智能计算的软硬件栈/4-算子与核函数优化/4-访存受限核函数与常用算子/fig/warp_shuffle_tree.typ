// 交错取模发散折半对比连续下标无发散折半与末端线程束寄存器洗牌。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：交错取模发散折半
  content((4.15, 6.75), anchor: "center", text(fill: org_s)[交错取模折半（分支发散）])
  for i in range(6) {
    let bx = 0.25 + i * 1.32
    let active = calc.rem(i, 2) == 0
    box_node(draw, (bx, 5.15), (bx + 1.12, 6.20), small[$x_#i$],
      tone: if active { "orange" } else { "slate" })
  }
  for k in range(3) {
    let x0 = 0.81 + (2 * k) * 1.32
    let x1 = 0.81 + (2 * k + 1) * 1.32
    line((x0, 5.15), (x0, 4.15), stroke: 0.8pt + org_s, mark: arrow(org_s))
    line((x1, 5.15), (x0 + 0.12, 4.15), stroke: 0.75pt + org_s, mark: arrow(org_s))
    box_node(draw, (x0 - 0.56, 3.05), (x0 + 0.56, 4.12), small[$T_#(2*k)$], tone: "orange")
  }
  box_node(draw, (0.25, 0.40), (8.05, 2.35),
    small[同束奇偶通道交错屏蔽空转\ 伴随共享内存多路存储体冲突], tone: "orange", bg: white)

  // 右栏：连续下标折半 + 线程束寄存器洗牌
  content((13.35, 6.75), anchor: "center", text(fill: blue_s)[连续下标折半与线程束洗牌])
  for i in range(6) {
    let bx = 9.45 + i * 1.32
    let active = i < 3
    box_node(draw, (bx, 5.15), (bx + 1.12, 6.20), small[$s_#i$],
      tone: if active { "blue" } else { "slate" }, bg: if active { blue_bg } else { white })
  }
  for k in range(3) {
    let x0 = 10.01 + k * 1.32
    let x1 = 10.01 + (k + 3) * 1.32
    line((x0, 5.15), (x0, 4.15), stroke: 0.8pt + blue_s, mark: arrow(blue_s))
    line((x1, 5.15), (x0 + 0.15, 4.15), stroke: 0.75pt + blue_s, mark: arrow(blue_s))
    box_node(draw, (x0 - 0.56, 3.05), (x0 + 0.56, 4.12), small[$T_#k$], tone: "blue")
  }
  box_node(draw, (13.40, 3.05), (17.25, 4.12), small[后半束整束退出], tone: "slate")
  line((11.33, 3.05), (11.33, 2.38), stroke: 0.85pt + grn_s, mark: arrow(grn_s))
  box_node(draw, (9.45, 0.40), (17.25, 2.35),
    small[跨度入 32 内切换寄存器洗牌\ 免共享内存读写与块级同步屏障], tone: "green")
})
