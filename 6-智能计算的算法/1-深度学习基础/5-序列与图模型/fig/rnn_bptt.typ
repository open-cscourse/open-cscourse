// 6.1.5 循环神经网络按时间步展开与 BPTT 连乘梯度传播示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.08

  // 左侧折叠循环图 (0 .. 2.90)
  rect((0, 1.72), (2.90, 6.02), radius: 0.12, fill: grey.lighten(45%), stroke: 0.75pt + ink.lighten(35%))
  content((1.45, 5.72), anchor: "center", small[*折叠循环图*])

  unit(draw, (0.70, 2.05), (1.98, 2.60), small[$x_t$], bg: white)
  unit(draw, (0.70, 3.40), (1.98, 4.05), small[*$h_t$*], new: true, w: 0.9pt)
  unit(draw, (0.70, 4.80), (1.98, 5.35), small[$o_t, cal(L)_t$], bg: white)

  line((1.34, 2.60), (1.34, 3.40), stroke: 0.8pt + ink, mark: arrow(ink))
  content((1.08, 3.00), anchor: "east", tiny[$W_(x h)$])
  line((1.34, 4.05), (1.34, 4.80), stroke: 0.8pt + ink, mark: arrow(ink))
  content((1.08, 4.42), anchor: "east", tiny[$W_(h o)$])

  line((1.98, 3.88), (2.58, 3.88), (2.58, 3.56), (1.98, 3.56), stroke: 0.85pt + accent, mark: arrow(accent))
  content((2.34, 4.16), anchor: "center", tiny(text(fill: accent)[$W_(h h)$]))

  content((3.24, 3.75), anchor: "center", small[展开\ $->$])

  // 右侧按时间步展开 (3.58 .. 14.08)
  rect((3.58, 1.72), (W, 6.02), radius: 0.12, fill: white, stroke: 0.75pt + ink.lighten(35%))
  content((8.83, 5.72), anchor: "center", small[*按时间步展开的前向串行依赖（蓝）与反向 BPTT 雅可比连乘链（红）*])

  let xs = (4.10, 6.55, 9.00, 11.82)
  let bw = 1.36
  let tlabels = ([$1$], [$2$], [$3$], [$T$])

  content((3.82, 3.72), anchor: "center", tiny[$h_0$])
  line((3.96, 3.72), (xs.at(0), 3.72), stroke: 0.8pt + accent, mark: arrow(accent))

  for i in range(4) {
    let x = xs.at(i)
    let tl = tlabels.at(i)
    unit(draw, (x, 2.05), (x + bw, 2.58), small[$x_#tl$], bg: grey.lighten(35%))
    unit(draw, (x, 3.40), (x + bw, 4.05), small[*$h_#tl$*], new: true, w: 0.9pt)
    unit(draw, (x, 4.80), (x + bw, 5.34), small[$cal(L)_#tl$], bg: warn.lighten(92%), c: warn)

    line((x + bw / 2, 2.58), (x + bw / 2, 3.40), stroke: 0.75pt + ink, mark: arrow(ink))
    content((x + bw / 2 + 0.08, 2.95), anchor: "west", tiny[$W_(x h)$])
    line((x + bw / 2 - 0.10, 4.05), (x + bw / 2 - 0.10, 4.80), stroke: 0.75pt + ink, mark: arrow(ink))
    content((x + bw / 2 - 0.18, 4.42), anchor: "east", tiny[$W_(h o)$])
  }

  // L_T 向下回传梯度
  let xT = xs.at(3)
  line((xT + bw / 2 + 0.18, 4.80), (xT + bw / 2 + 0.18, 4.05), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((xT + bw / 2 + 0.28, 4.42), anchor: "west", tiny(text(fill: warn)[$(partial cal(L)_T) / (partial h_T)$]))

  // 时间步之间的前向与反向连线
  for i in range(3) {
    let xL = xs.at(i) + bw
    let xR = xs.at(i + 1)
    if i < 2 {
      line((xL, 3.85), (xR, 3.85), stroke: 0.85pt + accent, mark: arrow(accent))
      content(((xL + xR) / 2, 4.08), anchor: "center", tiny(text(fill: accent)[$W_(h h)$]))
      let jsub = if i == 0 { [$J_2$] } else { [$J_3$] }
      line((xR, 3.56), (xL, 3.56), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
      content(((xL + xR) / 2, 3.26), anchor: "center", tiny(text(fill: warn)[$#jsub^top$]))
    } else {
      line((xL, 3.85), (xL + 0.48, 3.85), stroke: 0.85pt + accent, mark: arrow(accent))
      content(((xL + xR) / 2, 3.72), anchor: "center", small[$dots.c$])
      line((xR - 0.48, 3.85), (xR, 3.85), stroke: 0.85pt + accent, mark: arrow(accent))
      content(((xL + xR) / 2, 4.12), anchor: "center", tiny(text(fill: accent)[共享 $W_(h h)$]))

      line((xR, 3.56), (xR - 0.48, 3.56), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
      line((xL + 0.48, 3.56), (xL, 3.56), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
      content(((xL + xR) / 2, 3.26), anchor: "center", tiny(text(fill: warn)[连乘 $J_T^top dots.c J_4^top$]))
    }
  }

  // 底部三栏机理归纳 (0 .. 14.08), 每栏宽 4.46 cm
  let cw = 4.46
  let cg = 0.35
  unit(draw, (0, 0.06), (cw, 1.48),
    align(center)[*梯度消失（奇异值上界 $< 1$）*\
      #tiny[$J_t = "diag"(1 - h_t^2) W_(h h)$ 连乘衰减\ 首步梯度趋零而遗忘远距上下文]],
    bg: grey.lighten(30%), w: 0.8pt)

  unit(draw, (cw + cg, 0.06), (2 * cw + cg, 1.48),
    align(center)[*梯度爆炸（谱半径显著 $> 1$）*\
      #tiny[反向连乘随跨度指数暴涨致溢出\ 需范数裁剪 $g <- min(1, tau / norm(g)_2) g$]],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  unit(draw, (2 * (cw + cg), 0.06), (W, 1.48),
    align(center)[*TBPTT 截断与串行依赖瓶颈*\
      #tiny[定长窗口阻断回传以省激活显存\ $h_t$ 依赖 $h_(t-1)$ 阻碍序列并行训练]],
    new: true, w: 0.8pt)
})
