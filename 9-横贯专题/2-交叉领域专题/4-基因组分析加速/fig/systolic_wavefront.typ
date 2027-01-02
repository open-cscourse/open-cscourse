// 反斜线波前线性脉动阵列与专用比对硬件设计谱系
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 7.3), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 6.85), anchor: "center", [反斜线波前线性脉动阵列与专用硬件比对器演进])

  // 左侧：反对角线零依赖示意
  rect((0.4, 3.3), (5.5, 6.3), radius: 0.12, fill: white, stroke: 0.8pt + blue)
  content((2.95, 5.92), anchor: "center", small(text(fill: blue)[反对角线 $i + j = k$ 零依赖]))
  // 3x3 网格示意
  for r in range(3) {
    for c in range(3) {
      let x0 = 1.05 + c * 1.25
      let y0 = 5.05 - r * 0.72
      let diag = r + c
      let bgc = if diag == 2 { orange_bg } else { blue_bg }
      let stc = if diag == 2 { orange } else { border }
      rect((x0, y0), (x0 + 1.05, y0 + 0.56), radius: 0.06, fill: bgc, stroke: 0.7pt + stc)
      content((x0 + 0.525, y0 + 0.28), anchor: "center", tiny[t=#(diag + 1)])
    }
  }

  // 右侧：一维线性脉动阵列 PE 链
  line((5.5, 4.8), (6.2, 4.8), stroke: 0.85pt + blue, mark: arrow(blue))
  rect((6.2, 3.3), (17.2, 6.3), radius: 0.12, fill: white, stroke: 0.8pt + green)
  content((11.7, 5.92), anchor: "center", small(text(fill: green)[一维线性脉动阵列（$m + n - 1$ 拍流式完成，无共享访存）]))

  boxnode(draw, (6.5, 4.15), (9.0, 5.45), small(text(fill: blue)[PE[0]\ 锁存 $R[0]$]), bg: blue_bg, c: blue)
  line((9.0, 4.8), (9.7, 4.8), stroke: 0.85pt + green, mark: arrow(green))
  boxnode(draw, (9.7, 4.15), (12.2, 5.45), small(text(fill: blue)[PE[1]\ 锁存 $R[1]$]), bg: blue_bg, c: blue)
  line((12.2, 4.8), (12.9, 4.8), stroke: 0.85pt + green, mark: arrow(green))
  boxnode(draw, (12.9, 4.15), (15.4, 5.45), small(text(fill: blue)[PE[m-1]\ 锁存 $R[m-1]$]), bg: blue_bg, c: blue)
  line((15.4, 4.8), (16.9, 4.8), stroke: 0.85pt + green, mark: arrow(green))
  content((11.7, 3.65), anchor: "center", tiny(text(fill: slate)[参考序列 $T$ 逐拍点对点右传（150×160 仅 309 拍，提速 77.7×）]))

  // 底部三类代表专用硬件设计点
  boxnode(draw, (0.4, 0.45), (5.7, 2.75),
    small(text(fill: blue)[Darwin（ASPLOS 2018）\ GACT 分块重叠常量片上存储\ 攻克长读长回溯内存墙]),
    bg: blue_bg, c: blue)
  boxnode(draw, (6.15, 0.45), (11.45, 2.75),
    small(text(fill: orange)[GenAx（ISCA 2018）\ 字符无关仿射空位硬件自动机\ 面积随错误阈值平方扩展]),
    bg: orange_bg, c: orange)
  boxnode(draw, (11.9, 0.45), (17.2, 2.75),
    small(text(fill: green)[GenASM（MICRO 2020）\ Bitap 纯布尔移位自动机\ 省去算术进位链与大回溯 SRAM]),
    bg: green_bg, c: green)
})
