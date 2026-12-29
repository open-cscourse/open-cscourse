#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((3.8, 6.1), anchor: "center", small[二维子空间分块正交旋转])
  box_node(draw, (0.2, 4.4), (7.4, 5.55),
    tiny[子空间 $0$: $(x_0, x_1)$ 旋 $m theta_0$ \ 高频短波长，分辨局部语序], hi: true)
  box_node(draw, (0.2, 2.95), (7.4, 4.1),
    tiny[子空间 $i$: $(x_(2i), x_(2i+1))$ \ 旋转角 $m theta_i = m B^(-2i slash d_k)$], hi: true)
  box_node(draw, (0.2, 1.55), (7.4, 2.65),
    tiny[子空间 $d_k slash 2 - 1$: 最低频长波长维度], bg: white)
  box_node(draw, (0.2, 0.2), (7.4, 1.25),
    tiny[仅旋转查询 $Q$ 与键 $K$，值 $V$ 不旋转], bg: white)

  content((13.0, 6.1), anchor: "center", small[复平面内积相对距离不变性])
  let cx = 10.0
  let cy = 2.55
  let R = 2.45
  line((cx - 0.5, cy), (cx + 3.1, cy), stroke: 0.65pt + ink.lighten(40%), mark: arrow(ink.lighten(40%)))
  line((cx, cy - 0.4), (cx, cy + 3.0), stroke: 0.65pt + ink.lighten(40%), mark: arrow(ink.lighten(40%)))
  content((cx + 3.25, cy), anchor: "west", tiny[实轴])
  content((cx, cy + 3.15), anchor: "south", tiny[虚轴])

  arc((cx + R, cy), start: 0deg, stop: 92deg, radius: R,
    stroke: (paint: ink.lighten(50%), thickness: 0.65pt, dash: "dashed"))

  let a1 = 20deg
  let a2 = 68deg
  let kx = cx + R * calc.cos(a1)
  let ky = cy + R * calc.sin(a1)
  let qx = cx + R * calc.cos(a2)
  let qy = cy + R * calc.sin(a2)

  line((cx, cy), (kx, ky), stroke: 1.1pt + accent, mark: arrow(accent))
  content((kx + 0.15, ky + 0.05), anchor: "west", small(text(fill: accent)[$R(n theta_i) k$]))

  line((cx, cy), (qx, qy), stroke: 1.1pt + bad, mark: arrow(bad))
  content((qx + 0.15, qy + 0.12), anchor: "west", small(text(fill: bad)[$R(m theta_i) q$]))

  let ar = 1.22
  arc((cx + ar * calc.cos(a1), cy + ar * calc.sin(a1)), start: a1, stop: a2, radius: ar,
    stroke: 0.9pt + ok_col)
  content((cx + 1.35, cy + 1.00), anchor: "west", small(text(fill: ok_col)[$(m - n) theta_i$]))

  box_node(draw, (8.5, 0.2), (17.5, 1.65),
    tiny[$chevron.l R_m q, R_n k chevron.r = q^top R_((n-m) theta_i) k$ \ 内积严格仅依赖相对距离 $m - n$ 且模长守恒], ok: true)
})
