// 几个常用的位操作技巧，每一个都是补码某一条性质的直接推论。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 0.3
  // 画一串位，mark 里列出要用蓝色标出的位号（从左往右数）
  let bits(x, y, s, mark) = {
    for (k, b) in s.clusters().enumerate() {
      let hit = mark.contains(k)
      rect((x + k * bw, y), (x + (k + 1) * bw, y + 0.36),
        stroke: 0.5pt + (if hit { accent } else { ink }),
        fill: if hit { accent.lighten(80%) } else { grey })
      content((x + (k + 0.5) * bw, y + 0.18), small(b))
    }
  }

  // 每个格子里一条技巧：标题、输入、输出、一句话
  let panels = (
    ("x & -x", "11101000", (4,), "00001000", (4,), "取出最低位的那个 1"),
    ("x & (x - 1)", "11101000", (4,), "11100000", (), "把最低位的 1 清掉"),
    ("x != 0 && (x & (x - 1)) == 0", "00010000", (3,), "00000000", (), "清掉以后什么也不剩，说明 x 是 2 的幂"),
    ("(x >> 3) & 0xf", "11101000", (1, 2, 3, 4), "00001101", (4, 5, 6, 7), "取出一段位域并对齐到最低位"),
    ("x | (1 << 4)", "11101000", (), "11111000", (3,), "把第 4 位置成 1"),
    ("x & ~(1 << 5)", "11101000", (), "11001000", (2,), "把第 5 位清成 0"),
  )
  for (k, (expr, a, ma, b, mb, note)) in panels.enumerate() {
    let col = calc.rem(k, 2)
    let rowi = calc.quo(k, 2)
    let x = col * 6.6
    let y = 4.0 - rowi * 1.7
    content((x, y + 0.95), anchor: "west", mono(expr))
    content((x, y + 0.18), anchor: "west", small[输入])
    bits(x + 0.75, y, a, ma)
    line((x + 0.75 + 8 * bw + 0.15, y + 0.18), (x + 0.75 + 8 * bw + 0.55, y + 0.18),
      mark: arrow(accent), stroke: 0.7pt + accent)
    bits(x + 0.75 + 8 * bw + 0.7, y, b, mb)
    content((x, y - 0.12), anchor: "north-west", small(note))
  }
})
