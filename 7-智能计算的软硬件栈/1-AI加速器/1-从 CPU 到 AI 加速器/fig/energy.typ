// 45 纳米工艺下算术运算与各级存储访存的单次能耗对照（Horowitz, ISSCC 2014，访存按 32 位字计）。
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
    ([片外 DRAM 读（32 位字）], 1300.0, c_ctrl),
  )
  for (i, (name, pj, col)) in rows.enumerate() {
    let y = -i * 0.78
    content((-0.25, y + 0.24), anchor: "east", small(name))
    rect((0, y), (X(pj), y + 0.48), fill: col.lighten(32%), stroke: 0.7pt + col)
    content((X(pj) + 0.18, y + 0.24), anchor: "west", small[#pj pJ])
  }
  // 5650x 对比标注
  line((X(0.23), 0.72), (X(1300), 0.72), stroke: 0.8pt + c_ctrl, mark: (start: "<", end: ">", fill: c_ctrl, scale: 0.5))
  content(((X(0.23) + X(1300)) / 2, 0.96), tiny(text(fill: c_ctrl)[*片外访存能耗约为 8 位乘加的 5650 倍，8 KiB SRAM 的 130 倍*]))

  line((0, -3.55), (X(2800), -3.55), stroke: 0.8pt + ink, mark: arrow(ink))
  for pj in (0.1, 1, 10, 100, 1000) {
    line((X(pj), -3.55), (X(pj), -3.68), stroke: 0.7pt + ink)
    content((X(pj), -3.82), small[#pj], anchor: "north")
  }
  content((X(22), -4.28), small[单次操作能耗（pJ，对数坐标，45 nm 工艺估计）])
})
