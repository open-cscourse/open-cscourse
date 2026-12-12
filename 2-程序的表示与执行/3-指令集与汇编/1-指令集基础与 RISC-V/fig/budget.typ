// 三十二位的预算：寄存器字段每宽一位，立即数就窄两位，同一段程序于是要多花指令。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 9.6
  let bar(y, regbits, label, new) = {
    let imm = 32 - 7 - 3 - 2 * regbits
    fields(draw, 2.6, y, w, 0.6,
      ((imm, [立即数 #imm 位], new), (regbits, [rs1]), (3, [funct3]), (regbits, [rd]), (7, [操作码])),
      bits: false)
    content((2.45, y + 0.3), anchor: "east", align(right, small(label)))
  }
  content((2.6, 5.65), anchor: "west", small[I 型指令的 32 位怎么分])
  bar(4.6, 3, [8 个寄存器\ 编号占 3 位], true)
  bar(3.6, 5, [32 个寄存器\ 编号占 5 位，这是 RV32I], false)
  bar(2.6, 6, [64 个寄存器\ 编号占 6 位], true)

  // 实测
  rect((0, 0.2), (12.2, 2.35), radius: 0.1, stroke: 0.8pt + ink, fill: grey)
  content((0.2, 2.1), anchor: "north-west", small[
    同一段数组求和的程序，在三种预算下要花多少条指令、多少字节（装不下的常数要多用一条指令凑）。])
  let col = (0.5, 3.6, 6.2, 8.8)
  let rows = (([], [8 个寄存器], [32 个寄存器], [64 个寄存器]),
              ([立即数位宽], [16 位], [12 位], [10 位]),
              ([指令条数], [10 条], [11 条], [12 条]),
              ([程序字节数], [40 字节], [44 字节], [48 字节]))
  for (i, r) in rows.enumerate() {
    for (j, v) in r.enumerate() {
      let c = if j == 2 { accent } else { ink }
      content((col.at(j), 1.55 - i * 0.34), anchor: "west", text(fill: c, small(v)))
    }
  }
})
