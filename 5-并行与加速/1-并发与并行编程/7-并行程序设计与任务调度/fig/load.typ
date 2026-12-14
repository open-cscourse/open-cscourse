// 第 0 步之前：被积分的那个函数长什么样，以及 8 个段的耗时相差多少。
// 上面是被积函数的示意，尖峰密的段要细分很多层；下面是各段实测的耗时，数字由 ../code/t0.c 的
// 串行基准分段测得（多轮取最快）。蓝色是耗时最长的那一段。
#import "common.typ": *
#show: base
#let ks = (2, 32, 16, 8, 16, 4, 4, 8)
#let ms = (2.43, 198.92, 57.63, 16.44, 56.37, 5.89, 5.90, 16.78)
#canvas(length: 1cm, {
  import draw: *
  let w = 1.5
  // 上：被积函数的尖峰密度
  for g in range(8) {
    let x0 = g * w
    rect((x0, 2.5), (x0 + w, 3.5), stroke: 0.5pt + luma(170), fill: white)
    let k = ks.at(g)
    let n = calc.min(k, 16)
    for j in range(n) {
      let xp = x0 + w * (j + 0.5) / n
      line((xp, 2.55), (xp, 3.35), stroke: 0.6pt + (if g == 1 { accent } else { luma(130) }))
    }
    content((x0 + w / 2, 3.62), anchor: "south", tiny[#k 个尖峰])
  }
  content((-0.15, 3.0), anchor: "east", small[被积函数])
  // 下：各段实测耗时
  let yb = 0.55
  for g in range(8) {
    let x0 = g * w
    let h = 1.6 * ms.at(g) / 200.0
    rect((x0 + 0.12, yb), (x0 + w - 0.12, yb + h), stroke: 0.5pt + ink,
      fill: if g == 1 { accent.lighten(55%) } else { grey })
    content((x0 + w / 2, yb + h + 0.06), anchor: "south", tiny[#ms.at(g) 毫秒])
    content((x0 + w / 2, yb - 0.12), anchor: "north", tiny[第 #g 段])
  }
  line((0, yb), (8 * w, yb), stroke: 0.8pt + ink)
  content((-0.15, yb + 0.8), anchor: "east", small[实测耗时])
  content((0, -0.55), anchor: "north-west", box(width: 11.8cm, small[
    区间 $[0, 512)$ 按 64 个单元一段分成 8 段，每段里的尖峰个数不同。尖峰越密，
    被积函数越贵，自适应积分要细分的层数也越多，两者叠加之后第 1 段的耗时是第 0 段的 81.7 倍，
    一段就占去整个积分的 55.2%。串行跑完全程 0.360 秒。]))
})
