// 驻留线程束数对长延迟（200 拍）的掩盖曲线（左）与线程束内分支发散的利用率损耗（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左图：驻留线程束数 W vs 利用率
  content((2.8, 3.9), small[*线程束数对 200 拍访存延迟的掩盖*])
  line((0.4, 0.5), (5.6, 0.5), stroke: 0.8pt + ink, mark: arrow(ink))
  line((0.4, 0.5), (0.4, 3.55), stroke: 0.8pt + ink, mark: arrow(ink))
  content((3.0, 0.05), tiny[驻留线程束数 $W$])
  content((-0.3, 2.0), angle: 90deg, tiny[运算利用率（%）])

  let pts = ((1, 9.2), (2, 18.4), (4, 36.7), (8, 73.0), (12, 100.0), (16, 100.0))
  let prev = none
  for (w, u) in pts {
    let px = 0.4 + w / 17.0 * 5.0
    let py = 0.5 + u / 100.0 * 2.8
    if prev != none { line(prev, (px, py), stroke: 1.2pt + c_comp) }
    circle((px, py), radius: 0.07, fill: c_comp, stroke: 0.5pt + ink)
    content((px, 0.32), tiny[#w])
    prev = (px, py)
  }
  let x11 = 0.4 + 11.0 / 17.0 * 5.0
  line((x11, 0.5), (x11, 3.35), stroke: (paint: c_ctrl, thickness: 0.8pt, dash: "dashed"))
  content((x11, 3.5), tiny(text(fill: c_ctrl)[$W^* = 1 + L/C = 11$]))

  // 右图：分支发散对比
  let rx = 6.9
  content((rx + 2.4, 3.9), small[*分支发散对 SIMD 利用率的影响*])
  box_role(draw, (rx, 2.55), (rx + 4.8, 3.35), align(center)[#tiny[*束间条件分化（warp aligned）*] \ #tiny[768 拍，SIMD 利用率 100.0%]], role: c_comp)
  box_role(draw, (rx, 1.35), (rx + 4.8, 2.15), align(center)[#tiny[*束内通道分化（lane divergent）*] \ #tiny[两分支串行，1280 拍，利用率 60.0%]], role: c_ctrl)
  content((rx + 2.4, 0.72), tiny[总有用工作量完全相同，耗时增加 66.7%])
})
