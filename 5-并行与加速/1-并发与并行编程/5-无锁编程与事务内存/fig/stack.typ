// 第 0 步：锁保护的并发栈，以及持锁线程被抢占时后面的人要等多久。
// 红色是等待者空转的时间，灰色是持锁线程被抢占、不在处理器上的那一段。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：数据结构
  content((0, 3.5), anchor: "west", small[一把锁护住整个栈])
  unit(draw, (0, 2.6), (1.1, 3.1), tiny[锁], bad: true)
  unit(draw, (0, 1.8), (1.1, 2.3), tiny[栈顶])
  for i in range(3) {
    let x = 1.6 + i * 1.0
    unit(draw, (x, 1.8), (x + 0.8, 2.3), tiny[#("ABC".at(i))], bg: white, w: 0.7pt)
    line((x - 0.5, 2.05), (x - 0.05, 2.05), stroke: 0.7pt + ink, mark: arrow(ink))
  }
  line((1.1, 2.05), (1.55, 2.05), stroke: 0.7pt + ink, mark: arrow(ink))
  content((0, 1.2), anchor: "north-west", note(4.6)[
    弹栈与压栈各自是一段临界区，同一时刻只许一条线程走进去。])

  // 右：一个处理器上四条线程的时间线
  let x0 = 5.6
  content((x0, 3.5), anchor: "west", small[线程多于处理器时])
  let row(y, name, segs) = {
    content((x0 - 0.15, y + 0.2), anchor: "east", tiny(name))
    let x = x0
    for (w, kind) in segs {
      let (fc, sc) = if kind == "cs" { (accent.lighten(70%), accent) }
        else if kind == "spin" { (warn.lighten(70%), warn) }
        else { (grey, luma(140)) }
      rect((x, y), (x + w, y + 0.4), fill: fc, stroke: 0.4pt + sc)
      x += w
    }
  }
  row(2.9, [T0], ((0.5, "cs"), (3.6, "idle"), (0.5, "cs")))
  row(2.3, [T1], ((0.5, "idle"), (4.1, "spin")))
  row(1.7, [T2], ((0.7, "idle"), (3.9, "spin")))
  row(1.1, [T3], ((0.9, "idle"), (3.7, "spin")))
  content((x0 + 0.25, 3.0), anchor: "south-west", tiny(text(fill: accent.darken(20%))[持锁]))
  content((x0 + 2.3, 3.0), anchor: "south-west", tiny(text(fill: luma(90))[被抢占，锁还在它手里]))
  content((x0 + 2.0, 1.0), anchor: "north-west", tiny(text(fill: warn)[其余三条线程空转到时间片用完]))
  content((x0, 0.5), anchor: "north-west", note(8.6)[
    四条线程各占一个逻辑处理器时，一次弹栈加压栈的最坏延迟是 5.4 毫秒；
    把八条线程挤到一个处理器上，最坏延迟涨到 160 至 312 毫秒，
    而中位数始终只有 0.03 微秒：绝大多数人没等，倒霉的那几个等掉了一整个时间片。])
})
