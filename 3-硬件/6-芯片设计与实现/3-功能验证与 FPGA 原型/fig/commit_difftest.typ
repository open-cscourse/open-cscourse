// Commit-level DiffTest lockstep comparison between RTL DUT and Golden ISS
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Top lane: RTL Pipeline cycle timeline
  rect((0, 5.15), (17.2, 7.65), radius: 0.14, fill: accent.lighten(94%), stroke: 0.8pt + accent)
  content((8.60, 7.26), anchor: "center", small(text(fill: accent)[*待测乱序流水线 RTL（含停顿气泡，逐时钟拍推进）*]))

  let cycs = (
    ([拍 0\ 取指气泡], grey, ink.lighten(30%), false),
    ([拍 1 退休\ PC=0x000], white, accent, true),
    ([拍 2\ 总线等待], grey, ink.lighten(30%), false),
    ([拍 3 退休\ MMIO=42], white, warm, true),
    ([拍 4 中断\ PC=0x100], white, warm, true),
    ([拍 5 退休\ x4=15 故障], bad.lighten(90%), bad, true),
  )

  for i in range(6) {
    let xl = 0.35 + i * 2.78
    let (lbl, bgc, stc, vld) = cycs.at(i)
    boxnode(draw, (xl, 5.45), (xl + 2.52, 6.82), tiny[#lbl], bg: bgc, c: stc, w: 0.8pt)
    if vld {
      line((xl + 1.26, 5.45), (xl + 1.26, 4.35), stroke: 0.85pt + stc, mark: arrow(stc))
    }
  }

  // Middle bridge: DPI-C commit trigger & async event sync
  boxnode(draw, (0.85, 3.05), (16.35, 4.38),
    small[*DPI-C 退休触发与异步事件同步层*\ 仅在 `valid_commit` 拉高时唤醒，同步注入外设读值与外部中断],
    bg: warm.lighten(91%), c: warm, w: 0.85pt)

  // Bottom left: Golden ISS single-step execution
  boxnode(draw, (0.35, 0.40), (8.35, 2.35),
    small[*黄金指令集模拟器（C++ ISS）*\ 忽略微结构气泡，按退休事件单步推进\ 计算架构真值：拍 5 预期 `x4 = 57`],
    bg: okcol.lighten(92%), c: okcol, w: 0.85pt)

  // Bottom right: Lockstep state comparator
  boxnode(draw, (9.15, 0.40), (16.85, 2.35),
    small[*退休级锁步状态裁决器*\ 当拍核对 PC、寄存器写回值与 CSR\ 拍 5 捕获 `15 != 57` 即刻停机定位],
    bg: bad.lighten(92%), c: bad, w: 0.9pt)

  line((5.20, 3.15), (5.20, 2.35), stroke: 0.85pt + warm, mark: arrow(warm))
  line((13.00, 3.15), (13.00, 2.35), stroke: 0.85pt + bad, mark: arrow(bad))
  line((8.35, 1.38), (9.15, 1.38), stroke: 0.9pt + okcol, mark: arrow(okcol))
})
