// 一层栈帧里都有什么，以及实测出来的两个栈帧有多大。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 5.1), anchor: "west", small[栈从高地址往低地址长，一次调用占下面这一段])
  let part = (
    ([第 7 个及以后的参数], [由调用者放好]),
    ([`call` 压入的返回地址], [由硬件放好]),
    ([保存的旧帧指针], [可以省掉]),
    ([保存的被调用者保存寄存器], [本函数要用几个就存几个]),
    ([局部变量与局部数组], [取了地址的变量只能放这里]),
    ([对齐用的填充], [凑成 16 的倍数]),
  )
  for (k, (name, note)) in part.enumerate() {
    let y = 4.1 - k * 0.56
    unit(draw, (1.6, y), (6.2, y + 0.52), small(name), new: k == 4)
    content((6.4, y + 0.26), anchor: "west", small(note))
  }
  line((1.3, 0.76), (1.3, 4.62), mark: arrow(ink), stroke: 0.8pt + ink)
  content((1.15, 2.7), anchor: "east", small[地址变高])
  line((1.6, 0.6), (1.35, 0.6), mark: arrow(accent), stroke: 1pt + accent)
  content((1.3, 0.6), anchor: "east", mono("%rsp"))
  rect((1.6, -0.3), (6.2, 0.3), radius: 0.05, stroke: (dash: "dashed", paint: accent,
    thickness: 0.8pt), fill: white)
  content((3.9, 0.0), align(center, small[栈指针下面的 128 字节红区]))
  content((6.4, 0.0), anchor: "west", small[叶子函数可以直接拿来用，不必挪栈指针])

  // 实测的两个栈帧
  content((0, -1.1), anchor: "west", small[实测的两个栈帧])
  let ex(y, name, parts, total) = {
    content((2.9, y + 0.26), anchor: "east", small(name))
    let x = 3.1
    for (w, label, new) in parts {
      rect((x, y), (x + w, y + 0.52), radius: 0.05,
        stroke: 0.7pt + (if new { accent } else { ink }),
        fill: if new { accent.lighten(88%) } else { grey })
      content((x + w / 2, y + 0.26), align(center, small(label)))
      x += w
    }
    content((x + 0.2, y + 0.26), anchor: "west", small(total))
  }
  ex(-1.9, [递归的一层], ((1.6, [返回地址 8], false), (1.6, [填充 8], false)), [一层 16 字节])
  ex(-2.6, [`forward`], ((1.6, [返回地址 8], false), (2.2, [两个保存寄存器 16], false),
    (1.6, [`h[4]` 占 16], true), (1.2, [填充 8], false)), [一共 48 字节])
})
