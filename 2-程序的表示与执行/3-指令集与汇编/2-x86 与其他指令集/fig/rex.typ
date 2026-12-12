// REX 前缀的四个位，以及它占去的那一行编码原来是什么。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 6.4), anchor: "west", small[REX 前缀的一个字节，高四位固定是 0100])
  fields(draw, 0.0, 5.2, 4.4, 0.55,
    ((1, [0]), (1, [1]), (1, [0]), (1, [0]), (1, [W], true), (1, [R], true),
     (1, [X], true), (1, [B], true)))
  let note(y, k, t) = {
    content((5.1, y), anchor: "west", mono(k))
    content((5.9, y), anchor: "west", small(t))
  }
  note(5.9, "W", [取 1 时这条指令的操作数是 64 位，不取 1 就还是默认的 32 位])
  note(5.55, "R", [给 ModRM 的 reg 字段补上第四位])
  note(5.2, "X", [给 SIB 的 index 字段补上第四位])
  note(4.85, "B", [给 ModRM 的 r/m、SIB 的 base 或者操作码里的寄存器号补上第四位])
  content((0, 4.4), anchor: "north-west", box(width: 13.2cm, small[
    三个寄存器字段原本各只有 3 位，编得出 8 个寄存器；各补一位就编得出 16 个。
    一条指令最多带一个 REX 前缀，而且它必须紧挨在操作码前面，连 66 这类必需前缀也要排在它前面。]))

  // 40 到 4f 这一行的用途变更
  content((0, 3.3), anchor: "west", small[这一个字节是从哪里腾出来的])
  rect((0, 2.45), (4.2, 3.0), radius: 0.08, stroke: 0.9pt + ink, fill: grey)
  content((2.1, 2.725), align(center, small[40 到 4f 这 16 个编码]))
  line((4.3, 2.725), (5.0, 2.725), (5.0, 3.0), (5.7, 3.0),
    mark: arrow(ink), stroke: 0.9pt + ink)
  line((4.3, 2.725), (5.0, 2.725), (5.0, 2.4), (5.7, 2.4),
    mark: arrow(accent), stroke: 0.9pt + accent)
  rect((5.8, 2.75), (10.2, 3.25), radius: 0.08, stroke: 0.9pt + ink, fill: grey)
  content((8.0, 3.0), align(center, small[32 位模式下是 inc 与 dec]))
  rect((5.8, 2.15), (10.2, 2.65), radius: 0.08, stroke: 0.9pt + accent,
    fill: accent.lighten(88%))
  content((8.0, 2.4), align(center, small[64 位模式下是 REX 前缀]))
  content((10.5, 2.4), anchor: "west", small[inc 与 dec 改用 ff 那一组的形式])

  // 同一条 mov 带不带 REX
  let one(y, bytes, widths, label) = {
    let bx = 0.0
    for (i, w) in widths.enumerate() {
      let new = i == 0 and widths.len() == 3
      rect((bx, y), (bx + w, y + 0.5), radius: 0.08,
        stroke: 0.8pt + (if new { accent } else { ink }),
        fill: if new { accent.lighten(88%) } else { grey })
      content((bx + w / 2, y + 0.25), align(center, mono(bytes.at(i))))
      bx += w
    }
    content((bx + 0.3, y + 0.25), anchor: "west", small(label))
  }
  content((0, 1.65), anchor: "west", small[同一条把栈指针搬进帧指针的 mov])
  one(0.85, ("48", "89", "e5"), (0.8, 0.8, 0.8), [`mov %rsp,%rbp`，搬 64 位，3 字节])
  one(0.15, ("89", "e5"), (0.8, 0.8), [`mov %esp,%ebp`，搬 32 位，2 字节])
  content((6.4, 0.75), anchor: "west", box(width: 7.0cm, small[
    多出来的那一个字节买到的是 64 位的操作数宽度。实测 prog.c 编出来的 115 条指令里，
    有 58 条带着这个字节。]))
})
