// AVX 的 VEX 前缀把必需前缀、转义字节与 REX 压进两三个字节，并多出一个源操作数。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let row(y, items, note) = {
    let x = 0.0
    for (w, b, name, new) in items {
      rect((x, y), (x + w, y + 0.55), radius: 0.07,
        stroke: 0.9pt + (if new { accent } else { ink }),
        fill: if new { accent.lighten(88%) } else { grey })
      content((x + w / 2, y + 0.275), align(center, mono(b)))
      content((x + w / 2, y - 0.08), anchor: "north", align(center, small(name)))
      x += w
    }
    content((x + 0.35, y + 0.275), anchor: "west", small(note))
  }
  content((0, 5.9), anchor: "west", small[同一类标量双精度加法，两种编码])
  row(5.1, ((1.0, "f2", [必需前缀], false), (1.0, "0f", [转义], false),
            (1.0, "58", [操作码], false), (1.0, "c1", [ModRM], false)),
    [`addsd %xmm1,%xmm0`，4 字节，结果写回 xmm0，xmm0 原来的值没有了])
  row(3.95, ((1.0, "c5", [VEX], true), (1.0, "fb", [四个字段], true),
             (1.0, "58", [操作码], false), (1.0, "d9", [ModRM], false)),
    [`vaddsd %xmm1,%xmm0,%xmm3`，同样 4 字节，却是三个操作数])

  // VEX 第二个字节的位域
  content((0, 3.5), anchor: "west", small[两字节形式的 VEX，第二个字节这样切])
  fields(draw, 0.0, 2.3, 4.4, 0.55,
    ((1, [R], true), (4, [vvvv], true), (1, [L], true), (2, [pp], true)))
  let note(y, k, t) = {
    content((5.1, y), anchor: "west", mono(k))
    content((6.1, y), anchor: "west", small(t))
  }
  note(2.98, "R", [顶替 REX 的 R 位，按反码存放])
  note(2.63, "vvvv", [多出来的那个源操作数，也按反码存放])
  note(2.28, "L", [取 0 是 128 位，取 1 是 256 位])
  note(1.93, "pp", [顶替 66、f2、f3 这三个被借作必需前缀的字节])
  content((0, 1.65), anchor: "north-west", box(width: 13.4cm, small[
    三字节形式以 c4 开头，多出 X、B、W 三位和一个说明用哪一级转义的字段，
    把 0f、0f 38、0f 3a 这三种开头也一并顶替掉。
    c4 与 c5 这两个编码在 32 位模式下本来是 les 与 lds，64 位模式把它们腾了出来；
    本小节第 4 步的解码器不认 VEX，扫到 c5 就停在那里报不认识，正说明这是另一套格式。
    多出来的那个源操作数省掉的是保命用的复制：实测 fp.c 里的 `mix` 函数，
    用 SSE 编是 25 字节，其中一条 `movapd` 专门为保住一个马上要被覆盖的值；
    用 AVX 编是 21 字节，那条复制不见了。]))
})
