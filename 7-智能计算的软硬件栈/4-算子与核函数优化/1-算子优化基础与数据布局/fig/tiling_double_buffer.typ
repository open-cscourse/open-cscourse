// 7.4.1 可分离滤波片上分块融合与乒乓双缓冲时间线重叠图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.92

  // 上半部：二维可分离滤波未融合 vs 分块片上融合 (y: 3.15 .. 6.18)
  rect((0, 3.15), (W, 6.18), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((W / 2, 5.88), anchor: "center", small[*二维可分离滤波（核矩阵分解为 $F = v h^T$）两遍未融合对比分块片上融合*])

  // 左子块：两遍未融合 (0.22 .. 6.76)
  rect((0.22, 3.35), (6.76, 5.56), radius: 0.08, fill: warn.lighten(94%), stroke: 0.7pt + warn)
  content((3.49, 5.32), anchor: "center", tiny(text(fill: warn)[*未融合两遍方案（中间特征图落回片外显存）*]))

  unit(draw, (0.40, 3.58), (1.76, 5.00),
    align(center)[#tiny[*片外 HBM*\ 输入图像\ 读 1 遍]], bg: white, c: ink, w: 0.75pt)
  line((1.76, 4.65), (2.14, 4.65), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (2.14, 4.35), (3.44, 5.00),
    align(center)[#tiny[第一遍核函数\ 横向 $1 times K$]], bg: white, c: warn, w: 0.75pt)
  line((3.44, 4.65), (3.82, 4.65), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (3.82, 3.58), (5.24, 5.00),
    align(center)[#tiny(text(fill: warn)[*片外 HBM*\ 中间图 `tmp`\ *整写再整读*])], bg: warn.lighten(86%), c: warn, w: 0.85pt)
  line((3.82, 3.90), (3.44, 3.90), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (2.14, 3.55), (3.44, 4.20),
    align(center)[#tiny[第二遍核函数\ 纵向 $K times 1$]], bg: white, c: warn, w: 0.75pt)
  line((5.24, 4.29), (5.56, 4.29), stroke: 0.8pt + ink, mark: arrow(ink))
  unit(draw, (5.56, 3.58), (6.58, 5.00),
    align(center)[#tiny[*HBM*\ 最终\ 输出]], bg: white, c: ink, w: 0.75pt)

  // 右子块：分块片上融合 (6.98 .. 13.70)
  rect((6.98, 3.35), (13.70, 5.56), radius: 0.08, fill: accent.lighten(93%), stroke: 0.7pt + accent)
  content((10.34, 5.32), anchor: "center", tiny(text(fill: accent)[*分块片上融合方案（中间暂存块锁在片上 SRAM）*]))

  unit(draw, (7.16, 3.58), (8.66, 5.00),
    align(center)[#tiny[*片外 HBM*\ 含光环分块\ $(T_H + K - 1)$\ $times (T_W + K - 1)$]], bg: white, c: ink, w: 0.75pt)
  line((8.66, 4.29), (9.04, 4.29), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (9.04, 3.55), (12.00, 5.04),
    align(center)[#tiny(text(fill: accent)[*片上共享内存 SRAM（约 9.6 KiB）*])\
      #v(2pt) #tiny[横向 $1 times K$ 写入片上暂存块\ 紧接在片上做纵向 $K times 1$ 滤波]],
    new: true, w: 0.9pt)
  line((12.00, 4.29), (12.38, 4.29), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (12.38, 3.58), (13.52, 5.00),
    align(center)[#tiny[*片外 HBM*\ 输出分块\ $T_H times T_W$\ 仅写 1 次]], bg: white, c: ink, w: 0.75pt)

  // 下半部：单缓冲串行 vs 乒乓双缓冲时间轴 (y: 0 .. 2.92)
  rect((0, 0), (W, 2.92), radius: 0.10, fill: grey.lighten(55%), stroke: 0.8pt + ink)
  content((W / 2, 2.64), anchor: "center", small[*单缓冲串行等待对比乒乓双缓冲（`buf0` 与 `buf1` 交替）隐藏片外访存延迟*])

  let sx = 1.78
  let lw = 1.05
  let cw = 1.24

  // 单缓冲时间轴 (y: 1.72 .. 2.30)
  content((0.20, 2.01), anchor: "west", tiny[*单缓冲串行*])
  for k in range(3) {
    let x0 = sx + k * (lw + cw)
    unit(draw, (x0, 1.74), (x0 + lw, 2.28), micro[搬运块 #k], bg: amber.lighten(86%), c: amber, w: 0.75pt)
    unit(draw, (x0 + lw, 1.74), (x0 + lw + cw, 2.28), micro[计算块 #k], bg: accent.lighten(85%), c: accent, w: 0.75pt)
  }
  unit(draw, (8.92, 1.70), (13.68, 2.32),
    tiny(text(fill: warn)[交替闲置，总耗时 $N(t_"load" + t_"comp")$]),
    bg: white, c: warn, w: 0.7pt)

  // 乒乓双缓冲时间轴 (y: 0.22 .. 1.44)
  content((0.20, 1.12), anchor: "west", tiny[*双缓冲 DMA*])
  content((0.20, 0.50), anchor: "west", tiny[*双缓冲计算*])

  let step = 1.24
  for k in range(4) {
    let bname = if calc.rem(k, 2) == 0 { "buf0" } else { "buf1" }
    let bcol = if calc.rem(k, 2) == 0 { amber } else { purple }
    let lx = if k == 0 { sx } else { sx + lw + (k - 1) * step }
    unit(draw, (lx, 0.88), (lx + lw, 1.38), micro[搬 #k $->$ #raw(bname)], bg: bcol.lighten(87%), c: bcol, w: 0.75pt)
    let cx = sx + lw + k * step
    unit(draw, (cx, 0.24), (cx + cw, 0.74), micro[算 #k（#raw(bname)）], bg: okcol.lighten(87%), c: okcol, w: 0.75pt)
  }
  line((sx, 0.12), (8.05, 0.12), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (8.92, 0.20), (13.68, 1.42),
    align(center)[#tiny(text(fill: okcol)[*搬运与计算在时间轴上重叠并行*])\
      #tiny[$t_"load" + (N - 1) max(t_"load", t_"comp") + t_"comp"$]],
    bg: okcol.lighten(92%), c: okcol, w: 0.75pt)
})
