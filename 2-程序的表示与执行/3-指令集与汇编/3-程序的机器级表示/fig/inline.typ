// 内联汇编的四段，以及破坏列表写不写决定编译器替不替你存寄存器。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 3.9), anchor: "west", small[内联汇编由冒号分成四段，后三段是写给编译器看的])
  let seg = (
    (3.6, [指令模板], [`%0`、`%1` 按次序指代操作数]),
    (2.6, [输出操作数], [`"+r"(a)` 说它既读又写]),
    (2.6, [输入操作数], [`"r"(b)` 说随便挑个寄存器]),
    (3.0, [破坏列表], [还动了哪些寄存器和标志位]),
  )
  let x = 0.0
  for (k, (w, name, note)) in seg.enumerate() {
    rect((x, 2.9), (x + w, 3.45), radius: 0.06,
      stroke: 0.8pt + (if k == 3 { accent } else { ink }),
      fill: if k == 3 { accent.lighten(88%) } else { grey })
    content((x + w / 2, 3.175), align(center, small(name)))
    content((x + w / 2, 2.78), anchor: "north", align(center, small(note)))
    if k < 3 { content((x + w + 0.175, 3.175), align(center, small[:])) }
    x += w + 0.35
  }

  content((0, 1.9), anchor: "west",
    small[同一段内联汇编都把 `%rbx` 当草稿纸用，区别只在破坏列表里写没写它])
  let case(y, title, lines, good) = {
    content((2.9, y + 0.5), anchor: "east", small(title))
    rect((3.1, y), (7.2, y + 1.0), radius: 0.06,
      stroke: 0.8pt + (if good { accent } else { warn }),
      fill: if good { accent.lighten(88%) } else { rgb("#fde8e8") })
    for (k, l) in lines.enumerate() {
      content((3.3, y + 0.75 - k * 0.3), anchor: "west", mono(l))
    }
  }
  case(0.3, [写了 `"rbx"`], ("push   %rbx", "mov    $0x0,%ebx", "pop    %rbx"), true)
  case(-1.0, [没写], ("mov    $0x0,%ebx",), false)
  content((7.4, 0.8), anchor: "west", small[编译器替调用者把 `%rbx` 存好再恢复])
  content((7.4, -0.5), anchor: "west", small[编译器以为什么也没发生，调用者的值就没了])
})
