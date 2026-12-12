// 十六进制只是把位按四位一组改写，UTF-8 则是一份关于字符怎样占字节的约定。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 0.34
  // 画一串位，pre 为真的那几位是约定本身占掉的前缀位
  let bitrow(x, y, bits, npre) = {
    for (k, b) in bits.enumerate() {
      let pre = k < npre
      rect((x + k * bw, y), (x + (k + 1) * bw, y + 0.42),
        stroke: 0.5pt + (if pre { ink } else { accent }),
        fill: if pre { grey } else { accent.lighten(85%) })
      content((x + (k + 0.5) * bw, y + 0.21), small(b))
    }
  }

  // 上半：一个字节的十六进制写法
  content((0, 5.3), anchor: "west", small[十六进制把八个位按四位一组改写，没有做任何算术])
  bitrow(0.3, 4.6, ("1", "1", "1", "0", "0", "1", "0", "0"), 8)
  line((0.3 + 4 * bw, 4.55), (0.3 + 4 * bw, 4.4), stroke: 0.5pt + ink)
  content((0.3 + 2 * bw, 4.35), anchor: "north", small[1110 写作 e])
  content((0.3 + 6 * bw, 4.35), anchor: "north", small[0100 写作 4])
  content((0.3 + 8 * bw + 0.3, 4.81), anchor: "west",
    small[于是这个字节写作 #mono("0xe4")，十进制是 228])

  // 下半：三个字节按 UTF-8 解出一个码位
  content((0, 3.5), anchor: "west",
    small[UTF-8 规定首字节前导 1 的个数就是字符的字节数，后续字节一律以 10 开头])
  let bytes = (
    ("1110", "0100", 4, "e4"),
    ("10", "111000", 2, "b8"),
    ("10", "101101", 2, "ad"),
  )
  let payload = ()
  let x = 0.3
  for (pre, rest, n, hex) in bytes {
    let bits = (pre + rest).clusters()
    bitrow(x, 2.75, bits, n)
    content((x + 4 * bw, 3.25), anchor: "south", mono(hex))
    content((x + n * bw / 2, 2.7), anchor: "north", small[前缀])
    payload = payload + rest.clusters()
    x = x + 8 * bw + 0.45
  }

  // 把三段有效位接起来就是码位，上面标出每一段来自哪个字节
  let y2 = 1.4
  let x2 = 1.5
  for (k, b) in payload.enumerate() {
    rect((x2 + k * bw, y2), (x2 + (k + 1) * bw, y2 + 0.42),
      stroke: 0.5pt + accent, fill: accent.lighten(85%))
    content((x2 + (k + 0.5) * bw, y2 + 0.21), small(b))
  }
  content((x2 - 0.15, y2 + 0.21), anchor: "east", small[接起来])
  content((x2 + 16 * bw + 0.25, y2 + 0.21), anchor: "west",
    small[等于 #mono("0x4E2D")，这个码位上的字符是“中”])
  let seg = ((0, 4, "e4"), (4, 6, "b8"), (10, 6, "ad"))
  for (a, n, hex) in seg {
    line((x2 + a * bw, y2 + 0.5), (x2 + (a + n) * bw, y2 + 0.5), stroke: 0.6pt + accent)
    line((x2 + a * bw, y2 + 0.5), (x2 + a * bw, y2 + 0.42), stroke: 0.6pt + accent)
    line((x2 + (a + n) * bw, y2 + 0.5), (x2 + (a + n) * bw, y2 + 0.42), stroke: 0.6pt + accent)
    content((x2 + (a + n / 2) * bw, y2 + 0.55), anchor: "south",
      small(text(fill: accent)[来自 #hex]))
  }
})
