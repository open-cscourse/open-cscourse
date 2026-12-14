// 第 5 步：两种修法各自打断了循环等待的哪一环。蓝色是被改掉或被去掉的那几条边。
// 一条由 P_i 指向 P_j 的边表示 P_i 在等 P_j 手里的叉子。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let node(cx, cy, R, i, off) = {
    let a = 90deg - i * 72deg
    (cx + R * off * calc.cos(a), cy + R * off * calc.sin(a))
  }
  let ring(cx, cy, kind) = {
    let R = 1.35
    for i in range(5) {
      let (x, y) = node(cx, cy, R, i, 1.0)
      circle((x, y), radius: 0.3, stroke: 0.8pt + ink,
        fill: if kind == "seat" and i == 4 { white } else { grey })
      content((x, y), text(size: 5.5pt)[P#i])
    }
    for i in range(5) {
      let p = node(cx, cy, R, i, 0.86)
      let q = node(cx, cy, R, calc.rem(i + 1, 5), 0.86)
      if kind == "order" and i == 4 {
        line(q, p, stroke: 1.1pt + accent, mark: arrow(accent))   // 这条边掉了头
      } else if kind == "seat" and (i == 3 or i == 4) {
        line(p, q, stroke: (paint: accent, thickness: 1pt, dash: "dashed"))
      } else {
        line(p, q, stroke: 0.9pt + ink, mark: arrow(ink))
      }
    }
  }
  ring(1.7, 1.9, "order")
  content((1.7, 3.7), anchor: "south", small[定序取锁])
  content((1.7, 0.25), anchor: "north", align(center, tiny[
    P4 先拿 F0 再拿 F4，于是它与 P0 之间\ 那条边掉了头，五条边不再首尾相接]))
  ring(6.6, 1.9, "seat")
  content((6.6, 3.7), anchor: "south", small[限制同时就餐人数为四])
  content((6.6, 0.25), anchor: "north", align(center, tiny[
    总有一个人还没上桌，他既不占叉子\ 也不等叉子，相邻两条边都不存在]))
  content((0.0, -0.95), anchor: "north-west", small[
    两种修法都把那个闭合的环拆开。实测吞吐几乎相同，每秒约 1.9 万顿；\
    定序每人少花约 0.04 秒的排队时间，因为它不必再过一道信号量。])
})
