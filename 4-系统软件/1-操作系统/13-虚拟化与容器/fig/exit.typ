// 第 2 步：硬件给出根模式与非根模式，进出各有明确的指令与原因；一次来回的代价
// 按 VMware 在 2012 年测得的数据逐代下降。蓝色是客户机在跑的那一段，红色是停下来的那一段。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上半：一次进出
  unit(draw, (0, 3.6), (2.6, 4.3), small[根模式\ 监控器在跑])
  unit(draw, (3.6, 3.6), (6.6, 4.3), small[非根模式\ 客户机在跑，自己改页表、\ 自己收系统调用], new: true)
  unit(draw, (7.6, 3.6), (10.2, 4.3), small[根模式\ 监控器处理这次退出])
  line((2.6, 3.95), (3.6, 3.95), stroke: 0.9pt + accent, mark: arrow(accent))
  content((3.1, 4.05), anchor: "south", tiny[`vmlaunch`\ `vmresume`])
  line((6.6, 3.95), (7.6, 3.95), stroke: 0.9pt + warn, mark: arrow(warn))
  content((7.1, 4.05), anchor: "south", tiny[退出])
  content((5.1, 3.45), anchor: "north", tiny[进出之间，整套特权状态由硬件在 VMCS 里存下又装回])

  // 下半：逐代的来回代价
  let bars = (("Prescott", 3963), ("Merom", 1579), ("Penryn", 1266),
              ("Nehalem", 1009), ("Westmere", 761), ("Sandy Bridge", 784))
  let x0 = 1.5
  let u = 0.00055
  for (i, (name, cyc)) in bars.enumerate() {
    let y = 2.6 - i * 0.37
    content((x0 - 0.15, y + 0.13), anchor: "east", tiny(name))
    rect((x0, y), (x0 + cyc * u, y + 0.26), fill: accent.lighten(72%), stroke: 0.5pt + accent)
    content((x0 + cyc * u + 0.1, y + 0.13), anchor: "west", tiny[#cyc 拍])
  }
  let y = 2.6 - 6 * 0.37
  content((x0 - 0.15, y + 0.13), anchor: "east", tiny[嵌套一层之后])
  rect((x0, y), (x0 + 9794 * u, y + 0.26), fill: warn.lighten(78%), stroke: 0.5pt + warn)
  content((x0 + 9794 * u + 0.1, y + 0.13), anchor: "west", tiny[9794 拍])
})
