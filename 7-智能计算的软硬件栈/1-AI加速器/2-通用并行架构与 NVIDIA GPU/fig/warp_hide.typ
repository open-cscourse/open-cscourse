// SIMT 硬件线程束零开销切换波形（左）与不同常驻线程束数 W 下的实测利用率曲线（右，code/gpu_sim.c）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：多线束交错掩盖访存延迟示意波形
  content((2.85, 4.1), small[*硬件线程束零开销切换掩盖访存延迟*])
  let lanes = ([Warp 0], [Warp 1], [Warp 2], [Warp 3])
  for (i, lbl) in lanes.enumerate() {
    let y = 3.1 - i * 0.68
    content((0.95, y + 0.22), anchor: "east", tiny(lbl))
    let ox = 1.15
    // 计算块（深青）与长访存等待块（浅灰）错开
    let s = i * 0.9
    rect((ox + s, y), (ox + s + 0.85, y + 0.44), radius: 0.05, fill: c_comp.lighten(30%), stroke: 0.65pt + c_comp)
    content((ox + s + 0.42, y + 0.22), tiny(text(fill: white)[算]))
    if ox + s + 0.85 < 5.55 {
      rect((ox + s + 0.85, y), (5.55, y + 0.44), radius: 0.04, fill: luma(232), stroke: 0.5pt + luma(165))
      if 5.55 - (ox + s + 0.85) > 0.9 {
        content(((ox + s + 0.85 + 5.55) / 2, y + 0.22), tiny[等 HBM 200 拍])
      }
    }
    if s > 0.05 {
      rect((ox, y), (ox + s, y + 0.44), radius: 0.04, fill: luma(242), stroke: 0.4pt + luma(195))
    }
  }
  // 底部汇总发射槽：全程满载
  content((0.95, 0.48), anchor: "east", tiny[*发射槽*])
  for i in range(4) {
    let x = 1.15 + i * 0.9
    rect((x, 0.26), (x + 0.85, 0.7), radius: 0.05, fill: c_comp.lighten(25%), stroke: 0.65pt + c_comp)
    content((x + 0.42, 0.48), tiny(text(fill: white)[W#i]))
  }
  rect((4.75, 0.26), (5.55, 0.7), radius: 0.05, fill: c_comp.lighten(55%), stroke: 0.65pt + c_comp)
  content((5.15, 0.48), tiny[W…])

  // 右侧：W vs 利用率曲线（L=200, C=20, W*=11）
  let rx = 7.05
  let ry = 0.68
  content((rx + 2.65, 4.1), small[*驻留线程束数与利用率（L = 200, C = 20）*])
  line((rx, ry), (rx + 5.3, ry), stroke: 0.8pt + ink, mark: arrow(ink))
  line((rx, ry), (rx, ry + 3.05), stroke: 0.8pt + ink, mark: arrow(ink))
  content((rx + 2.65, ry - 0.55), tiny[常驻线程束数 $W$])
  content((rx - 0.7, ry + 1.5), angle: 90deg, tiny[利用率（%）])

  let x11 = rx + 11.0 / 17.5 * 5.0
  line((x11, ry), (x11, ry + 2.85), stroke: (paint: c_ctrl, thickness: 0.85pt, dash: "dashed"))
  content((x11 + 0.05, ry + 2.98), tiny(text(fill: c_ctrl)[$W^* = 1 + L/C = 11$]))

  let pts = ((1, 9.2), (2, 18.4), (4, 36.7), (8, 73.0), (12, 100.0), (16, 100.0))
  let prev = none
  for (w, u) in pts {
    let px = rx + w / 17.5 * 5.0
    let py = ry + u / 100.0 * 2.65
    if prev != none { line(prev, (px, py), stroke: 1.3pt + c_comp) }
    circle((px, py), radius: 0.075, fill: c_comp, stroke: 0.55pt + ink)
    content((px, ry - 0.16), anchor: "north", tiny[#w])
    prev = (px, py)
  }
  content((rx + 12.0 / 17.5 * 5.0 + 0.55, ry + 2.38), tiny[100% 饱和])
  content((rx + 8.0 / 17.5 * 5.0 - 0.45, ry + 2.02), tiny[73%])
})
