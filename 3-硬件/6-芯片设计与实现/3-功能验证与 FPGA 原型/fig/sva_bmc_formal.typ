// SVA concurrent assertion & Bounded Model Checking (BMC) counterexample search
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Top box: Unrolled state transitions over B cycles
  rect((0, 4.45), (17.2, 7.55), radius: 0.14, fill: accent.lighten(94%), stroke: 0.8pt + accent)
  content((8.60, 7.15), anchor: "center", small(text(fill: accent)[*免人工激励：将 RTL 状态转移函数从复位初态展开 B 拍*]))

  let stages = (
    ([复位初态\ $s_0$], accent),
    ([第 1 拍\ $s_1 = delta(s_0, x_0)$], accent),
    ([第 2 至 7 拍\ 指针回绕铺垫], warm),
    ([第 8 拍\ 满态并发读写], bad),
  )

  for i in range(4) {
    let xl = 0.45 + i * 4.22
    let (lbl, col) = stages.at(i)
    boxnode(draw, (xl, 5.00), (xl + 3.65, 6.60), small[#lbl], bg: white, c: col, w: 0.85pt)
    if i < 3 {
      line((xl + 3.65, 5.80), (xl + 4.22, 5.80), stroke: 0.85pt + ink, mark: arrow(ink))
    }
  }

  // Middle left: Negated SVA property
  boxnode(draw, (0.45, 2.15), (6.45, 3.80),
    small[*SVA 并发断言求反*\ 任一拍违背队列计数不变量\ $or.big_(t=0)^B not P(s_t)$],
    bg: warm.lighten(91%), c: warm, w: 0.85pt)

  // Middle center: SAT / SMT Solver
  boxnode(draw, (7.35, 2.15), (11.85, 3.80),
    small[*SAT / SMT 求解器*\ 合取公式 $Phi_B$ 穷尽搜索],
    bg: grey.lighten(35%), c: ink, w: 0.9pt)

  line((9.60, 4.45), (9.60, 3.80), stroke: 0.85pt + accent, mark: arrow(accent))
  line((6.45, 2.98), (7.35, 2.98), stroke: 0.85pt + warm, mark: arrow(warm))

  // Right outcomes: SAT counterexample vs UNSAT bounded proof
  boxnode(draw, (12.85, 2.55), (16.85, 4.05),
    small[*可满足 (SAT)*\ 导出 8 拍最短反例波形],
    bg: bad.lighten(91%), c: bad, w: 0.85pt)

  boxnode(draw, (12.85, 0.55), (16.85, 2.05),
    small[*不可满足 (UNSAT)*\ 证明 B 拍界内零违例],
    bg: okcol.lighten(90%), c: okcol, w: 0.85pt)

  line((11.85, 3.30), (12.85, 3.30), stroke: 0.85pt + bad, mark: arrow(bad))
  line((11.85, 2.55), (12.35, 2.55), (12.35, 1.30), (12.85, 1.30),
    stroke: 0.85pt + okcol, mark: arrow(okcol))

  // Bottom left note: LEC companion
  boxnode(draw, (0.45, 0.45), (11.85, 1.75),
    small[*逻辑等价性检查（LEC）*\ 按寄存器切分组合锥，证明综合前后网表异或恒为 0],
    bg: accent.lighten(93%), c: accent)
})
