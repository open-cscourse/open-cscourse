// 一条 x86-64 指令分成的七段，以及第 0 步的解码器已经认得的那三段。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let seg = (
    (2.0, [传统前缀], [0 到 4 字节], true),
    (1.3, [REX], [0 或 1], false),
    (1.9, [操作码], [1 到 3], true),
    (1.5, [ModRM], [0 或 1], false),
    (1.1, [SIB], [0 或 1], false),
    (1.6, [位移], [0、1、2、4], false),
    (1.9, [立即数], [0、1、2、4、8], true),
  )
  content((0, 4.75), anchor: "west", small[一条指令最多 15 字节，分成下面七段，每一段都可以没有])
  let x = 0.0
  for (w, name, bytes, new) in seg {
    rect((x, 3.85), (x + w, 4.45), radius: 0.08,
      stroke: 0.9pt + (if new { accent } else { ink }),
      fill: if new { accent.lighten(88%) } else { grey })
    content((x + w / 2, 4.15), align(center, small(name)))
    content((x + w / 2, 3.75), anchor: "north", align(center, small(bytes)))
    x += w
  }
  content((x + 0.25, 4.15), anchor: "west", small[蓝色是第 0 步已经认得的])

  // 两个解出来的例子
  let ex(y, bytes, widths, labels, text) = {
    let bx = 0.0
    for (i, w) in widths.enumerate() {
      let new = labels.at(i) != ""
      rect((bx, y), (bx + w * 0.62, y + 0.55), radius: 0.08,
        stroke: 0.8pt + (if new { accent } else { ink }),
        fill: if new { accent.lighten(88%) } else { grey })
      bx += w * 0.62
    }
    bx = 0.0
    for (i, w) in widths.enumerate() {
      content((bx + w * 0.31, y + 0.275), align(center, mono(bytes.at(i))))
      if labels.at(i) != "" {
        content((bx + w * 0.31, y - 0.08), anchor: "north", align(center, small(labels.at(i))))
      }
      bx += w * 0.62
    }
    content((bx + 0.35, y + 0.275), anchor: "west", small(text))
  }
  content((0, 3.0), anchor: "west", small[第 0 步能解出来的两条指令])
  ex(2.15, ("c3",), (1,), ([操作码],), [`ret`，整条指令只有一个操作码字节])
  ex(1.15, ("b8", "2a 00 00 00"), (1, 4), ([操作码], [立即数]),
    [`mov $0x2a,%eax`，操作码的低三位就是目的寄存器编号])
  content((0, 0.6), anchor: "north-west", box(width: 13.4cm, small[
    七段的次序是固定的，长度却都是可变的，而且后面几段有多长要由前面几段决定。
    所以长度不能从指令的任何一个固定位置读出来，只能从第一个字节开始一段一段地认下去。
    Intel 的规范把这个格式画成同一张图，并规定一条指令连前缀在内不得超过 15 字节。]))
})
