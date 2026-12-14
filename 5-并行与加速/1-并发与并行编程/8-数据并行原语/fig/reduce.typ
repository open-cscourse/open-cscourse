// 第 1 步：归约的三种排法与各自的深度。蓝色是这一步新加的树形合并。
// 实测数字（两条线程、四条线程的加速比）由 ../code/m1.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 0.42
  // 左：线性链
  let x0 = 0.25
  cells(draw, x0, 3.3, 8, w, 0.34)
  for i in range(7) {
    let a = (x0 + i * w + w / 2, 3.3)
    let b = (x0 + (i + 1) * w + w / 2, 3.0)
    line(a, (a.at(0), 3.0), stroke: 0.6pt + ink)
    line((a.at(0), 3.0), b, stroke: 0.6pt + ink, mark: arrow(ink))
  }
  content((x0 + 4 * w, 3.78), anchor: "south", small[线性累加])
  content((x0 + 4 * w, 2.5), anchor: "north", tiny[深度 $n - 1$，一条线程 12.99 ms])
  content((x0 + 4 * w, 2.1), anchor: "north", tiny[每次加法 1.55 ns，即一次浮点加法的延迟])
  // 中：二叉树
  let x1 = 5.0
  cells(draw, x1, 3.3, 8, w, 0.34)
  let lev = (4, 2, 1)
  for (li, m) in lev.enumerate() {
    let yl = 3.3 - li * 0.42
    for j in range(m) {
      let span = int(8 / m)
      let cl = x1 + (j * span + span / 4) * w
      let cr = x1 + (j * span + 3 * span / 4) * w
      let cm = x1 + (j * span + span / 2) * w
      line((cl, yl), (cl, yl - 0.26), (cr, yl - 0.26), (cr, yl), stroke: 0.6pt + ink)
      circle((cm, yl - 0.26), radius: 0.075, fill: ink, stroke: none)
    }
  }
  content((x1 + 4 * w, 3.78), anchor: "south", small[树形归约])
  content((x1 + 4 * w, 2.5), anchor: "north", tiny[深度 $log_2 n$，一条线程 30.6 ms])
  content((x1 + 4 * w, 2.1), anchor: "north", tiny[加法次数一样，多的是递归与跳着走的访存])
  // 右：分段加树合并
  let x2 = 9.75
  cells(draw, x2, 3.3, 8, w, 0.34)
  for g in range(4) {
    let a = x2 + g * 2 * w + w / 2
    let b = x2 + g * 2 * w + 1.5 * w
    line((a, 3.3), (a, 3.04), (b, 3.04), (b, 3.3), stroke: 0.6pt + ink)
    line((b, 3.04), (b, 2.86), stroke: 0.6pt + accent, mark: arrow(accent))
  }
  for (li, m) in ((2, 1).enumerate()) { }
  for j in range(2) {
    line((x2 + (j * 4 + 1.5) * w, 2.86), (x2 + (j * 4 + 1.5) * w, 2.66),
      (x2 + (j * 4 + 3.5) * w, 2.66), (x2 + (j * 4 + 3.5) * w, 2.86), stroke: 0.7pt + accent)
  }
  line((x2 + 2.5 * w, 2.66), (x2 + 2.5 * w, 2.46), (x2 + 6.5 * w, 2.46),
    (x2 + 6.5 * w, 2.66), stroke: 0.7pt + accent)
  circle((x2 + 4.5 * w, 2.46), radius: 0.085, fill: accent, stroke: none)
  content((x2 + 4 * w, 3.78), anchor: "south", small(text(fill: accent)[分段累加再按树合并]))
  content((x2 + 4 * w, 2.26), anchor: "north", tiny[深度 $n slash p + log_2 p$])
  content((x2 + 4 * w, 1.9), anchor: "north", tiny[两条线程 1.86 倍，四条 1.97 倍])
  content((0, 1.55), anchor: "north-west", box(width: 14cm, small[
    三种排法的加法次数都是 $n - 1$ 次，深度却相差很远。把深度降下来并不自动变快：
    纯树形版本在一条线程上反而慢 2.35 倍。深度决定的是能快到哪里，不是现在多快。
    换了次序浮点结果也跟着变，线性累加得 15.4036827，树形归约得 16.5196037，
    相对误差相差五个数量级。]))
})
