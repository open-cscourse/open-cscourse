// 第 3 步：一个线程块算一块 32×32 的 C，分四轮把 A 与 B 的一块搬进共享存储再复用。
// 蓝色是这一轮搬进片上的两块数据，灰色是这个块一共要扫过的那一条带。右边是一轮的次序，
// 两道屏障各挡住一次。事务数由 ../code/c3.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let s = 0.42
  let grid4(ox, oy, name, hit) = {
    for r in range(4) {
      for c in range(4) {
        let h = hit(r, c)
        rect((ox + c * s, oy + (3 - r) * s), (ox + c * s + s - 0.03,
          oy + (3 - r) * s + s - 0.03),
          stroke: 0.4pt + if h == 2 { accent.darken(10%) } else { luma(200) },
          fill: if h == 2 { accent.lighten(60%) } else if h == 1 { grey } else { white })
      }
    }
    content((ox + 2 * s, oy + 4 * s + 0.05), anchor: "south", tiny(name))
  }
  grid4(0, 0, [A 128×128], (r, c) => if r == 1 and c == 2 { 2 } else if r == 1 { 1 } else { 0 })
  grid4(2.1, 2.1, [B 128×128], (r, c) => if r == 2 and c == 1 { 2 } else if c == 1 { 1 } else { 0 })
  grid4(2.1, 0, [], (r, c) => if r == 1 and c == 1 { 2 } else { 0 })
  content((0.84, -0.2), anchor: "north", tiny[第 2 轮的 A 块])
  content((3.85, 2.94), anchor: "west", tiny[第 2 轮的 B 块])
  content((2.94, -0.2), anchor: "north", tiny[C 128×128，\ 这个线程块算一块])
  line((1.3, 0.84), (2.5, 0.84), stroke: 0.7pt + accent, mark: arrow(accent))
  line((2.73, 2.0), (2.73, 1.1), stroke: 0.7pt + accent, mark: arrow(accent))

  // 右：一轮的次序
  let bar(x, w, body, col) = {
    rect((x, 1.5), (x + w, 2.0), stroke: 0.5pt + col.darken(10%), radius: 0.05,
      fill: col.lighten(70%))
    content((x + w / 2, 1.75), tiny(body))
  }
  content((8.6, 2.6), anchor: "south", small[一轮里一个线程做的事])
  bar(4.9, 1.5, [2 次全局取数], accent)
  bar(6.4, 1.2, [2 次写共享], accent)
  rect((7.6, 1.4), (7.78, 2.1), stroke: 0.5pt + warn, fill: warn.lighten(70%))
  content((7.69, 2.15), anchor: "south", tiny[屏障])
  bar(7.78, 3.4, [32 次共享读取与乘加], gold)
  rect((11.18, 1.4), (11.36, 2.1), stroke: 0.5pt + warn, fill: warn.lighten(70%))
  content((11.27, 2.15), anchor: "south", tiny[屏障])
  content((4.9, 1.2), anchor: "north-west", tiny[
    一个线程每轮只读 2 个全局元素，却做 32 次乘加；全块 1024 个线程合起来\
    每轮读进 2048 个元素，刚好是两块 32×32。整层的取数事务从 327680 降到 16384，\
    算术强度从 0.199 升到 3.556 个乘加每字节。])
})
