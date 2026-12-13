// 编译器概论：同一段源代码的三条执行路径。蓝色是翻译动作，灰色是被执行的东西。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  let row(y, title, boxes) = {
    content((-0.2, y + 0.3), anchor: "east", strong(title))
    let x = 0.0
    for (i, b) in boxes.enumerate() {
      let (w, label, new) = b
      unit(draw, (x, y), (x + w, y + 0.6), label, new: new)
      if i + 1 < boxes.len() {
        line((x + w, y + 0.3), (x + w + 0.45, y + 0.3), stroke: 0.9pt + accent, mark: ar)
      }
      x = x + w + 0.45
    }
  }
  row(2.6, [提前编译], (
    (1.9, small[源代码], false), (2.2, small[编译器], true), (2.3, small[本机机器码], false),
    (2.3, small[处理器执行], false)))
  row(1.3, [解释执行], (
    (1.9, small[源代码], false), (2.2, small[解释器], true), (2.3, small[边读边执行], false)))
  row(0.0, [即时编译], (
    (1.9, small[源代码], false), (2.2, small[编译成字节码], true), (2.3, small[虚拟机解释], false),
    (2.3, small[热点编成机器码], true)))
})
