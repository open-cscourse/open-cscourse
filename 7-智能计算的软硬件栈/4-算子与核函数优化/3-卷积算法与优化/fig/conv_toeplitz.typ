// 7.4.3 多通道二维卷积张量维度关系与等价托普利茨稀疏矩阵表示。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左面板
  rect((0, 0), (6.85, 5.55), radius: 0.12, fill: grey.lighten(45%), stroke: 0.75pt + ink)
  content((3.42, 5.22), anchor: "center", [*多通道二维互相关与滑动感受野*])

  // 输入特征图（带虚线零填充外框）
  rect((0.25, 2.08), (2.05, 3.88), stroke: (paint: ink.lighten(35%), thickness: 0.7pt, dash: "dashed"), fill: white)
  rect((0.47, 2.30), (1.83, 3.66), stroke: 0.8pt + ink, fill: accent.lighten(92%))
  // 两个重叠滑动窗口示意
  rect((0.47, 2.88), (1.25, 3.66), stroke: 1.0pt + accent, fill: accent.lighten(72%))
  rect((0.79, 2.88), (1.57, 3.66), stroke: (paint: warn, thickness: 0.9pt, dash: "densely-dashed"), fill: none)
  content((1.15, 4.42), anchor: "center", align(center, tiny[*输入特征图 $X$* \ $(N, C_"in", H, W)$]))
  content((1.15, 1.76), anchor: "center", tiny[虚线外框为零填充 $p$])

  content((2.24, 2.98), anchor: "center", [*$*$*])

  // 卷积核组
  unit(draw, (2.48, 2.20), (4.48, 3.76),
    tiny[*卷积核权重 $W$* \ $C_"out" times C_"in"$ \ $times K_H times K_W$ \ 跨空间位置共享],
    new: true, w: 0.85pt)

  line((4.52, 2.98), (4.88, 2.98), stroke: 0.85pt + ink, mark: arrow(ink))

  // 输出特征图
  unit(draw, (4.92, 2.25), (6.60, 3.72),
    tiny[*输出特征图 $Y$* \ $N times C_"out"$ \ $times H_"out" times W_"out"$],
    bg: okc.lighten(90%), c: okc, w: 0.85pt)

  unit(draw, (0.25, 0.22), (6.60, 1.38),
    tiny[*朴素七重循环瓶颈*\
      相邻窗口重叠元素在空间上跨行跳跃，缓存复用差\
      浅层网络 $C_"in" = 3$ 时通道维极短，无法对齐张量指令宽度],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  // 右面板
  rect((7.35, 0), (14.20, 5.55), radius: 0.12, fill: grey.lighten(45%), stroke: 0.75pt + ink)
  content((10.77, 5.22), anchor: "center", [*等价托普利茨分块矩阵与展平向量乘*])

  content((10.77, 4.65), anchor: "center", tiny[以 $3 times 3$ 单通道输入经无填充 $2 times 2$ 核生成 $2 times 2$ 输出为例])

  // 绘制 4x9 托普利茨稀疏矩阵示意
  let ox = 7.72
  let oy = 2.35
  let cw = 0.42
  let ch = 0.44
  let rows = (
    ("w0", "w1", "0", "w2", "w3", "0", "0", "0", "0"),
    ("0", "w0", "w1", "0", "w2", "w3", "0", "0", "0"),
    ("0", "0", "0", "w0", "w1", "0", "w2", "w3", "0"),
    ("0", "0", "0", "0", "w0", "w1", "0", "w2", "w3"),
  )
  for r in range(4) {
    for c in range(9) {
      let val = rows.at(r).at(c)
      let x0 = ox + c * cw
      let y0 = oy + (3 - r) * ch
      let is_nz = val != "0"
      rect((x0, y0), (x0 + cw, y0 + ch),
        fill: if is_nz { accent.lighten(82%) } else { white },
        stroke: 0.5pt + ink.lighten(30%))
      content((x0 + cw / 2, y0 + ch / 2), anchor: "center",
        tiny(if is_nz { text(fill: accent)[*#val*] } else { text(fill: ink.lighten(45%))[0] }))
    }
  }
  content((ox + 4.5 * cw, 2.00), anchor: "center", tiny[托普利茨矩阵 $T(W) in RR^(4 times 9)$（行间平移）])

  content((11.73, 3.23), anchor: "center", [*$dot$*])

  unit(draw, (11.98, 2.15), (12.72, 4.30),
    tiny[$x_0$ \ $x_1$ \ $dots.v$ \ $x_8$],
    new: false, w: 0.75pt)

  content((12.96, 3.23), anchor: "center", [*$=$*])

  unit(draw, (13.20, 2.45), (13.94, 4.00),
    tiny[$y_0$ \ $y_1$ \ $y_2$ \ $y_3$],
    bg: okc.lighten(90%), c: okc, w: 0.75pt)

  unit(draw, (7.60, 0.22), (13.95, 1.38),
    tiny[*代数等价启示与直接构造缺陷*\
      线性卷积等价于矩阵乘，但直接构造 $T(W)$ 含大量零元素\
      工程上改为重组输入窗口或片上换算坐标以转成稠密矩阵乘],
    new: true, w: 0.75pt)
})
