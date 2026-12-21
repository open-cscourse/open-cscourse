// 一次算术运算与一次访存操作的能耗对照（Horowitz, ISSCC 2014，45 nm 工艺，访存按 32 位字计）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let X(pj) = (calc.log(pj) + 1.0) * 2.15
  let rows = (
    ([8 位整数乘加], 0.23, c_comp),
    ([32 位浮点乘加], 4.6, c_comp),
    ([8 KiB 片上 SRAM 读], 10.0, c_mem),
    ([1 MiB 片上 SRAM 读], 100.0, c_mem),
    ([片外 DRAM 读], 1300.0, c_ctrl),
  )
  for (i, (name, pj, col)) in rows.enumerate() {
    let y = -i * 0.72
    content((-0.2, y + 0.24), anchor: "east", small(name))
    rect((0, y), (X(pj), y + 0.46), fill: col.lighten(35%), stroke: 0.6pt + col)
    content((X(pj) + 0.16, y + 0.24), anchor: "west", small[#pj pJ])
  }
  line((0, -3.35), (X(2600), -3.35), stroke: 0.8pt + ink, mark: arrow(ink))
  for pj in (0.1, 1, 10, 100, 1000) {
    line((X(pj), -3.35), (X(pj), -3.47), stroke: 0.7pt + ink)
    content((X(pj), -3.6), small[#pj], anchor: "north")
  }
  content((X(25), -4.05), small[单次操作能耗（pJ，对数坐标，45 nm 工艺）])
})
