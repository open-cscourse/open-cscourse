// 第 4 步：四种排序策略在同一串请求上的磁头轨迹。柱面 0 到 999，磁头从 500 出发，
// 请求按到达次序是 740 120 530 960 305 480 85 620。总移动量由 ../code/h4.c 算出。
#import "common.typ": *
#show: base
#let X(c) = 0.9 + c * 0.0105                      // 柱面号到横坐标
#canvas(length: 1cm, {
  import draw: *
  let reqs = (740, 120, 530, 960, 305, 480, 85, 620)
  let plans = (
    ("先来先服务", (740, 120, 530, 960, 305, 480, 85, 620), 3460),
    ("最短寻道", (480, 530, 620, 740, 960, 305, 120, 85), 1375),
    ("电梯", (530, 620, 740, 960, 480, 305, 120, 85), 1335),
    ("循环扫描", (530, 620, 740, 960, 85, 120, 305, 480), 1978),
  )
  for (k, (nm, order, total)) in plans.enumerate() {
    let top = 8.6 - k * 2.15
    content((0.7, top - 0.1), anchor: "east", small(nm))
    line((X(0), top), (X(999), top), stroke: 0.5pt + luma(180))
    for c in reqs { circle((X(c), top), radius: 0.05, fill: luma(150), stroke: none) }
    circle((X(500), top), radius: 0.07, fill: ink, stroke: none)
    content((X(500), top + 0.12), anchor: "south", small[磁头 500])
    let at = 500
    for (i, c) in order.enumerate() {
      let y0 = top - i * 0.21
      let y1 = top - (i + 1) * 0.21
      line((X(at), y0), (X(c), y1), stroke: 0.9pt + accent, mark: arrow(accent))
      at = c
    }
    content((X(999) + 0.15, top - 0.8), anchor: "west", small(text(fill: accent)[共 #total]))
  }
  content((X(0), 0.3), anchor: "north-west", small[柱面 0])
  content((X(999), 0.3), anchor: "north-east", small[柱面 999])
})
