// 标量循环一轮发出的七条指令。蓝色的两条是点积本身要求的运算，其余五条都是为它服务的。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ("flw   ft0, 0(a1)", false), ("flw   ft1, 0(a2)", false),
    ("fmul.s ft2, ft0, ft1", true), ("fadd.s fa0, fa0, ft2", true),
    ("addi  a1, a1, 4", false), ("addi  a2, a2, 4", false),
    ("bne   a1, a3, loop", false),
  )
  for (i, (t, n)) in rows.enumerate() {
    let y = -i * 0.62
    rect((0, y), (4.3, y + 0.52), radius: 0.08,
      stroke: 0.9pt + if n { accent } else { ink },
      fill: if n { accent.lighten(88%) } else { grey })
    content((0.18, y + 0.26), anchor: "west", mono(t))
  }
  // 右侧的分组括号
  let brace(y0, y1, c, body) = {
    line((4.55, y0), (4.8, y0), (4.8, y1), (4.55, y1), stroke: 0.7pt + c)
    content((4.95, (y0 + y1) / 2), anchor: "west", text(size: 6.5pt, fill: c, body))
  }
  brace(0.52, -0.1, ink, [把 x[i] 和 y[i] 取进浮点寄存器])
  brace(-0.72, -1.34, accent, [一次乘加，这是唯一有用的运算])
  brace(-1.96, -3.2, ink, [让两个指针前进，再跳回循环开头])
  content((0, 0.95), anchor: "west", small[处理一个元素发出的七条指令])
})
