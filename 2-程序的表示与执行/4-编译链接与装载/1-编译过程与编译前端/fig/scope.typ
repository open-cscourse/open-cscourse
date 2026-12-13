// 第 3 步：符号表随块的进出压栈弹栈，查名字从里往外找。槽号由 ../code/m3.c 实际分配。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 三层作用域
  let frame(y, h, label, items, new: false) = {
    rect((0, y), (4.3, y + h), radius: 0.1,
      stroke: 1pt + if new { accent } else { ink }, fill: if new { accent.lighten(92%) } else { grey })
    content((0.15, y + h - 0.2), anchor: "north-west", tiny(text(fill: accent, label)))
    let yy = y + h - 0.55
    for it in items {
      content((0.3, yy), anchor: "west", tiny(it))
      yy = yy - 0.35
    }
  }
  frame(3.1, 1.0, [深度 0　形参], ([`n: int` → 槽 0],))
  frame(1.7, 1.3, [深度 1　函数体], ([`a: int` → 槽 1　`b: int` → 槽 2], [`i: int` → 槽 3]))
  frame(0.4, 1.0, [深度 2　while 的块], ([`t: int` → 槽 4],), new: true)
  line((4.5, 3.6), (4.5, 0.9), stroke: 1pt + accent, mark: (end: ">", fill: accent, scale: 0.6))
  content((4.65, 2.2), anchor: "west", tiny[查名字\ 从里\ 往外])
})
