// 第 2 步：协作式调度器的时间线。上半段三条执行流轮流让出，交替推进；
// 下半段执行流 C 拿到处理器之后不再让出，另外两条（红色虚线）整整 300 毫秒一步没动。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let names = ([A], [B], [C])
  let lane(base, i) = base + (2 - i) * 0.55
  let draw_lanes(base, label) = {
    for i in range(3) {
      content((-0.1, lane(base, i) + 0.17), anchor: "east", small(names.at(i)))
      line((0, lane(base, i) + 0.17), (9.6, lane(base, i) + 0.17),
        stroke: (paint: luma(205), thickness: 0.5pt))
    }
    let _ = label
  }
  // 上半段：轮流让出
  draw_lanes(2.9, [])
  for k in range(15) {
    let i = calc.rem(k, 3)
    let x = 0.1 + k * 0.3
    rect((x, lane(2.9, i)), (x + 0.24, lane(2.9, i) + 0.34),
      stroke: 0.6pt + accent, fill: accent.lighten(70%))
  }
  content((0, 2.78), anchor: "north-west",
    small[每条跑一小段就调用 `co_yield()`，三条交替推进，实测一次切换 12.8 纳秒])

  // 下半段：一条不让出
  draw_lanes(0.5, [])
  for k in range(6) {
    let i = calc.rem(k, 3)
    let x = 0.1 + k * 0.3
    rect((x, lane(0.5, i)), (x + 0.24, lane(0.5, i) + 0.34),
      stroke: 0.6pt + accent, fill: accent.lighten(70%))
  }
  rect((1.9, lane(0.5, 2)), (9.0, lane(0.5, 2) + 0.34), stroke: 0.9pt + accent,
    fill: accent.lighten(45%))
  content((5.45, lane(0.5, 2) + 0.17), small[C 占着处理器算了 300 毫秒])
  for i in (0, 1) {
    line((1.9, lane(0.5, i) + 0.17), (9.0, lane(0.5, i) + 0.17),
      stroke: (paint: warn, thickness: 1pt, dash: "dashed"))
    content((5.45, lane(0.5, i) + 0.17), anchor: "center",
      box(fill: white, inset: 1pt, small(text(fill: warn, [一步也没动]))))
  }
})
