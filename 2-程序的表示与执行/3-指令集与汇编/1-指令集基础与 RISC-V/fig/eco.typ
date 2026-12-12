// 指令集与处理器实现各有自己的知识产权模式，交叉起来是一张九格的表。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 3.5
  let ch = 1.15
  let x0 = 3.2
  let y0 = 4.6
  content((x0 + 1.5 * cw, y0 + ch + 0.5), anchor: "south", small[*处理器实现*])
  let cols = ([开源], [可以买到授权], [只有自家能用])
  for (j, c) in cols.enumerate() {
    content((x0 + j * cw + cw / 2, y0 + ch + 0.15), anchor: "south", align(center, small(c)))
  }
  let rows = (
    ([指令集\ 开放免费], ([RISC-V 的 Rocket、\ BOOM、CVA6 等核], [买 RISC-V 核的\ 设计公司], [厂商自研、\ 不公开的 RISC-V 核])),
    ([指令集\ 可以买到授权], ([（做不到）], [Arm 自己设计的\ Cortex 系列核], [取得架构授权后\ 自研的核])),
    ([指令集\ 只有自家能用], ([（做不到）], [（几乎没有）], [x86，只有 Intel、AMD\ 与威盛三家有授权])),
  )
  for (i, (label, cells)) in rows.enumerate() {
    let y = y0 - i * ch
    content((x0 - 0.2, y + ch / 2), anchor: "east", align(right, small(label)))
    for (j, c) in cells.enumerate() {
      let blank = i > 0 and j == 0 or i == 2 and j == 1
      rect((x0 + j * cw, y), (x0 + j * cw + cw, y + ch), stroke: 0.8pt + ink,
        fill: if blank { white } else { grey })
      content((x0 + j * cw + cw / 2, y + ch / 2), align(center, small(c)))
    }
  }
  content((0, 1.05), anchor: "west", small[
    左下角空着是因为指令集封闭时，别人连合法实现它的资格都没有，更谈不上开源。])

  rect((0, -1.0), (13.7, 0.65), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(92%))
  content((0.2, 0.4), anchor: "north-west", text(fill: accent, small[
    一套指令集真正难以替代的部分，是围着它长起来的生态。]))
  content((0.2, 0.0), anchor: "north-west", small[
    编译器与工具链、操作系统与驱动、函数库与运行时、调试器与模拟器，以及已经编译好、改不动源码的那些二进制。])
  content((0.2, -0.42), anchor: "north-west", small[
    换指令集的成本几乎全在这一行里，技术上的优劣反而是次要的。])
})
