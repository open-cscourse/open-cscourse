// 二维数组在内存里是一条直线，下标算式把 (i, j) 折成这条直线上的一个偏移。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 0.9
  let cw = 0.38
  content((0, 4.55), anchor: "west", small[`w1` 的 32 个 `int` 在内存里连成一条直线，一行接一行])
  for i in range(4) {
    for j in range(8) {
      let k = i * 8 + j
      let x = x0 + k * cw
      let hit = (i == 2 and j == 3)
      rect((x, 3.7), (x + cw, 4.2),
        stroke: (if hit { 1pt + accent } else { 0.5pt + ink }),
        fill: if hit { accent.lighten(80%) } else { grey })
    }
    let xs = x0 + i * 8 * cw
    content((xs + 4 * cw, 3.6), anchor: "north", small[第 #i 行])
    line((xs, 4.2), (xs, 4.45), stroke: 0.5pt + ink)
  }
  line((x0 + 32 * cw, 4.2), (x0 + 32 * cw, 4.45), stroke: 0.5pt + ink)
  content((x0 - 0.1, 3.95), anchor: "east", mono("w1"))
  content((x0 + 19.5 * cw, 4.3), anchor: "south", small(text(fill: accent)[`w1[2][3]`]))

  // 地址算式
  content((0, 3.05), anchor: "west", small[取第 #sym.space $i$ 行第 #sym.space $j$ 列的地址])
  content((4.6, 3.05), anchor: "west",
    mono("&w1[i][j] = (char *)w1 + 4 * (8 * i + j)"))
  content((4.6, 2.6), anchor: "west",
    small[实测 `&w1[2][3] - &w1[0][0]` 等于 19，也就是 #sym.space $8 times 2 + 3$])

  // 内层循环的六条指令与各自跑了多少次
  content((0, 2.0), anchor: "west", small[编译器把这个算式拆成一个行指针加一个字节偏移，蓝色那两条是访存])
  let ins = (
    ("mov    (%r8,%rax,1),%edx", "取 w[i][j]", true),
    ("imul   (%r9,%rax,1),%edx", "乘 x[j]", true),
    ("add    %edx,%esi", "累加", false),
    ("add    $0x4,%rax", "j 前进一个 int", false),
    ("cmp    $0x20,%rax", "一行 32 字节到了吗", false),
    ("jne    循环开头", "没到就往回跳", false),
  )
  for (k, (code, note, ld)) in ins.enumerate() {
    let y = 1.45 - k * 0.42
    rect((0.2, y), (5.3, y + 0.38), radius: 0.05,
      stroke: 0.6pt + (if ld { accent } else { ink }),
      fill: if ld { accent.lighten(88%) } else { grey })
    content((0.35, y + 0.19), anchor: "west", mono(code))
    content((5.5, y + 0.19), anchor: "west", small(note))
    content((8.6, y + 0.19), anchor: "west", small[执行 32 次])
  }
})
