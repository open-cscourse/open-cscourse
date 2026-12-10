// regfile.v 的结构。灰底的是数组 regs 里的 31 个寄存器。
// 蓝色的写口写在 always @(posedge clk) 块里，只在时钟上升沿起作用；黑色的两个读口用 assign 写成。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#show: setup

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  let ys = (0, -1.4, -2.8, -5.6, -7.0)
  let names = ("x0", "regs[1]", "regs[2]", "regs[30]", "regs[31]")
  // 写口
  blk((-0.3, -7.6), (3.8, -0.8), [写口\ #mono(size: 6pt)[always @(posedge clk)]\ #text(size: 6.5pt)[we 为 1 且 rd 不为 0 时\ 把 wdata 写入 regs\[rd\]]], col: a)
  for (nm, y) in (("clk", -1.6), ("we", -3.2), ("rd", -4.8), ("wdata", -6.4)) {
    wire(a, (-1.5, y), (-0.3, y)); lab((-1.6, y), raw(nm), anchor: "east", size: 7pt)
  }
  for (i, y) in ys.enumerate() {
    if i == 0 {
      blk((5.2, y - 0.5), (7.6, y + 0.5), text(size: 6.5pt)[x0 没有存储单元], dash: true)
    } else {
      blk((5.2, y - 0.5), (7.6, y + 0.5), mono(names.at(i)), fill: grey)
      wire(a, (3.8, y), (5.2, y))
    }
    wire(ink, (7.6, y), (9.4, y))
  }
  lab((6.4, -4.2), [$dots.v$], anchor: "center")
  lab((8.4, 0), [常数 0], anchor: "south", size: 6.5pt)
  // 两个读口
  blk((9.4, -7.6), (11.8, 0.6), [两个读口\ #mono(size: 6.5pt)[assign]\ #text(size: 6.5pt)[按 rs1、rs2\ 选出一个寄存器]])
  wire(ink, (10.6, 1.8), (10.6, 0.6)); lab((10.6, 1.9), [#raw("rs1")、#raw("rs2")], anchor: "south", size: 7pt)
  wire(ink, (11.8, -2.0), (13.0, -2.0)); lab((13.1, -2.0), raw("rdata1"), size: 7pt)
  wire(ink, (11.8, -5.2), (13.0, -5.2)); lab((13.1, -5.2), raw("rdata2"), size: 7pt)
})
