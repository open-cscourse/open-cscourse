// 第 1 步：把样本区间切成两半，各算各的，最后汇合。
// 蓝色是这一步新加的两条线程与汇合点；每个样本只由它的序号算出，所以切法不影响结果。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 样本区间
  rect((0, 3.3), (5.0, 3.85), radius: 0.1, stroke: 1pt + ink, fill: grey)
  content((2.5, 3.575), small[样本序号 0 到 99999999，各算一半])
  line((2.5, 3.3), (2.5, 3.85), stroke: 1pt + accent)
  content((1.25, 3.95), anchor: "south", tiny[前一半])
  content((3.75, 3.95), anchor: "south", tiny[后一半])
  // 主线程与两条工作线程
  unit(draw, (0.3, 2.25), (1.9, 2.8), small[主线程创建两条线程])
  line((1.1, 2.25), (1.1, 1.9), stroke: 1pt + accent, mark: arrow(accent))
  unit(draw, (0, 1.3), (2.2, 1.85), tiny[线程 0 数 \[0, 5 千万)], new: true)
  unit(draw, (2.8, 1.3), (5.0, 1.85), tiny[线程 1 数 \[5 千万, 1 亿)], new: true)
  line((1.1, 2.25), (3.9, 2.25), stroke: 1pt + accent)
  line((3.9, 2.25), (3.9, 1.9), stroke: 1pt + accent, mark: arrow(accent))
  // 汇合
  line((1.1, 1.3), (1.1, 0.95), stroke: 1pt + accent)
  line((3.9, 1.3), (3.9, 0.95), stroke: 1pt + accent)
  line((1.1, 0.95), (3.9, 0.95), stroke: 1pt + accent)
  line((2.5, 0.95), (2.5, 0.75), stroke: 1pt + accent, mark: arrow(accent))
  unit(draw, (1.15, 0.2), (3.85, 0.72), small[汇合，两个部分和相加], new: true)
  content((2.5, 0.08), anchor: "north", tiny[汇合之前主线程读到的部分和可能还没写完])
  // 右边：时间与差额
  let bx = 6.4
  let u = 0.0105
  content((bx - 0.15, 3.3), anchor: "east", small[串行])
  rect((bx, 3.1), (bx + 498 * u, 3.5), fill: grey, stroke: 0.4pt + ink)
  content((bx + 249 * u, 3.3), tiny[0.498 秒])
  content((bx - 0.15, 2.5), anchor: "east", small[两条线程])
  rect((bx, 2.3), (bx + 255 * u, 2.7), fill: accent.lighten(75%), stroke: 0.4pt + accent)
  content((bx + 128 * u, 2.5), tiny[0.255 秒])
  rect((bx + 255 * u, 2.3), (bx + 498 * u, 2.7), fill: warn.lighten(85%),
    stroke: (dash: "dashed", paint: warn, thickness: 0.4pt))
  content((bx + 376 * u, 2.5), tiny(text(fill: warn)[省下的 0.243 秒]))
  content((bx, 1.85), anchor: "north-west", box(width: 7.4cm, small[
    加速比 $1.95$，效率 $98%$。差掉的那 $2%$ 不是创建线程的钱：按 4.1.6 测得的每条线程
    41.5 微秒算，两条也只占一亿个样本那半秒的万分之二。把样本数降到两万，固定开销才翻身
    做主，两条线程反而比一条慢。]))
})
