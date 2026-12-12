// 各种写法处理一个元素平均发出多少条指令。数据由 ../code/ 下各步测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let L = 10.0 / 2.0                 // 横轴：每条指令画 5 厘米
  let rows = (
    ([标量循环], 7.000, "7.000", false),
    ([打包 4 个元素], 1.772, "1.772", false),
    ([打包 8 个元素], 0.901, "0.901", false),
    ([打包 8 个元素并把乘加融合], 0.774, "0.774", false),
    ([长度无关，硬件一轮做 8 个], 1.134, "1.134", true),
    ([长度无关，硬件一轮做 16 个], 0.568, "0.568", true),
    ([长度无关，硬件一轮做 32 个], 0.290, "0.290", true),
  )
  // 横轴
  line((0, -0.25), (10.3, -0.25), stroke: 0.7pt + ink)
  for k in range(5) {
    let x = k * 0.5 * L
    line((x, -0.25), (x, -0.38), stroke: 0.7pt + ink)
    content((x, -0.45), anchor: "north", text(size: 6pt)[#(k * 0.5)])
  }
  content((10.3, 5.65), anchor: "south-east", small[每个元素平均发出的指令条数])
  for (i, (label, v, vt, new)) in rows.enumerate() {
    let y = 4.9 - i * 0.72
    let w = calc.min(v * L, 10.0)
    let col = if new { accent } else { ink }
    rect((0, y), (w, y + 0.44), stroke: 0.8pt + col,
      fill: if new { accent.lighten(80%) } else { grey })
    content((-0.15, y + 0.22), anchor: "east", small(label))
    if v * L > 10.0 {
      // 条太长，在中间折断
      rect((4.8, y - 0.04), (5.3, y + 0.48), stroke: none, fill: white)
      for dx in (4.85, 5.2) {
        line((dx, y - 0.04), (dx + 0.14, y + 0.22), (dx, y + 0.48), stroke: 0.8pt + col)
      }
    }
    content((w + 0.15, y + 0.22), anchor: "west", text(size: 6.5pt, fill: col)[#vt])
  }
})
