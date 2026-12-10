// 第 3 步：LRU 替换。每一路记录最近一次被使用的时刻，缺失时替换时刻最小的一路。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.1pt + accent
  let way(x, y, blk, used, state) = {
    // state 取 "old"、"victim"、"new"、"hit"
    let c = if state == "old" { ink } else { accent }
    rect((x, y), (x + 3.2, y + 2.0), radius: 0.12, stroke: if state == "old" { 0.8pt + ink } else { 1.4pt + accent },
      fill: if state == "victim" { luma(215) } else if state == "old" { grey } else { accent.lighten(85%) })
    content((x + 1.6, y + 1.4), blk)
    content((x + 1.6, y + 0.6), text(size: 6.5pt, fill: c)[最近使用时刻 #used])
  }
  let blocks = ([A], [B], [C], [D])
  let t0 = (7, 9, 3, 8)
  // 三个时间点：初始状态；访问 E 缺失；再访问 A 命中
  content((-0.4, 4.0), text(weight: "bold")[访问前], anchor: "east")
  for k in range(4) { way(k * 3.6, 3.0, blocks.at(k), t0.at(k), if k == 2 { "victim" } else { "old" }) }
  content((6.9, 5.4), text(fill: accent, size: 6.5pt)[四路中最近使用时刻最小的是第 2 路，所以它是被替换的对象], anchor: "south")
  content((-0.4, 0.0), text(weight: "bold")[访问 E 缺失后], anchor: "east")
  for k in range(4) { way(k * 3.6, -1.0, if k == 2 { [E] } else { blocks.at(k) }, if k == 2 { 10 } else { t0.at(k) }, if k == 2 { "new" } else { "old" }) }
  content((-0.4, -4.0), text(weight: "bold")[再访问 A 命中后], anchor: "east")
  for k in range(4) { way(k * 3.6, -5.0, if k == 2 { [E] } else { blocks.at(k) }, if k == 0 { 11 } else if k == 2 { 10 } else { t0.at(k) }, if k == 0 { "hit" } else { "old" }) }
  line((7.2, 2.9), (7.2, 1.1), stroke: w, mark: arrow(accent))
  content((7.4, 2.0), text(size: 6.5pt, fill: accent)[访问块 E 缺失：替换第 2 路，时刻记为 10], anchor: "west")
  line((7.2, -1.1), (7.2, -2.9), stroke: w, mark: arrow(accent))
  content((7.4, -2.0), text(size: 6.5pt, fill: accent)[访问块 A 命中：时刻记为 11], anchor: "west")
})
