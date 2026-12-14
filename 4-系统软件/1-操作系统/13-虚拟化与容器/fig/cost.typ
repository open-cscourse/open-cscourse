// 第 5 步：启动一个容器与启动一台虚拟机差了几个数量级。横轴是对数刻度。
// 前两根与最后一根由本机实测（../code/spawn.c 与 ../code/vm.py），第三根取自
// Firecracker 规格书给出的上界，那一行用灰色以示它不是本机测得的。
#import "common.typ": *
#show: base
#let lg(v) = calc.log(v) / calc.log(10.0)
#canvas(length: 1cm, {
  import draw: *
  let x0 = 3.5
  let u = 1.05                                  // 每十倍 1.05 厘米
  let bars = (
    ([一次 `fork` 加 `exec`], 1.01, [1.01 毫秒], accent, [本机实测]),
    ([六类命名空间加 `exec`], 1.93, [1.93 毫秒], accent, [本机实测]),
    ([微虚拟机启动到用户代码], 125.0, [125 毫秒], ink, [Firecracker 规格书的上界]),
    ([本机逐条翻译启动一台客户机], 8830.0, [8.83 秒], warn, [本机实测，没有硬件辅助]),
  )
  for (i, (name, v, label, c, note)) in bars.enumerate() {
    let y = 2.4 - i * 0.62
    content((x0 - 0.15, y + 0.21), anchor: "east", tiny(name))
    rect((x0, y), (x0 + (lg(v) + 0.2) * u, y + 0.42), radius: 0.05,
      fill: c.lighten(78%), stroke: 0.5pt + c)
    content((x0 + (lg(v) + 0.2) * u + 0.1, y + 0.21), anchor: "west", tiny[#label　#note])
  }
  // 刻度
  line((x0, 0.05), (x0 + 4.6 * u, 0.05), stroke: 0.8pt + ink, mark: arrow(ink))
  for (e, t) in ((0, [1 毫秒]), (1, [10 毫秒]), (2, [100 毫秒]), (3, [1 秒]), (4, [10 秒])) {
    line((x0 + (e + 0.2) * u, 0.05), (x0 + (e + 0.2) * u, -0.07), stroke: 0.6pt + ink)
    content((x0 + (e + 0.2) * u, -0.14), anchor: "north", tiny(t))
  }
})
