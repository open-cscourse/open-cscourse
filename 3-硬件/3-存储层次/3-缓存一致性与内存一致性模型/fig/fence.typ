// 第 10 步：屏障。屏障要等本核的存储缓冲排空之后才能完成，后面的读也就不会再抢在前面的写之前。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let X(t) = t * 1.3
  let box(a, b, y, body, new: false, h: 1.3) = {
    rect((X(a), y), (X(b), y + h), radius: 0.1, stroke: 0.9pt + if new { accent } else { ink },
      fill: if new { accent.lighten(78%) } else { grey })
    content(((X(a) + X(b)) / 2, y + h / 2), small(body))
  }
  content((-0.3, 4.65), small[核执行的指令], anchor: "east")
  content((-0.3, 2.3), small[存储缓冲里的内容], anchor: "east")
  box(0, 2.5, 4.0, [x = 1])
  box(2.6, 7.2, 4.0, [fence，等待缓冲排空], new: true)
  box(7.3, 10, 4.0, [r1 = y])
  box(0.6, 7.2, 1.7, [x = 1 在缓冲里等待写入缓存], h: 1.2)
  line((X(7.2), 4.0), (X(7.2), 2.9), stroke: 1.2pt + accent, mark: arrow(accent))
  content((X(7.4), 3.35), text(size: 6.5pt, fill: accent)[x = 1 写入缓存，对其他核可见], anchor: "west")
  line((0, 0.8), (X(10.6), 0.8), stroke: 0.9pt + ink, mark: arrow(ink))
  content((X(5), 0.6), small[时间], anchor: "north")
})
