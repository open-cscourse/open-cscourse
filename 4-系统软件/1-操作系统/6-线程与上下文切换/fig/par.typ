// 第 3 步：n 条内核线程各空转 0.4 秒时的墙上时间与处理器时间。墙上时间不动而处理器时间
// 成倍增长，就是并行的证据。数据由 ../code/t3.c 的 par 模式测得。
#import "common.typ": *
#show: base
#let ns = (1, 2, 4)
#let cpu = (0.40, 0.77, 1.24)
#canvas(length: 1cm, {
  import draw: *
  let x0 = 1.6
  let sx(v) = x0 + v * 3.6
  line((x0, 0.3), (x0, 3.3), stroke: 0.7pt + ink)
  for v in (0.0, 0.5, 1.0, 1.5) {
    content((sx(v), 0.15), anchor: "north", small(str(v)))
    line((sx(v), 0.3), (sx(v), 3.3), stroke: (paint: luma(225), thickness: 0.4pt))
  }
  content((sx(0.75), -0.12), anchor: "north", small[秒])
  for i in range(3) {
    let y = 2.7 - i * 0.95
    content((x0 - 0.15, y + 0.3), anchor: "east", small[#ns.at(i) 条线程])
    rect((x0, y + 0.33), (sx(0.40), y + 0.63), stroke: 0.7pt + ink, fill: grey)
    rect((x0, y), (sx(cpu.at(i)), y + 0.3), stroke: 0.8pt + accent, fill: accent.lighten(65%))
    content((sx(cpu.at(i)) + 0.1, y + 0.15), anchor: "west", small(str(cpu.at(i))))
  }
  content((sx(0.42), 3.33), anchor: "south-west", small[灰色是墙上时间，蓝色是处理器时间])
})
