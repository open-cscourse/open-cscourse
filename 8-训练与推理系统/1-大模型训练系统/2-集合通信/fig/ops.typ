// 第 3 步：六种集合操作的输入与输出。行是四个进程，一行里的四格是它那块缓冲区的四段。
// 颜色表示这一段的数据来自哪个进程，Σ 表示已经把四个进程的对应段加起来。
// 每一种的语义都由 ../code/r3.c 调库实测核对过。
#import "common.typ": *
#show: base
#let letters = ("a", "b", "c", "d")
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.27
  let shade(i) = accent.lighten(88% - i * 16%)
  // f(r, c) 返回 none（空白）、数字 i（来自 i 号进程）或 -1（已归约）
  let block(x0, y0, f) = {
    for r in range(4) {
      for c in range(4) {
        let v = f(r, c)
        if v == none {
          rect((x0 + c * cw, y0 - r * cw - cw), (x0 + c * cw + cw, y0 - r * cw),
            stroke: (paint: luma(170), thickness: 0.3pt, dash: "dotted"), fill: white)
        } else {
          rect((x0 + c * cw, y0 - r * cw - cw), (x0 + c * cw + cw, y0 - r * cw),
            stroke: 0.35pt + ink, fill: if v == -1 { warn.lighten(72%) } else { shade(v) })
          content((x0 + c * cw + cw / 2, y0 - r * cw - cw / 2),
            text(size: 5pt, if v == -1 { [Σ] } else { [#letters.at(v)] }))
        }
      }
    }
  }
  let panel(x0, y0, name, before, after) = {
    content((x0 + 1.4, y0 + 0.5), anchor: "north", small(name))
    block(x0, y0, before)
    line((x0 + 1.18, y0 - 0.54), (x0 + 1.58, y0 - 0.54), mark: arrow(accent), stroke: 0.7pt + accent)
    block(x0 + 1.72, y0, after)
  }
  let full(r, c) = r
  let bycol(r, c) = c
  let empty(r, c) = none
  panel(0.0, 0.0, [广播 Broadcast], (r, c) => if r == 0 { 0 } else { none },
    (r, c) => 0)
  panel(3.4, 0.0, [归约 Reduce], full, (r, c) => if r == 0 { -1 } else { none })
  panel(6.8, 0.0, [全归约 AllReduce], full, (r, c) => -1)
  panel(0.0, -2.0, [全收集 AllGather], (r, c) => if r == c { r } else { none }, bycol)
  panel(3.4, -2.0, [归约散播 ReduceScatter], full, (r, c) => if r == c { -1 } else { none })
  panel(6.8, -2.0, [全对全 AllToAll], full, bycol)
  content((0.0, -3.3), anchor: "north-west", note(10.2cm)[空白格表示那一段此刻没有有效数据。全归约的输出等于归约散播再接全收集，图上也看得出来：把归约散播的输出当作全收集的输入，得到的正是全归约的输出。同理，全收集等于收集到一个进程再广播回去。])
})
