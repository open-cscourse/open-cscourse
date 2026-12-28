// 3.5.4 二维网格对分与集中式拓扑及二维环面折叠布线对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏外框 (0 .. 6.90)
  rect((0, 0), (6.90, 6.00), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((3.45, 5.72), anchor: "center", small[*二维平面直接网络对分切面与集中式网格*])

  // 左上 4x4 2D Mesh
  rect((0.20, 2.75), (6.70, 5.42), radius: 0.10, fill: white, stroke: 0.7pt + accent.lighten(25%))
  content((3.45, 5.18), anchor: "center", tiny(text(fill: accent)[*4x4 二维网格（2D Mesh，度 4，直径 6，对分链路 4 条）*]))

  let gx0 = 0.65
  let gy0 = 3.12
  let dx = 1.05
  let dy = 0.56
  for r in range(4) {
    for c in range(4) {
      let cx = gx0 + c * dx
      let cy = gy0 + (3 - r) * dy
      let is_path = (r == 0) or (c == 3)
      let bgc = if is_path { accent.lighten(82%) } else { grey.lighten(30%) }
      let stc = if is_path { accent } else { ink.lighten(20%) }
      rect((cx - 0.24, cy - 0.16), (cx + 0.24, cy + 0.16), radius: 0.06, fill: bgc, stroke: 0.7pt + stc)
      content((cx, cy), anchor: "center", tiny[#str(r)#str(c)])
      if c < 3 {
        let lcol = if r == 0 { warn } else { ink.lighten(15%) }
        let lw = if r == 0 { 1.05pt } else { 0.65pt }
        line((cx + 0.24, cy), (cx + dx - 0.24, cy), stroke: lw + lcol)
      }
      if r < 3 {
        let lcol = if c == 3 { warn } else { ink.lighten(15%) }
        let lw = if c == 3 { 1.05pt } else { 0.65pt }
        line((cx, cy - 0.16), (cx, cy - dy + 0.16), stroke: lw + lcol)
      }
    }
  }
  // 对分切线 (在 c=1 与 c=2 之间)
  let cut_x = gx0 + 1.5 * dx
  line((cut_x, 2.88), (cut_x, 5.00), stroke: (paint: warn, thickness: 0.9pt, dash: "dashed"))

  unit(draw, (4.35, 3.92), (6.52, 4.92),
    tiny(text(fill: warn)[*对分切面*\ 切断 4 条双向线\ 单向通道 $B_C = 8$]),
    bg: warn.lighten(92%), c: warn)
  unit(draw, (4.35, 2.90), (6.52, 3.80),
    tiny(text(fill: accent)[*网络直径路径*\ `00` 至 `33` 共 6 跳\ 贴合二维硅片布线]),
    new: true)

  // 左下 集中式网格 (CMesh) 与 胖树示意
  rect((0.20, 0.18), (6.70, 2.58), radius: 0.10, fill: accent.lighten(96%), stroke: 0.7pt + accent.lighten(30%))
  content((3.45, 2.34), anchor: "center", tiny(text(fill: accent)[*集中式网格（4 核共享 1 路由器）与胖树间接多级网*]))

  // CMesh 2x2 routers each with 4 cores
  unit(draw, (0.38, 1.30), (1.72, 2.02), tiny[*R0* 路由器\ 挂接 4 核], new: true)
  unit(draw, (2.06, 1.30), (3.40, 2.02), tiny[*R1* 路由器\ 挂接 4 核], new: true)
  unit(draw, (0.38, 0.34), (1.72, 1.06), tiny[*R2* 路由器\ 挂接 4 核], new: true)
  unit(draw, (2.06, 0.34), (3.40, 1.06), tiny[*R3* 路由器\ 挂接 4 核], new: true)
  line((1.72, 1.66), (2.06, 1.66), stroke: 0.85pt + accent)
  line((1.72, 0.70), (2.06, 0.70), stroke: 0.85pt + accent)
  line((1.05, 1.30), (1.05, 1.06), stroke: 0.85pt + accent)
  line((2.73, 1.30), (2.73, 1.06), stroke: 0.85pt + accent)

  unit(draw, (3.68, 0.28), (6.52, 2.06),
    tiny[*工程折中对比*\ CMesh 路由器减至 $N/4$\ 跳数减半并摊薄面积\ 胖树靠多级无端点交换\ 提供全对分无阻塞带宽],
    bg: white, c: ink)

  // 右栏外框 (7.15 .. 14.20)
  rect((7.15, 0), (14.20, 6.00), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((10.67, 5.72), anchor: "center", small[*环面（Torus）长回环导线隐患与折叠环面布线*])

  // 右上 朴素 Torus 单行剖面
  rect((7.35, 3.12), (14.00, 5.42), radius: 0.10, fill: warn.lighten(95%), stroke: 0.7pt + warn.lighten(30%))
  content((10.67, 5.16), anchor: "center", tiny(text(fill: warn)[*1. 朴素环面单行布线（首尾回环线横跨整颗芯片）*]))

  let rx = (7.85, 9.50, 11.15, 12.80)
  for i in range(4) {
    unit(draw, (rx.at(i) - 0.38, 3.56), (rx.at(i) + 0.38, 4.18), tiny[*R#str(i)*], bg: white, c: ink)
  }
  for i in range(3) {
    line((rx.at(i) + 0.38, 3.87), (rx.at(i + 1) - 0.38, 3.87), stroke: 0.85pt + accent, mark: biarrow(accent))
    content(((rx.at(i) + rx.at(i + 1)) / 2, 3.66), anchor: "center", tiny[`1L`])
  }
  // 长回环导线 R0 <-> R3
  line((rx.at(0), 4.18), (rx.at(0), 4.54), stroke: 1.05pt + warn)
  line((rx.at(0), 4.54), (rx.at(3), 4.54), stroke: 1.05pt + warn)
  line((rx.at(3), 4.54), (rx.at(3), 4.20), stroke: 1.05pt + warn, mark: arrow(warn))
  content((10.67, 4.78), anchor: "center", tiny(text(fill: warn)[*首尾回环线横跨 `3L`（一般 $(k-1)L$，限制时钟频率）*]))
  content((10.67, 3.30), anchor: "center", tiny[虽将直径减半且对分翻倍，但单根超长线引入显著 RC 延迟])

  // 右下 折叠环面 Folded Torus 单行剖面
  rect((7.35, 0.18), (14.00, 2.94), radius: 0.10, fill: okcol.lighten(95%), stroke: 0.7pt + okcol.lighten(30%))
  content((10.67, 2.68), anchor: "center", tiny(text(fill: okcol)[*2. 折叠环面（Folded Torus）奇偶交错排布（消除超长导线）*]))

  let labels_f = ("R0", "R1", "R3", "R2")
  for i in range(4) {
    let is_odd_grp = (i == 1) or (i == 2)
    unit(draw, (rx.at(i) - 0.38, 1.12), (rx.at(i) + 0.38, 1.74),
      tiny[*#labels_f.at(i)*],
      bg: if is_odd_grp { accent.lighten(88%) } else { okcol.lighten(88%) },
      c: if is_odd_grp { accent } else { okcol })
  }
  // R0(0) <-> R1(1) : 1L
  line((rx.at(0) + 0.38, 1.43), (rx.at(1) - 0.38, 1.43), stroke: 0.9pt + okcol, mark: biarrow(okcol))
  content(((rx.at(0) + rx.at(1)) / 2, 1.24), anchor: "center", tiny[`1L`])
  // R3(2) <-> R2(3) : 1L
  line((rx.at(2) + 0.38, 1.43), (rx.at(3) - 0.38, 1.43), stroke: 0.9pt + okcol, mark: biarrow(okcol))
  content(((rx.at(2) + rx.at(3)) / 2, 1.24), anchor: "center", tiny[`1L`])
  // R1(1) <-> R2(3) 上方跨 2L
  line((rx.at(1), 1.74), (rx.at(1), 2.16), stroke: 0.9pt + accent)
  line((rx.at(1), 2.16), (rx.at(3), 2.16), stroke: 0.9pt + accent)
  line((rx.at(3), 2.16), (rx.at(3), 1.76), stroke: 0.9pt + accent, mark: arrow(accent))
  content(((rx.at(1) + rx.at(3)) / 2, 2.34), anchor: "center", tiny(text(fill: accent)[`R1` 连 `R2` 仅跨 `2L`]))
  // R0(0) <-> R3(2) 下方跨 2L
  line((rx.at(0), 1.12), (rx.at(0), 0.72), stroke: 0.9pt + okcol)
  line((rx.at(0), 0.72), (rx.at(2), 0.72), stroke: 0.9pt + okcol)
  line((rx.at(2), 0.72), (rx.at(2), 1.10), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content(((rx.at(0) + rx.at(2)) / 2 + 0.65, 0.50), anchor: "center", tiny(text(fill: okcol)[`R0` 连 `R3` 仅跨 `2L`（最长连线封顶 `2L`）]))
})
