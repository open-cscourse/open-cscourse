// 第 2 步：脉动阵列的逐拍传播。格子里写的是这一拍该单元正在乘的那个输入向量的编号，
// 同一条反对角线上的单元在算同一个输入向量。下方是一条矩阵指令的周期构成，由 ../code/d2.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let s = 0.92
  let ox = 1.5
  let oy = 1.2
  // 4×4 的阵列，代表 16×16
  for r in range(4) {
    for c in range(4) {
      let x = ox + c * s
      let y = oy + (3 - r) * s
      rect((x, y), (x + s - 0.1, y + s - 0.1), fill: accent.lighten(86%),
        stroke: 0.7pt + accent.darken(10%))
      content((x + (s - 0.1) / 2, y + (s - 0.1) / 2 + 0.17), text(size: 5.5pt)[权重 w])
      content((x + (s - 0.1) / 2, y + (s - 0.1) / 2 - 0.17),
        text(size: 6pt, fill: accent.darken(20%))[#if r + c == 0 [$x_k$] else [$x_(k - #(r + c))$]])
    }
  }
  // 左侧：输入按行错开一拍进入
  for r in range(4) {
    let y = oy + (3 - r) * s + (s - 0.1) / 2
    line((ox - 1.0 - r * 0.28, y), (ox, y), stroke: 0.9pt + accent, mark: arrow(accent))
  }
  content((ox - 1.15, oy + 3.4), anchor: "east", small(text(fill: accent)[
    第 k 个输入向量\ 第 k 拍进入第 0 行\ 下面每行晚一拍]))
  // 上方：部分和从零开始往下走
  for c in range(4) {
    let x = ox + c * s + (s - 0.1) / 2
    line((x, oy + 4 * s + 0.3), (x, oy + 4 * s - 0.1), stroke: 0.9pt + ink, mark: arrow(ink))
  }
  content((ox + 2 * s, oy + 4 * s + 0.4), anchor: "south", small[部分和从零开始])
  // 下方：结果流出
  for c in range(4) {
    let x = ox + c * s + (s - 0.1) / 2
    line((x, oy), (x, oy - 0.5), stroke: 0.9pt + ink, mark: arrow(ink))
  }
  content((ox + 2 * s, oy - 0.62), anchor: "north",
    small[第 k 个向量在第 c 列的结果是这一列 n 个乘积的和，第 k+n−1+c 拍才流出])
  content((ox + 4 * s + 0.2, oy + 2 * s), anchor: "west", small[
    每拍输入向右走一格，\ 部分和向下走一格，\ 两者在每个单元相遇。])
  // 下方的周期构成，以 16×16 阵列、7×7 的输出位置块为例
  let bx = 0.4
  let by = -1.3
  let u = 0.085
  let seg(x0, len, label, col) = {
    rect((bx + x0 * u, by), (bx + (x0 + len) * u, by + 0.5), fill: col, stroke: 0.5pt + ink)
    content((bx + (x0 + len / 2) * u, by + 0.25), text(size: 5.5pt, [#len]))
    content((bx + (x0 + len / 2) * u, by - 0.12), anchor: "north", text(size: 6pt, label))
  }
  seg(0, 16, [装载权重], luma(225))
  seg(16, 15, [填充], warn.lighten(70%))
  seg(31, 49, [有结果流出], accent.lighten(55%))
  seg(80, 15, [排空], warn.lighten(70%))
  content((bx, by + 0.75), anchor: "west", small[
    16×16 的阵列算一块 7×7 的输出位置：95 拍里只有 49 拍在出结果，利用率 49.5%。])
})
