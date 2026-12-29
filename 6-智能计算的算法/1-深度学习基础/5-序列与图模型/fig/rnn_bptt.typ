// 6.1.5 循环神经网络按时间展开共享权重与 BPTT 连乘梯度传播
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let W = 17.5

  // 左侧折叠循环单元 (0 .. 3.65)
  rect((0, 2.05), (3.65, 7.55), radius: 0.14, fill: grey.lighten(45%), stroke: 0.75pt + ink.lighten(30%))
  content((1.82, 7.12), anchor: "center", small[*折叠循环单元*])

  box-node(draw, (0.82, 2.45), (2.52, 3.18), small[$x_t$], bg: white)
  box-node(draw, (0.82, 4.15), (2.52, 4.95), small[*$h_t$*], hi: true, w: 0.9pt)
  box-node(draw, (0.82, 5.90), (2.52, 6.62), small[$o_t, cal(L)_t$], bg: white)

  line((1.67, 3.18), (1.67, 4.15), stroke: 0.8pt + ink, mark: arrow(ink))
  content((1.42, 3.66), anchor: "east", tiny[$W_(x h)$])
  line((1.67, 4.95), (1.67, 5.90), stroke: 0.8pt + ink, mark: arrow(ink))
  content((1.42, 5.42), anchor: "east", tiny[$W_(h o)$])

  line((2.52, 4.72), (3.24, 4.72), (3.24, 4.35), (2.52, 4.35), stroke: 0.85pt + accent, mark: arrow(accent))
  content((2.92, 5.06), anchor: "center", tiny(text(fill: accent)[$W_(h h)$]))

  content((4.10, 4.75), anchor: "center", small[展开\ $->$])

  // 右侧按时间步展开 (4.55 .. 17.50)
  rect((4.55, 2.05), (W, 7.55), radius: 0.14, fill: white, stroke: 0.75pt + ink.lighten(30%))
  content((11.02, 7.12), anchor: "center", small[*按时间步展开的前向串行链与反向梯度连乘链*])

  let xs = (5.35, 8.25, 11.15, 14.35)
  let bw = 1.65
  let tlabels = ([$1$], [$2$], [$3$], [$T$])

  content((4.88, 4.55), anchor: "center", tiny[$h_0$])
  line((5.08, 4.55), (xs.at(0), 4.55), stroke: 0.8pt + accent, mark: arrow(accent))

  for i in range(4) {
    let x = xs.at(i)
    let tl = tlabels.at(i)
    box-node(draw, (x, 2.45), (x + bw, 3.18), small[$x_#tl$], bg: grey.lighten(35%))
    box-node(draw, (x, 4.15), (x + bw, 4.95), small[*$h_#tl$*], hi: true, w: 0.9pt)
    box-node(draw, (x, 5.90), (x + bw, 6.62), small[$cal(L)_#tl$], bg: bad.lighten(92%), c: bad)

    line((x + bw / 2, 3.18), (x + bw / 2, 4.15), stroke: 0.75pt + ink, mark: arrow(ink))
    content((x + bw / 2 + 0.08, 3.66), anchor: "west", tiny[$W_(x h)$])
    line((x + bw / 2 - 0.15, 4.95), (x + bw / 2 - 0.15, 5.90), stroke: 0.75pt + ink, mark: arrow(ink))
    content((x + bw / 2 - 0.22, 5.42), anchor: "east", tiny[$W_(h o)$])
  }

  let xT = xs.at(3)
  line((xT + bw / 2 + 0.18, 5.90), (xT + bw / 2 + 0.18, 4.95), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
  content((xT + bw / 2 + 0.28, 5.42), anchor: "west", tiny(text(fill: bad)[$nabla_(h_T) cal(L)_T$]))

  for i in range(3) {
    let xL = xs.at(i) + bw
    let xR = xs.at(i + 1)
    if i < 2 {
      line((xL, 4.72), (xR, 4.72), stroke: 0.85pt + accent, mark: arrow(accent))
      content(((xL + xR) / 2, 5.02), anchor: "center", tiny(text(fill: accent)[$W_(h h)$]))
      let jsub = if i == 0 { [$J_2$] } else { [$J_3$] }
      line((xR, 4.35), (xL, 4.35), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
      content(((xL + xR) / 2, 3.98), anchor: "center", tiny(text(fill: bad)[$#jsub^top$]))
    } else {
      line((xL, 4.72), (xL + 0.45, 4.72), stroke: 0.85pt + accent, mark: arrow(accent))
      content(((xL + xR) / 2, 4.55), anchor: "center", small[$dots.c$])
      line((xR - 0.45, 4.72), (xR, 4.72), stroke: 0.85pt + accent, mark: arrow(accent))
      content(((xL + xR) / 2, 5.05), anchor: "center", tiny(text(fill: accent)[共享 $W_(h h)$]))

      line((xR, 4.35), (xR - 0.45, 4.35), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
      line((xL + 0.45, 4.35), (xL, 4.35), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
      content(((xL + xR) / 2, 3.98), anchor: "center", tiny(text(fill: bad)[$J_T^top dots.c J_4^top$]))
    }
  }

  // 底部双栏简洁归纳
  box-node(draw, (0, 0.08), (8.50, 1.72),
    align(center)[*雅可比连乘*：$J_t = "diag"(1 - h_t^2) W_(h h)$\
      #tiny[奇异值 $< 1$ 指数衰减，谱半径 $> 1$ 指数发散]],
    bg: bad.lighten(93%), c: bad, w: 0.8pt)

  box-node(draw, (9.00, 0.08), (W, 1.72),
    align(center)[*串行依赖瓶颈*：$h_t$ 依赖 $h_(t-1)$\
      #tiny[阻碍序列维并行训练；长流采用窗口截断 TBPTT]],
    hi: true, w: 0.8pt)
})
