// Compiler instrumentation overhead vs hardware PMU overflow statistical sampling.
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 3.80), (16.50, 7.10), radius: 0.14, fill: bad.lighten(96%), stroke: 0.75pt + bad)
  content((6.30, 6.68), anchor: "center", small(text(fill: bad)[编译代码插桩（短函数植入钩子引发观察者效应）]))

  let x = 0.40
  let segs = (
    (0.95, "钩子", bad), (1.15, `f1`, accent), (0.95, "钩子", bad),
    (1.15, `f2`, accent), (0.95, "钩子", bad), (1.15, `f1`, accent),
    (0.95, "钩子", bad), (1.35, `f3`, accent), (0.95, "钩子", bad),
  )
  let cur = x
  for (w, lbl, col) in segs {
    box_node(draw, (cur, 4.95), (cur + w, 6.05), tiny[#lbl], bg: col.lighten(84%), c: col, r: 0.08)
    cur = cur + w + 0.12
  }
  line((0.40, 4.40), (11.00, 4.40), stroke: 0.85pt + bad, mark: biarrow(bad))
  content((5.70, 4.10), anchor: "center", tiny(text(fill: bad)[钩子膨胀拉长执行时间并扭曲热点排序]))
  box_node(draw, (12.15, 4.45), (16.15, 6.30), tiny[调用次数精确\ 高频函数失真], bg: white, c: bad)

  rect((0, 0.15), (16.50, 3.45), radius: 0.14, fill: accent.lighten(96%), stroke: 0.75pt + accent)
  content((6.30, 3.05), anchor: "center", small(text(fill: accent)[硬件 PMU 溢出采样（零插桩运行并周期中断记栈）]))

  let fast = ((1.15, `f1`), (1.15, `f2`), (1.15, `f1`), (1.35, `f3`), (1.15, `f1`))
  let cf = 0.40
  for (w, lbl) in fast {
    box_node(draw, (cf, 1.70), (cf + w, 2.65), tiny[#lbl], bg: accent.lighten(84%), c: accent, r: 0.08)
    cf = cf + w + 0.10
  }

  line((2.55, 0.90), (2.55, 1.68), stroke: 0.9pt + ok, mark: arrow(ok))
  line((5.65, 0.90), (5.65, 1.68), stroke: 0.9pt + ok, mark: arrow(ok))
  box_node(draw, (0.40, 0.35), (8.05, 0.90), tiny(text(fill: ok)[硬件计数器每满 K 周期触发中断抓取 PC 与调用栈]), bg: white, c: ok, r: 0.08)

  box_node(draw, (12.15, 0.80), (16.15, 2.65), tiny[开销低于 2%\ 精确采样防滑移], bg: white, c: ok)
})
