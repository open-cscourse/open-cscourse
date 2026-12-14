// 回头看：同一个并发栈的三种做法，在处理器够用和不够用两种情形下的吞吐与最坏延迟。
// 蓝色是无锁，灰色是锁，红色标出那条被抢占拖垮的尾延迟。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let panel(x0, title, rows, maxv, unit) = {
    content((x0, 3.3), anchor: "west", small(title))
    for (i, r) in rows.enumerate() {
      let (name, v, tag, col) = r
      let y = 2.7 - i * 0.56
      content((x0 - 0.15, y + 0.17), anchor: "east", tiny(name))
      rect((x0, y), (x0 + v / maxv * 2.3, y + 0.34), fill: col.lighten(70%), stroke: 0.4pt + col)
      content((x0 + v / maxv * 2.3 + 0.1, y + 0.17), anchor: "west", tiny(tag))
    }
    content((x0 - 0.9, 0.95), anchor: "north-west", box(width: 5.4cm, tiny(unit)))
  }
  panel(2.3, [四条线程各占一个处理器], (
    ([锁], 5.22, [每秒 5.2 兆次], luma(120)),
    ([无锁，带计数的指针], 3.61, [每秒 3.6 兆次], accent),
  ), 5.22, [处理器够用时，争用的代价两边都要付，而无锁还多付一条双字指令。])
  panel(7.8, [八条线程挤一个处理器], (
    ([锁], 6.3, [每秒 3.5 至 9.1 兆次，最坏 160 至 312 毫秒], warn),
    ([无锁，带计数的指针], 13.0, [每秒 13 兆次，最坏 36 至 52 毫秒], accent),
  ), 13.0, [线程多于处理器时，无锁不会被某条被抢占的线程卡住。])
  content((1.4, 0.4), anchor: "north-west", note(12.6)[
    无锁换来的不是吞吐，而是“没有哪一条线程能把别人堵住”。
    处理器够用时锁反而快一半，线程多于处理器时无锁快一两倍，而且最坏一次只有锁版的四分之一。])
})
