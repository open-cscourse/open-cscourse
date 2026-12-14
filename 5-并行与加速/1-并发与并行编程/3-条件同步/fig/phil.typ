// 第 5 步：五位哲学家各自先拿起左手那把叉子之后形成的循环等待。
// 红色是那个闭合的等待环，它就是死锁。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let R = 2.1
  let cx = 2.6
  let cy = 2.4
  // 五位哲学家与五把叉子
  for i in range(5) {
    let a = 90deg - i * 72deg
    let (x, y) = (cx + R * calc.cos(a), cy + R * calc.sin(a))
    circle((x, y), radius: 0.44, stroke: 1pt + ink, fill: grey)
    content((x, y), tiny[P#i])
    let b = a - 36deg
    let (fx, fy) = (cx + R * 0.66 * calc.cos(b), cy + R * 0.66 * calc.sin(b))
    circle((fx, fy), radius: 0.26, stroke: 0.8pt + accent, fill: accent.lighten(80%))
    content((fx, fy), text(size: 5.5pt)[F#i])
  }
  // 每个人都握着左手那把，伸手去够右手那把，箭头连成一圈
  for i in range(5) {
    let a = 90deg - i * 72deg
    let b = a - 72deg
    let (x, y) = (cx + R * 0.93 * calc.cos(a), cy + R * 0.93 * calc.sin(a))
    let (x2, y2) = (cx + R * 0.93 * calc.cos(b), cy + R * 0.93 * calc.sin(b))
    line((x, y), (x2, y2), stroke: 1pt + warn, mark: arrow(warn))
  }
  content((cx, cy), align(center, tiny(text(fill: warn)[五条\ “等它”\ 连成一圈])))
  content((5.3, 3.9), anchor: "west", small[每人先拿左手那把叉子，])
  content((5.3, 3.35), anchor: "west", small[再拿右手那把。])
  content((5.3, 2.75), anchor: "west", small[五个人同时拿到第一把之后，])
  content((5.3, 2.25), anchor: "west", small[第二把都在邻座手里，谁也不放。])
  content((5.3, 1.55), anchor: "west", small(text(fill: warn)[实测一顿饭也没吃成就卡住；]))
  content((5.3, 1.05), anchor: "west", small(text(fill: warn)[不人为撑开窗口时，也在几百顿]))
  content((5.3, 0.55), anchor: "west", small(text(fill: warn)[之内卡住。]))
})
