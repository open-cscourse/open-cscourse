// 7.4.2 朴素内积访存与 GPU 共享内存加二维外积寄存器双层分块结构对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽度 13.90 cm（含外边距约 14.20 cm，严格小于 14.5 cm）
  rect((0.0, 0.0), (4.20, 6.25), radius: 0.12, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((2.10, 5.90), anchor: "center", text(fill: warn)[*朴素单点内积（无片上重用）*])

  // 左侧小矩阵示意 A (M x K), B (K x N), C (M x N)
  rect((0.22, 3.55), (1.62, 4.90), fill: white, stroke: 0.7pt + ink)
  rect((0.22, 4.32), (1.62, 4.52), fill: warn.lighten(75%), stroke: 0.7pt + warn)
  content((0.92, 5.14), anchor: "center", tiny[$A$ ($M times K$)])
  content((0.92, 3.30), anchor: "center", tiny[整行重读 $K$ 次])

  rect((1.88, 3.80), (2.92, 5.25), fill: white, stroke: 0.7pt + ink)
  rect((2.26, 3.80), (2.46, 5.25), fill: warn.lighten(75%), stroke: 0.7pt + warn)
  content((2.40, 5.46), anchor: "center", tiny[$B$ ($K times N$)])

  rect((3.16, 3.70), (3.98, 4.82), fill: white, stroke: 0.7pt + ink)
  rect((3.47, 4.32), (3.67, 4.52), fill: warn, stroke: none)
  content((3.57, 5.06), anchor: "center", tiny[$C_(i, j)$])

  unit(draw, (0.22, 0.28), (3.98, 2.85),
    align(center)[#tiny[*访存与算术强度瓶颈*\
      每算 $1$ 个点都从显存重读 \
      $A$ 的整行与 $B$ 的整列 \
      总显存读高达 $2 M N K$ 元 \
      半精度算术强度约 $0.5$ \
      远低于张量核心算力拐点]],
    bg: white, c: warn, w: 0.75pt)

  // 右栏 双层嵌套分块
  rect((4.55, 0.0), (13.90, 6.25), radius: 0.12, fill: accent.lighten(95%), stroke: 0.85pt + accent)
  content((9.225, 5.90), anchor: "center", text(fill: accent)[*GPU 共享内存分块与线程二维外积寄存器双层嵌套*])

  // 第一级 片外显存 -> 线程块共享内存
  unit(draw, (4.80, 3.20), (8.90, 5.52),
    align(center)[#small(text(fill: accent)[*第一层 线程块共享内存*])\
      #v(2pt)
      #tiny[输出块 $B_M times B_N$ 沿 $K$ 步进 $B_K$ \
        块内线程 $128$ 位向量化合并读 \
        装填 $B_M times B_K$ 与 $B_K times B_N$ 子块 \
        显存读取缩至 $M N K (B_M + B_N) / (B_M B_N)$]],
    bg: white, c: accent, w: 0.8pt)

  line((8.93, 4.36), (9.52, 4.36), stroke: 0.9pt + accent, mark: arrow(accent))
  content((9.225, 4.82), anchor: "center", tiny[片上\ 装载])

  // 第二级 共享内存 -> 线程二维外积寄存器
  unit(draw, (9.55, 3.20), (13.68, 5.52),
    align(center)[#small(text(fill: okc)[*第二层 二维外积寄存器*])\
      #v(2pt)
      #tiny[单线程取列片段 $T_M times 1$ \
        与行片段 $1 times T_N$ 入私有寄存器 \
        二维外积更新 $T_M times T_N$ 累加块 \
        共享内存读再省 $2 T_M T_N / (T_M + T_N)$ 倍]],
    bg: white, c: okc, w: 0.8pt)

  // 底部外积几何示意与定量收益面板
  rect((4.80, 0.28), (9.32, 2.92), radius: 0.10, fill: white, stroke: 0.75pt + ink)
  content((7.06, 2.64), anchor: "center", tiny[*单步二维外积寄存器复用几何示意*])
  // 列向量 TM x 1
  rect((5.10, 0.62), (5.45, 2.08), fill: accent.lighten(75%), stroke: 0.7pt + accent)
  content((5.275, 0.43), anchor: "center", tiny[$T_M$])
  content((5.68, 1.35), anchor: "center", small[$times$])
  // 行向量 1 x TN
  rect((5.92, 1.98), (7.52, 2.28), fill: gold.lighten(75%), stroke: 0.7pt + gold)
  content((7.82, 2.13), anchor: "center", tiny[$T_N$])
  // 外积矩阵 TM x TN
  rect((5.92, 0.62), (7.52, 1.84), fill: okc.lighten(82%), stroke: 0.75pt + okc)
  for gx in (6.32, 6.72, 7.12) {
    line((gx, 0.62), (gx, 1.84), stroke: 0.4pt + okc)
  }
  for gy in (0.925, 1.23, 1.535) {
    line((5.92, gy), (7.52, gy), stroke: 0.4pt + okc)
  }
  content((8.42, 1.23), anchor: "center", tiny[读 $T_M + T_N$ \ 算 $T_M T_N$ 次])

  unit(draw, (9.55, 0.28), (13.68, 2.92),
    align(center)[#tiny[*典型参数定量对照*\
      设 $M, N, K$ 均为 $64$ \
      取 $B_M, B_N$ 为 $32$ 且 $T_M, T_N$ 为 $4$ \
      朴素显存读 $524288$ 个元素 \
      分块显存读 $16384$（省 $32$ 倍） \
      共享内存读 $131072$（省 $4$ 倍）]],
    bg: okc.lighten(93%), c: okc, w: 0.75pt)
})
