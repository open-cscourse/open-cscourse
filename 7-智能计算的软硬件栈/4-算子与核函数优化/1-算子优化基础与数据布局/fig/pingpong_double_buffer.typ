// 7.4.1 单缓冲串行等待对比乒乓双缓冲隐藏片外访存延迟时间线
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  let sx = 2.85
  let lw = 2.05
  let cw = 2.35

  // 上框：单缓冲串行模式
  rect((0, 3.85), (17.5, 6.45), radius: 0.16, fill: bg_grey, stroke: 0.85pt + c_grey)
  content((8.75, 6.02), anchor: "center",
    small[单缓冲串行执行（仅用 `buf0`，搬运与计算交替空转，总周期 $N(t_"load" + t_"comp")$）])

  content((0.35, 4.82), anchor: "west", small[单缓冲时间轴])
  for k in range(3) {
    let x0 = sx + k * (lw + cw)
    box_node(draw, (x0, 4.30), (x0 + lw, 5.35),
      small[DMA 搬块 #k], tone: "orange")
    box_node(draw, (x0 + lw, 4.30), (x0 + lw + cw, 5.35),
      small[计算块 #k], tone: "blue")
  }
  content((16.75, 4.82), anchor: "center", small[...])

  // 下框：乒乓双缓冲流水模式
  rect((0, 0.25), (17.5, 3.45), radius: 0.16, fill: bg_green.lighten(55%), stroke: 0.85pt + c_green)
  content((8.75, 3.02), anchor: "center",
    small(text(fill: c_green)[乒乓双缓冲流水（`buf0` 与 `buf1` 交替重叠，总周期 $t_"load" + (N - 1) max(t_"load", t_"comp") + t_"comp"$）]))

  content((0.35, 2.15), anchor: "west", small[异步 DMA 轨])
  content((0.35, 1.05), anchor: "west", small[计算核心轨])

  let step = cw
  for k in range(4) {
    let bname = if calc.rem(k, 2) == 0 { "buf0" } else { "buf1" }
    let btone = if calc.rem(k, 2) == 0 { "orange" } else { "blue" }
    let lx = if k == 0 { sx } else { sx + lw + (k - 1) * step }
    box_node(draw, (lx, 1.72), (lx + lw, 2.56),
      tiny[搬 #k 入 #raw(bname)], tone: btone)
    let cx = sx + lw + k * step
    box_node(draw, (cx, 0.62), (cx + cw, 1.46),
      tiny[算 #k（#raw(bname)）], tone: "green")
  }

  line((sx, 0.42), (16.9, 0.42), stroke: 0.85pt + ink, mark: arrow(ink))
})
