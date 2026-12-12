// 一段真实编译产物里指令长度的分布，以及它与定长编码的对照。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let hist = ((1, 15), (2, 33), (3, 49), (4, 14), (5, 3), (6, 1))
  let bw = 0.85                                 // 一根柱子画这么宽
  let hu = 0.062                                // 一条指令画这么高
  let x0 = 1.1
  let y0 = 0.9

  content((0, 5.9), anchor: "west", small[prog.c 编成 x86-64 以后，115 条指令的长度分布])
  // 坐标轴
  line((x0 - 0.15, y0), (x0 + 6 * 1.15 + 0.2, y0), stroke: 0.7pt + ink)
  line((x0 - 0.15, y0), (x0 - 0.15, y0 + 55 * hu), stroke: 0.7pt + ink)
  for k in (0, 10, 20, 30, 40, 50) {
    content((x0 - 0.3, y0 + k * hu), anchor: "east", small(str(k)))
    line((x0 - 0.22, y0 + k * hu), (x0 - 0.15, y0 + k * hu), stroke: 0.7pt + ink)
  }
  content((x0 - 0.9, y0 + 55 * hu), anchor: "west", small[条数])
  for (len, n) in hist {
    let bx = x0 + (len - 1) * 1.15
    rect((bx, y0), (bx + bw, y0 + n * hu), radius: 0.05,
      stroke: 0.8pt + accent, fill: accent.lighten(88%))
    content((bx + bw / 2, y0 + n * hu + 0.12), anchor: "south", align(center, small(str(n))))
    content((bx + bw / 2, y0 - 0.12), anchor: "north", align(center, small(str(len))))
  }
  content((x0 + 3 * 1.15, y0 - 0.5), anchor: "north", small[指令长度（字节）])

  // 右边的对照
  let cmp(y, name, bar, note, new) = {
    content((7.9, y + 0.25), anchor: "east", small(name))
    rect((8.1, y), (8.1 + bar * 0.52, y + 0.5), radius: 0.06,
      stroke: 0.8pt + (if new { accent } else { ink }),
      fill: if new { accent.lighten(88%) } else { grey })
    content((8.1 + bar * 0.52 + 0.2, y + 0.25), anchor: "west", small(note))
  }
  content((7.3, 5.9), anchor: "west", small[平均一条指令取多少字节])
  cmp(5.0, [x86-64], 2.65, [2.65 字节，由上面这张分布算出], true)
  cmp(4.2, [RV64I], 4.00, [4 字节，每条都一样长], false)
  cmp(3.4, [RV64GC], 2.90, [2.8 到 3.0 字节，取决于能压缩的比例], false)
  content((7.3, 2.95), anchor: "north-west", box(width: 6.4cm, small[
    RV64GC 这一行是按规范给出的典型比例推的：一个程序里有 50% 到 60% 的指令换得成
    16 位的压缩形式，平均长度于是从 4 字节降到 4 减去 2 乘以那个比例。]))
  content((0, -0.15), anchor: "north-west", box(width: 13.6cm, small[
    变长编码在密度上确实占优，但优势只有半个字节上下，而且是与已经带上压缩扩展的定长编码比。
    x86-64 这一侧长度集中在 2 到 4 字节，最长的一条 6 字节，规范允许的 15 字节在编译器
    生成的代码里几乎见不到。另有 23 条多字节的 nop 共 154 字节是编译器填进来对齐函数入口的，
    上面的分布已经把它们除去。]))
})
