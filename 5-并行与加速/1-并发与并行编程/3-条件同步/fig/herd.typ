// 第 3 步：八个消费者共用一个条件变量并 broadcast，与各用一个并 signal 的对比。
// 红色是白叫醒的那一部分。数据取自 ../code/q3.c。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let scale = 5.4 / 13500
  // 上面一行：一个条件变量加 broadcast
  content((0.0, 2.9), anchor: "west", small[一个条件变量，改完状态就 `broadcast`])
  rect((0.3, 2.1), (0.3 + 1948 * scale, 2.55), stroke: 0.6pt + good, fill: good.lighten(75%))
  rect((0.3 + 1948 * scale, 2.1), (0.3 + 13079 * scale, 2.55),
    stroke: 0.6pt + warn, fill: warn.lighten(80%))
  content((0.3 + 13079 * scale + 0.15, 2.32), anchor: "west",
    tiny[共唤醒 13079 次，其中 11131 次白叫])
  // 下面一行：两个条件变量加 signal
  content((0.0, 1.5), anchor: "west", small[两个条件变量，各叫各的，只 `signal`])
  rect((0.3, 0.7), (0.3 + 1901 * scale, 1.15), stroke: 0.6pt + good, fill: good.lighten(75%))
  rect((0.3 + 1901 * scale, 0.7), (0.3 + 2005 * scale, 1.15),
    stroke: 0.6pt + warn, fill: warn.lighten(80%))
  content((0.3 + 2005 * scale + 0.15, 0.92), anchor: "west",
    tiny[共唤醒 2005 次，其中 104 次白叫])
  // 图例
  rect((0.3, 0.1), (0.6, 0.38), stroke: 0.6pt + good, fill: good.lighten(75%))
  content((0.7, 0.24), anchor: "west", tiny[醒来就能干活])
  rect((2.6, 0.1), (2.9, 0.38), stroke: 0.6pt + warn, fill: warn.lighten(80%))
  content((3.0, 0.24), anchor: "west", tiny[醒来发现条件仍不成立，只好再睡])
  content((0.0, -0.3), anchor: "north-west", small[
    同一件事，前者用掉 0.254 秒处理器时间、耗时 0.165 秒，后者 0.132 秒、耗时 0.121 秒。])
})
