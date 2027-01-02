// 受限近邻拓扑 SWAP 路由编译与二维平面表面码容错阈值
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：一维近邻链路 SWAP 路由
  rect((0, 0), (8.4, 7.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((4.2, 7.08), anchor: "center", text(fill: blue)[近邻拓扑 SWAP 路由编译])

  // 一维 5 比特物理链
  rect((0.35, 4.35), (8.05, 6.68), radius: 0.1, fill: white, stroke: 0.7pt + border)
  line((1.1, 5.15), (7.3, 5.15), stroke: 1.0pt + slate)
  for i in range(5) {
    let x = 1.1 + i * 1.55
    circle((x, 5.15), radius: 0.35, fill: blue_bg, stroke: 0.85pt + blue)
    content((x, 5.15), anchor: "center", tiny(text(fill: blue)[Q#i]))
  }
  // 跨距逻辑门虚弧
  bezier((1.1, 5.55), (7.3, 5.55), (2.8, 6.45), (5.6, 6.45), stroke: (paint: redc, thickness: 0.85pt, dash: "dashed"), mark: arrow(redc))
  content((4.2, 6.32), anchor: "center", tiny(text(fill: redc)[逻辑 CNOT(0, 4)]))
  content((4.2, 4.62), anchor: "center", tiny(text(fill: slate)[仅相邻物理边可直接交互]))

  line((4.2, 4.35), (4.2, 3.85), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (0.35, 2.05), (8.05, 3.82),
    small(text(fill: orange)[1 SWAP = 3 CNOT 门\ [(0,4), (4,1)] 须插 6 SWAP\ 物理 CNOT：2 增至 20]),
    bg: orange_bg, c: orange)

  boxnode(draw, (0.35, 0.35), (8.05, 1.72),
    small(text(fill: redc)[叠加门错与 $T_2$ 退相干\ 保真度：97.82% 跌至 86.74%]),
    bg: red_bg, c: redc)

  // 右面板：平面表面码与容错阈值
  rect((8.85, 0), (17.6, 7.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((13.22, 7.08), anchor: "center", text(fill: accent)[二维表面码（d = 3）与容错阈值])

  // 左侧棋盘格：3x3 数据比特 + 交错 X/Z 校验格
  rect((9.15, 2.55), (13.05, 6.65), radius: 0.1, fill: white, stroke: 0.7pt + border)
  rect((9.75, 4.95), (11.1, 6.15), fill: green_bg, stroke: 0.7pt + green)
  rect((11.1, 4.95), (12.45, 6.15), fill: orange_bg, stroke: 0.7pt + orange)
  rect((9.75, 3.75), (11.1, 4.95), fill: orange_bg, stroke: 0.7pt + orange)
  rect((11.1, 3.75), (12.45, 4.95), fill: green_bg, stroke: 0.7pt + green)
  content((10.42, 5.55), anchor: "center", tiny(text(fill: green)[Z校验]))
  content((11.78, 5.55), anchor: "center", tiny(text(fill: orange)[X校验]))
  content((10.42, 4.35), anchor: "center", tiny(text(fill: orange)[X校验]))
  content((11.78, 4.35), anchor: "center", tiny(text(fill: green)[Z校验]))

  for r in range(3) {
    for c in range(3) {
      let cx = 9.75 + c * 1.35
      let cy = 3.75 + r * 1.2
      circle((cx, cy), radius: 0.16, fill: blue, stroke: white)
    }
  }
  content((11.1, 3.05), anchor: "center", tiny(text(fill: blue)[蓝点：数据比特]))

  // 右侧阈值衰减规则盒
  boxnode(draw, (13.3, 4.65), (17.3, 6.65),
    tiny(text(fill: green)[$p < 1%$：阈值以下\ 随码距 $d$ 指数抑错\ $p_L approx 0.1 (p/p_"th")^((d+1)/2)$]),
    bg: green_bg, c: green)

  boxnode(draw, (13.3, 2.55), (17.3, 4.35),
    small(text(fill: redc)[$p > 1%$：阈值以上\ 校验新错过多，越纠越错]),
    bg: red_bg, c: redc)

  // 底部开销核算框
  boxnode(draw, (9.2, 0.35), (17.25, 2.2),
    small(text(fill: ink)[伴随式奇偶测量离散化噪声且不坍缩逻辑态\ $p = 0.1%, p_L <= 10^(-12) => d = 23$\ 单逻辑比特需 $2 d^2 - 1 = 1057$ 物理比特]),
    bg: blue_bg, c: blue)
})
