// 6.2.1 旋转位置编码 RoPE 复平面相对角度旋转机理与长上下文分频外推对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左面板 (0 .. 6.45): RoPE 二维子空间旋转与相对夹角不变性
  rect((0, 0), (6.45, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.22, 6.00), anchor: "center", [*（a）RoPE 复平面旋转与相对距离内积*])

  let cx = 2.60
  let cy = 3.38
  let R = 1.55
  line((cx - 1.85, cy), (cx + 1.95, cy), stroke: 0.6pt + ink.lighten(45%), mark: arrow(ink.lighten(45%)))
  line((cx, cy - 1.70), (cx, cy + 1.85), stroke: 0.6pt + ink.lighten(45%), mark: arrow(ink.lighten(45%)))
  content((cx + 2.05, cy), anchor: "west", tiny[实部])
  content((cx, cy + 1.95), anchor: "south", tiny[虚部])
  circle((cx, cy), radius: R, stroke: (paint: ink.lighten(55%), thickness: 0.6pt, dash: "dashed"))

  let ang_n = 18deg
  let ang_m = 74deg
  let kx = cx + R * calc.cos(ang_n)
  let ky = cy + R * calc.sin(ang_n)
  let qx = cx + R * calc.cos(ang_m)
  let qy = cy + R * calc.sin(ang_m)

  line((cx, cy), (kx, ky), stroke: 1.1pt + accent, mark: arrow(accent))
  content((kx + 0.08, ky + 0.04), anchor: "west", tiny(text(fill: accent)[*$R_n k$*（旋 $n theta_i$）]))

  line((cx, cy), (qx, qy), stroke: 1.1pt + warn, mark: arrow(warn))
  content((qx + 0.06, qy + 0.10), anchor: "south-west", tiny(text(fill: warn)[*$R_m q$*（旋 $m theta_i$）]))

  arc((cx + 0.78 * calc.cos(ang_n), cy + 0.78 * calc.sin(ang_n)),
    start: ang_n, stop: ang_m, radius: 0.78, stroke: 0.85pt + ok_col)
  content((cx + 0.86, cy + 0.82), anchor: "west", tiny(text(fill: ok_col)[$(m - n) theta_i$]))

  unit(draw, (0.25, 0.22), (6.20, 1.48),
    tiny[正交旋转保持向量模长严格不变 \ 点积 $chevron.l R_m q, R_n k chevron.r$ 等价于 $chevron.l R_(m-n) q, k chevron.r$ \ 多组几何频率 $theta_i$ 叠加呈现远程平缓衰减],
    bg: white)

  // 右面板 (6.75 .. 13.92): 突破预训练窗口 L_0 时的三种上下文长度扩展策略
  rect((6.75, 0), (13.92, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.33, 6.00), anchor: "center", [*（b）突破预训练长度 $L_0$ 的三种扩展机制*])

  unit(draw, (7.02, 4.35), (13.65, 5.58),
    align(center)[*直接位置外推（索引越过 $L_0$ 至 $s L_0$）*\
      #tiny[低频子空间出现训练期未见的越界相位角 \ 注意力分布剧烈发散导致生成困惑度飙升]],
    bg: warn.lighten(93%), c: warn)

  line((10.33, 4.35), (10.33, 4.00), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (7.02, 2.52), (13.65, 3.98),
    align(center)[*线性位置内插 PI（索引整体压缩为 $m slash s$）*\
      #tiny[所有相位角均拉回已训练安全区间 $[0, L_0]$ \ 相邻词元高频相位差缩小 $s$ 倍致局部语序变钝]],
    bg: white)

  line((10.33, 2.52), (10.33, 2.16), stroke: 0.75pt + accent, mark: arrow(accent))

  unit(draw, (7.02, 0.22), (13.65, 2.14),
    align(center)[*NTK-aware 与 YaRN 分频波长缩放*\
      #tiny[高频短波长维度保持原频率守护局部语序分辨力 \ 低频长波长维度增大旋转基底以拉伸周期波长 \ 配合注意力温度修正兼顾超长跨度与局部精度]],
    new: true, w: 0.9pt)
})
