// 第 0 步：一次 acc[from].bal -= 1 其实是读出、减一、写回三件事。两条线程的三件事
// 交错起来，后写回的那一个把前一个的结果盖掉，账面上就凭空多出一块钱。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ([读出 bal], [], [1000000], false),
    ([], [读出 bal], [1000000], false),
    ([算出 999999], [], [1000000], false),
    ([], [算出 999999], [1000000], false),
    ([写回 999999], [], [999999], false),
    ([], [写回 999999], [999999], true),
  )
  let y0 = 4.6
  content((1.5, y0 + 0.75), anchor: "south", small[线程 T0])
  content((4.3, y0 + 0.75), anchor: "south", small[线程 T1])
  content((7.3, y0 + 0.75), anchor: "south", small[内存里的 `acc[0].bal`])
  line((11.0, y0 + 0.5), (11.0, y0 - 6 * 0.72 + 0.1), stroke: 0.7pt + ink,
    mark: (end: ">", fill: ink, scale: 0.6))
  content((11.15, y0 - 3 * 0.72), anchor: "west", small[时间])
  for (i, r) in rows.enumerate() {
    let (a, b, mem, bad) = r
    let y = y0 - i * 0.72
    if a != [] { box_(draw, (0.4, y - 0.26), (2.6, y + 0.26), tiny(a), col: accent) }
    if b != [] { box_(draw, (3.2, y - 0.26), (5.4, y + 0.26), tiny(b), col: good) }
    box_(draw, (6.4, y - 0.26), (8.2, y + 0.26), tiny(mem),
      col: if bad { warn } else { ink })
  }
  content((8.35, y0 - 5 * 0.72), anchor: "west", text(size: 6pt, fill: warn)[
    T1 把 T0 的结果盖掉了])
  content((0.0, y0 - 6 * 0.72 - 0.25), anchor: "north-west", small[
    两条线程各自扣了一块钱，账上却只少了一块。另一个账户那边同样会多算，\
    两处的误差方向不定，所以余额之和会上下乱跑而不是单调地少。])
})
